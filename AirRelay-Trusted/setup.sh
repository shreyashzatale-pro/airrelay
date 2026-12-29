#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")"
[[ "$(uname -s)" == Darwin ]] || { echo "Open this folder in macOS Terminal.";exit 1; }
export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/Library/Android/sdk}}"
export PATH="$ANDROID_SDK_ROOT/platform-tools:/opt/homebrew/bin:/usr/local/bin:$PATH"
JBR="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
if [[ -z "${JAVA_HOME:-}" && -x "$JBR/bin/javac" ]];then export JAVA_HOME="$JBR"; fi
if [[ -n "${JAVA_HOME:-}" ]];then export PATH="$JAVA_HOME/bin:$PATH";fi
command -v adb >/dev/null || { echo "Android SDK Platform Tools (adb) required.";exit 1; }
echo "Unlock the phone and allow USB debugging for this Mac if prompted."
for attempt in {1..15}; do
  if [[ "$(adb -d get-state 2>/dev/null || true)" == device ]];then break;fi
  sleep 2
done
[[ "$(adb -d get-state 2>/dev/null || true)" == device ]] || { echo "Connect one unlocked phone by USB, enable USB debugging, approve your Mac and rerun setup.";exit 1; }
echo "USB device: $(adb -d shell getprop ro.product.model)"
python3 -c 'import sys; assert sys.version_info >= (3,8)' || { echo "Python 3.8+ required.";exit 1; }
javac -version || { echo "Install JDK 17 or use the JDK included with Android Studio.";exit 1; }
echo "1/4   Building the Android app locally"
bash build-android.sh
echo "2/4   Installing the Mac receiver and login item"
bash install-mac.sh
echo "3/4   Installing AirRelay over USB. Approve the install if asked."
adb -d install -r AirRelay-Trusted.apk
echo "4/4   Pairing the connected phone. This replaces any previous trusted phone."
"$HOME/.local/bin/airrelay-gesture" pair
"$HOME/.local/bin/airrelay-gesture" status
echo "Once the phone confirms the Mac is saved, try Gallery → Share → AirRelay."
