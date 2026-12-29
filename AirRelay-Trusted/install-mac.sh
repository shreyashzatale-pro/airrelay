#!/bin/bash
set -euo pipefail
umask 077
BASE="$(cd "$(dirname "$0")" && pwd)"
DIR="$HOME/.airrelay-gesture"
LABEL=local.airrelay.gesture
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"
[[ "$(uname -s)" == Darwin ]] || { echo "Run on your MacBook.";exit 1; }
PY="$(python3 -c 'import sys; assert sys.version_info >= (3,8); print(sys.executable)')" || { echo "Python 3.8+ is required.";exit 1; }
SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/Library/Android/sdk}}"
mkdir -p "$DIR" "$HOME/.local/bin" "$HOME/Library/LaunchAgents"
chmod 700 "$DIR"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
if xcode-select -p >/dev/null 2>&1 && xcrun --find swiftc >/dev/null 2>&1 &&
   xcrun swiftc -swift-version 5 -O "$BASE/mac/AirRelayOverlay.swift" -framework AppKit -framework QuartzCore -framework AVFoundation -framework ImageIO -o "$TMP/AirRelayOverlay"; then
  install -m 700 "$TMP/AirRelayOverlay" "$DIR/AirRelayOverlay"
else
  echo "Could not build the native animation. A previous helper or a standard notification will be used."
fi
if launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1; then launchctl bootout "$DOMAIN/$LABEL";fi
"$PY" - <<'PY'
import socket,time
for attempt in range(20):
    try:
        with socket.socket() as s:
            s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
            s.bind(('127.0.0.1',8770))
        break
    except OSError:time.sleep(.25)
else:raise SystemExit('Port 8770 in use. Stop the previous AirRelay Terminal with Control+C and rerun setup.')
PY
install -m 600 "$BASE/mac/airrelay.py" "$DIR/airrelay.py"
install -m 600 "$BASE/mac/link.py" "$DIR/link.py"
printf '%s\n' "$PY" > "$DIR/python-path"
printf '%s\n' "$SDK/platform-tools" > "$DIR/platform-tools"
install -m 700 "$BASE/mac/launcher.sh" "$HOME/.local/bin/airrelay-gesture"
"$PY" -B "$DIR/airrelay.py" init
"$PY" - "$PLIST" "$LABEL" "$DIR" <<'PY'
import sys,plistlib,pathlib,os
dest,label,folder=sys.argv[1:]
d=pathlib.Path(folder)
payload=dict(Label=label,ProgramArguments=[sys.executable,'-B',str(d/'airrelay.py'),'start'],
    WorkingDirectory=folder,RunAtLoad=True,KeepAlive=True,ThrottleInterval=10,
    StandardOutPath=str(d/'receiver.log'),StandardErrorPath=str(d/'error.log'))
tmp=pathlib.Path(dest+'.new')
tmp.write_bytes(plistlib.dumps(payload))
os.replace(tmp,dest)
PY
plutil -lint "$PLIST"
launchctl bootstrap "$DOMAIN" "$PLIST"
"$PY" - <<'PY'
import http.client,time,json
for _ in range(36):
    c=http.client.HTTPConnection('127.0.0.1',8770,timeout=1)
    try:
        c.request('GET','/health')
        r=c.getresponse()
        if r.status==200:
            print('AirRelay ready. Receive folder:',json.loads(r.read())['folder'])
            break
    except (OSError,ValueError,http.client.HTTPException):pass
    finally:c.close()
    time.sleep(.4)
else:raise SystemExit('Receiver did not start. Check ~/.airrelay-gesture/error.log and macOS login item permissions.')
PY
