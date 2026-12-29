# AirRelay Trusted 4.0

Local file sharing for an Android 10+ phone and a Mac. The ZIP contains source and scripts. Setup builds and signs the APK with your Mac's local key. It creates a login item for your Mac account and pairs one phone. The phone runs AirRelay only when you open it or share files to it.

## 1. Prepare your Mac

Save AirRelay-Trusted.zip in Downloads and double-click it in Finder to extract AirRelay-Trusted. If the browser already extracted the folder, use it. Stop a previous foreground AirRelay receiver with Control+C in its own Terminal. Keep the existing ~/.airrelay-gesture folder, which may contain your app signing key.

Setup expects these tools.

- Python 3.8 or later, zip and the Mac's OpenSSL command.
- A JDK, preferably 17 or 21. Setup also looks for the bundled JDK in /Applications/Android Studio.app.
- The Android SDK, including Platform-Tools (adb), an installed Android SDK platform (API 35 recommended, minimum 29), and Build-Tools with aapt2, d8, zipalign and apksigner.
- Apple Command Line Tools with Swift for the animated Mac receipt. If unavailable, the receiver tries a normal desktop notification.

If needed, get Android Studio for Apple silicon from https://developer.android.com/studio and use SDK Manager to install the SDK packages. An emulator and system images are unnecessary. If you already have the tools, do not reinstall them. The installer does not fetch development tools. A full development environment can take several GB.

The default SDK location is ~/Library/Android/sdk. If yours is different, set ANDROID_SDK_ROOT to your SDK directory in Terminal before running setup. Use xcode-select --install if you need Apple's compiler.

## 2. Prepare the phone

1. Turn on the phone's hotspot and connect the Mac to it. Alternatively use the same private Wi-Fi.
2. Enable Developer options if necessary by tapping Build number seven times under About phone or Version. Enable USB debugging in Developer options.
3. Connect just the intended phone using a USB data cable and unlock it. Allow debugging for your own Mac. Leave the screen on during setup.

## 3. Install and pair once

Run in Mac Terminal after unzipping.

    cd "$HOME/Downloads/AirRelay-Trusted" && bash setup.sh

Setup compiles the app, installs the Mac receiver, installs the APK on the phone using adb -d install -r and opens the trust screen. Allow the app installation on your phone and the receiver's local-network access or incoming connections on the Mac if prompted. Downloads access permits saving to the normal receiving folder. No sudo is required.

Compare the two groups of four characters on the phone with Terminal. Tap Trust this Mac only if both match. The request expires after two minutes. Wait for confirmation on the phone and "Trusted phone: yes" in Terminal. If only the pairing step failed, retry with USB attached.

    ~/.local/bin/airrelay-gesture pair

This replaces the previous trusted phone. You can unplug USB and turn off USB debugging after setup. Closing Terminal is fine. Leave the Mac awake, logged in and on the same private network during wireless transfers. It may take a few seconds after a network change for the receiver to update.

## 4. Send a file

Phone to Mac — Select a photo, video, PDF or other file in Gallery or Files. Tap Share and then AirRelay. This starts sending the selected files immediately. Keep the share window open until verification. AirRelay can also display its own file tiles, which you can swipe left or right to send. Dragging out of other apps is not supported.

Mac to phone — Run the following command, choose a file in the Mac panel and click Send. Then open AirRelay on your phone, tap Download under From MacBook and choose where to save it.

    ~/.local/bin/airrelay-gesture ui

Alternatively type the following command with a space after send, drag a file from Finder into Terminal and press Return.

    ~/.local/bin/airrelay-gesture send "/path/to/file"

AirRelay copies the file bytes provided by the sending app. Select the original in the source app if it offers reduced-size or edited exports. The Android path verifies SHA-256 in both directions. The receiving folder is ~/Downloads/AirRelay, or ~/AirRelay/Received if Downloads is inaccessible. Existing names get a suffix. A Mac notification may briefly show an image preview on screen. Reduce Motion can change the animation.

Each file is limited to 2 GiB by default. The Mac keeps a temporary copy of outgoing files until removed in the panel or the receiver stops. Unknown-size Android sources can need a temporary phone copy. Allow free space on both sides. After an interruption, check for an already saved copy before retrying. Mac offers need to be queued again after a receiver restart.

## 5. Manage the connection

    ~/.local/bin/airrelay-gesture status
    ~/.local/bin/airrelay-gesture folder
    ~/.local/bin/airrelay-gesture stop
    ~/.local/bin/airrelay-gesture start
    ~/.local/bin/airrelay-gesture disable
    ~/.local/bin/airrelay-gesture revoke

Status reports the current Mac Wi-Fi IP, trust and receive folder. Folder opens the destination. Stop lasts until the next login or start. Disable stops the receiver and removes automatic startup. Start restores it. Revoke immediately withdraws phone access. Forget Mac on Android erases the local pairing. Re-pair by USB after revocation, app data loss, a phone change, or loss or expiration of the Mac's local certificate.

Only the first pairing needs a cable and code comparison. Network changes are handled using the last verified IP and local UDP discovery on port 48770. HTTPS uses port 8770 on the Mac Wi-Fi address. If discovery is blocked, run status, open AirRelay on the phone and enter the numeric Wi-Fi IP under Optional Mac Wi-Fi IP. Tap Find Mac. The certificate must still match. A network that blocks all device-to-device traffic requires switching to a different private network. Do not expose these ports to the internet.

The phone stores its credential encrypted with Android Keystore. The Mac stores a credential hash and a private local TLS identity under ~/.airrelay-gesture/identity. The certificate is issued for 3650 days. The Mac panel runs on 127.0.0.1, accessible to local programs. Use a trusted Mac account. Keep the local signing key and identity private. No permanent network credentials are sent in discovery messages.

## Troubleshooting

- Device unauthorized or not found — Unlock the phone, approve USB debugging for your Mac and check the cable. Only one USB phone should be attached.
- Update incompatible — The installed APK was signed with another key. Locate the original local signing key. Setup never uninstalls the old app. Uninstalling it yourself would erase that app's data.
- Port 8770 in use — Stop your old foreground receiver before re-running setup. Check status first.
- Mac offline — Check that the Mac is awake, login items allow the receiver, and local network access is enabled. Logs are in ~/.airrelay-gesture/error.log and receiver.log. Try the IP fallback above.
- Pair screen timed out — Unlock the phone, reconnect USB and run the pair command. Confirm both devices report success.
- Verification — Run python3 -B tests/verify.py from the extracted folder with a JDK and OpenSSL installed. These are local loopback tests, separate from a real USB, hotspot, Swift or Android UI test.
