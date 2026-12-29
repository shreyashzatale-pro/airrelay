#!/bin/bash
# One-time upgrade of a currently installed AirRelay Trusted. No re-pair, no SDK deletion.
set -euo pipefail
umask 077
cd "$(dirname "$0")"
BASE="$PWD"
D="$HOME/.airrelay-gesture"
BIN="$HOME/.local/bin/airrelay-gesture"
DOMAIN="gui/$(id -u)"
LABEL=local.airrelay.gesture
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || { echo "Run on your Apple silicon Mac.";exit 1; }
[[ -f "$D/identity/phone.sha256" && -f "$D/identity/receiver.pem" && -f "$D/identity/receiver.key" && -f "$D/android-local-signing.p12" && -x "$BIN" ]] || { echo "Existing trusted AirRelay or original signing key missing. Nothing changed.";exit 1; }
PY="$(cat "$D/python-path")"
OLD_SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/Library/Android/sdk}}"
export PATH="$OLD_SDK/platform-tools:/opt/homebrew/bin:/usr/local/bin:$PATH"
JBR="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
if [[ -z "${JAVA_HOME:-}" && -x "$JBR/bin/javac" ]];then export JAVA_HOME="$JBR";fi
if [[ -n "${JAVA_HOME:-}" ]];then export PATH="$JAVA_HOME/bin:$PATH";fi
for command in adb javac java keytool jar python3; do command -v "$command" >/dev/null || { echo "Missing $command";exit 1; };done
xcrun --find swiftc >/dev/null
echo "Connect your unlocked Realme via USB and enable USB debugging for the upgrade."
adb -d get-state
adb -d shell pm path local.airrelay.gesture | grep '^package:' >/dev/null || { echo "Existing APK not found. Nothing changed.";exit 1; }
W="$(mktemp -d)"
trap 'rm -rf "$W"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
# Never alter user SDK packages. Use existing exact versions if available; otherwise build in a disposable SDK.
if [[ -f "$OLD_SDK/platforms/android-35/android.jar" && -x "$OLD_SDK/build-tools/35.0.0/aapt2" && -x "$OLD_SDK/build-tools/35.0.0/apksigner" && -x "$OLD_SDK/build-tools/35.0.0/d8" && -x "$OLD_SDK/build-tools/35.0.0/zipalign" ]];then
  export ANDROID_SDK_ROOT="$OLD_SDK"
  export ANDROID_HOME="$OLD_SDK"
else
  export ANDROID_SDK_ROOT="$W/sdk"
  export ANDROID_HOME="$W/sdk"
  mkdir -p "$ANDROID_SDK_ROOT"
  # Pin official ARM64 archive and verify bytes. No full Android Studio download.
  if [[ -x "$OLD_SDK/cmdline-tools/latest/bin/sdkmanager" ]];then
    MANAGER="$OLD_SDK/cmdline-tools/latest/bin/sdkmanager"
  elif command -v sdkmanager >/dev/null;then
    MANAGER="$(command -v sdkmanager)"
  else
    curl -fL --retry 2 'https://dl.google.com/android/repository/commandlinetools-mac_arm64-17093898_latest.zip' -o "$W/tools.zip"
    printf '%s  %s\n' 'ad8b5eb52d4c3138caa7cc23533d6ac2fb2768276c4c2ccf903965e89a39bb9a' "$W/tools.zip" | shasum -a 256 -c -
    unzip -q "$W/tools.zip" -d "$W"
    MANAGER="$W/cmdline-tools/bin/sdkmanager"
  fi
  "$MANAGER" --sdk_root="$ANDROID_SDK_ROOT" "platforms;android-35" "build-tools;35.0.0"
fi
echo "Building the Android upgrade with your existing signing key."
bash build-android.sh
APP="$W/AirRelayShelf.app"
mkdir -p "$APP/Contents/MacOS"
xcrun swiftc -swift-version 5 -O "$BASE/mac/Shelf.swift" -framework AppKit -framework QuartzCore -framework ImageIO -o "$APP/Contents/MacOS/AirRelayShelf"
"$PY" - "$APP" <<'PY'
import sys,plistlib,pathlib
p=pathlib.Path(sys.argv[1])/'Contents/Info.plist'
p.write_bytes(plistlib.dumps(dict(CFBundleIdentifier='local.airrelay.gesture.shelf',CFBundleName='AirRelay Shelf',CFBundleDisplayName='AirRelay',CFBundleExecutable='AirRelayShelf',CFBundlePackageType='APPL',CFBundleInfoDictionaryVersion='6.0',CFBundleVersion='5',CFBundleShortVersionString='4.1',LSUIElement=True,NSHighResolutionCapable=True)))
PY
/usr/bin/codesign --force --sign - "$APP"
/usr/bin/codesign --verify "$APP"
# Snapshot existing working receiver. Keep rollback copies in a private directory; never change certificates or signing key.
B="$D/reel-rollback"
mkdir -p "$B"
for file in airrelay.py link.py reel.py;do
  if [[ -f "$D/$file" && ! -f "$B/$file" ]];then cp -p "$D/$file" "$B/$file";fi
done
[[ -f "$B/launcher" ]] || cp -p "$BIN" "$B/launcher"
echo "Finish any existing transfers and Mac offers before continuing."
printf 'Continue and restart receiver? [y/N] '
read -r reply
[[ "$reply" == y || "$reply" == Y ]] || { echo "Upgrade stopped before installing.";exit 1; }
# First install compatible Android app; the unchanged v2 transfer protocol also works with the old receiver.
adb -d install -r "$BASE/AirRelay-Reel.apk"
# Stage changes in the installed directory so final file renames are atomic.
mkdir -p "$D/reel-stage"
cp "$BASE/mac/airrelay.py" "$BASE/mac/reel.py" "$D/reel-stage/"
cp "$B/launcher" "$D/reel-stage/launcher"
"$PY" - "$D/reel-stage/launcher" <<'PY'
import pathlib,sys
p=pathlib.Path(sys.argv[1]);s=p.read_text()
marker='  ui) exec /usr/bin/open'
if '  shelf)' not in s:
    if marker not in s:raise SystemExit('Unexpected original command wrapper. Receiver unchanged.')
    s=s.replace(marker,'  shelf) exec /usr/bin/open "$DIR/AirRelayShelf.app" ;;\n'+marker)
p.write_text(s)
PY
chmod 700 "$D/reel-stage/launcher"
# Keep current receiver until the new native helper has been successfully built and installed.
if launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1;then launchctl bootout "$DOMAIN/$LABEL";fi
rollback() {
  echo "Receiver upgrade failed; restoring original receiver."
  launchctl bootout "$DOMAIN/$LABEL" >/dev/null 2>&1 || true
  cp "$B/airrelay.py" "$D/airrelay.py"
  cp "$B/launcher" "$BIN";chmod 700 "$BIN"
  launchctl bootstrap "$DOMAIN" "$PLIST" || true
}
trap 'rollback; rm -rf "$W"' ERR
# Stop only the known, installed shelf instance if re-upgrading.
if [[ -d "$D/AirRelayShelf.app" ]];then
  /usr/bin/pkill -f "^$D/AirRelayShelf.app/Contents/MacOS/AirRelayShelf$" >/dev/null 2>&1 || true
  /bin/mv "$D/AirRelayShelf.app" "$W/previous-shelf.app"
fi
/bin/mv "$APP" "$D/AirRelayShelf.app"
mv "$D/reel-stage/airrelay.py" "$D/airrelay.py"
mv "$D/reel-stage/reel.py" "$D/reel.py"
mv "$D/reel-stage/launcher" "$BIN"
rmdir "$D/reel-stage"
launchctl bootstrap "$DOMAIN" "$PLIST"
"$PY" - <<'PY'
import http.client,time,json,sys
for _ in range(30):
    c=http.client.HTTPConnection('127.0.0.1',8770,timeout=1)
    try:
        c.request('GET','/health')
        r=c.getresponse()
        if r.status==200:
            state=json.loads(r.read());print('Receiver:',state['state'],'·',state['folder']);break
    except (OSError,http.client.HTTPException,ValueError):pass
    finally:c.close()
    time.sleep(.4)
else:raise SystemExit('Receiver did not start')
PY
trap - ERR
"$BIN" status
/usr/bin/open "$D/AirRelayShelf.app"
echo "Reel upgrade installed. Existing pairing retained. The temporary SDK will be removed automatically."
