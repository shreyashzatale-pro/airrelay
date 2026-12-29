#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")"
[[ "$(uname -s)" == Darwin ]] || { echo "Run on the MacBook."; exit 1; }
D="$HOME/.airrelay-gesture"
BIN="$HOME/.local/bin/airrelay-gesture"
P="$HOME/Library/LaunchAgents/local.airrelay.gesture.plist"
S="gui/$(id -u)/local.airrelay.gesture"
[[ -f "$D/airrelay.py" && -f "$D/python-path" && -x "$BIN" && -f "$P" ]] || { echo "Existing AirRelay installation or login item missing. No changes made.";exit 1; }
PY="$(cat "$D/python-path")"
[[ -x "$PY" ]] || { echo "Existing Python unavailable.";exit 1; }
# Do not silently restart active transfers or erase outstanding offers.
echo "Finish all transfers and download all queued Mac offers before upgrading."
read -r -p "Continue (y/N)? " agree
[[ "$agree" == y || "$agree" == Y ]] || exit 0
W="$(mktemp -d "$D/turbo-stage.XXXXXX")"
trap 'rm -rf "$W"' EXIT
"$PY" patch.py "$D/airrelay.py" "$W/airrelay.py"
# Existing custom startup caps would override the source default; fail safely.
"$PY" - "$P" <<'PY'
import plistlib,sys
with open(sys.argv[1],'rb') as f:p=plistlib.load(f)
assert p.get('Label')=='local.airrelay.gesture','Unexpected launch agent'
assert p.get('KeepAlive') is True and p.get('RunAtLoad') is True,'Existing startup configuration is not the expected Trusted agent'
if any(x.startswith('--max-mb') for x in p.get('ProgramArguments',[])):sys.exit('Custom max-mb found. No changes made.')
PY
mkdir -p "$HOME/Downloads/AirRelay"
B="$D/turbo-backup-$(date +%Y%m%d-%H%M%S)"
mkdir "$B"
cp -p "$D/airrelay.py" "$B/airrelay.py"
echo "Backup saved: $B"
was=0
if launchctl print "$S" >/dev/null 2>&1;then was=1; "$BIN" stop;fi
rollback() {
  echo "Receiver failed to start. Restoring previous code."
  "$BIN" stop || true
  cp -p "$B/airrelay.py" "$D/airrelay.py"
  if [[ "$was" == 1 ]];then "$BIN" start || true;fi
}
mv "$W/airrelay.py" "$D/airrelay.py"
if ! launchctl enable "$S" || ! "$BIN" start;then rollback;exit 1;fi
if ! "$PY" - <<'PY'
import http.client,json,time,sys
for _ in range(40):
    c=http.client.HTTPConnection('127.0.0.1',8770,timeout=1)
    try:
        c.request('GET','/health');r=c.getresponse()
        data=json.loads(r.read())
        if r.status==200 and data.get('state')=='ready':
            print('Receiver: ready ·',data['folder']);sys.exit(0)
    except (OSError,ValueError,http.client.HTTPException):pass
    finally:c.close()
    time.sleep(.5)
sys.exit('Receiver health check failed. Check macOS background permission.')
PY
then rollback;exit 1;fi
"$BIN" status
echo "Turbo receiver installed; existing Android app, certificate, pairing and animation helper unchanged."
echo 'Now create the Finder shortcut in README.md (no extra build tools).'
