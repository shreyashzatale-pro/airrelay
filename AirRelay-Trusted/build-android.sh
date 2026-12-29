#!/bin/bash
set -euo pipefail
umask 077
BASE="$(cd "$(dirname "$0")" && pwd)"
SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/Library/Android/sdk}}"
if [[ ! -d "$SDK/platforms" || ! -d "$SDK/build-tools" ]]; then
  echo "Existing Android SDK with a platform and build-tools required at: $SDK"
  echo "Set ANDROID_SDK_ROOT to your SDK path. This script does not download SDKs."
  exit 1
fi
for tool in javac jar keytool zip; do command -v "$tool" >/dev/null || { echo "Missing $tool (requires JDK and zip)."; exit 1; }; done
PLATFORM=""
for p in "$SDK"/platforms/android-*; do
  [[ -f "$p/android.jar" ]] || continue
  n="${p##*-}"; [[ "$n" =~ ^[0-9]+$ ]] || continue
  [[ "$n" -ge 29 ]] || continue
  if [[ -z "$PLATFORM" || "$n" -gt "${PLATFORM##*-}" ]]; then PLATFORM="$p"; fi
done
[[ -n "$PLATFORM" ]] || { echo "Android SDK platform 29 or newer is required."; exit 1; }
TOOLS=""
for p in "$SDK"/build-tools/*; do
  if [[ -x "$p/aapt2" && -x "$p/d8" && -x "$p/zipalign" && -x "$p/apksigner" ]]; then TOOLS="$p"; fi
done
[[ -n "$TOOLS" ]] || { echo "SDK build-tools must include aapt2, d8, zipalign, apksigner."; exit 1; }
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/classes" "$WORK/dex"
"$TOOLS/aapt2" compile --dir "$BASE/android/res" -o "$WORK/resources.zip"
"$TOOLS/aapt2" link --manifest "$BASE/android/AndroidManifest.xml" -I "$PLATFORM/android.jar" --min-sdk-version 29 --target-sdk-version 35 -o "$WORK/base.apk" "$WORK/resources.zip"
javac -encoding UTF-8 -source 8 -target 8 -classpath "$PLATFORM/android.jar" -d "$WORK/classes" "$BASE/android/"*.java
jar cf "$WORK/classes.jar" -C "$WORK/classes" .
"$TOOLS/d8" --min-api 29 --lib "$PLATFORM/android.jar" --output "$WORK/dex" "$WORK/classes.jar"
(cd "$WORK/dex"; zip -q -j "$WORK/base.apk" ./*.dex)
"$TOOLS/zipalign" -f 4 "$WORK/base.apk" "$WORK/aligned.apk"
mkdir -p "$HOME/.airrelay-gesture"
KEY="$HOME/.airrelay-gesture/android-local-signing.p12"
if [[ ! -f "$KEY" ]]; then
  keytool -genkeypair -storetype PKCS12 -keystore "$KEY" -storepass android -keypass android -alias airrelay -keyalg RSA -keysize 2048 -validity 3650 -dname "CN=AirRelay Local Development"
fi
"$TOOLS/apksigner" sign --ks "$KEY" --ks-key-alias airrelay --ks-pass pass:android --key-pass pass:android --out "$WORK/AirRelay-Trusted.apk" "$WORK/aligned.apk"
"$TOOLS/apksigner" verify "$WORK/AirRelay-Trusted.apk"
cp "$WORK/AirRelay-Trusted.apk" "$BASE/AirRelay-Trusted.apk"
echo "APK built: $BASE/AirRelay-Trusted.apk"
echo "Install over authorized USB ADB: adb install -r \"$BASE/AirRelay-Trusted.apk\""
