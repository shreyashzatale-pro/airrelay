# AirRelay Turbo for the old Trusted interface

This is a Mac-only, backward-compatible update. It changes the installed Trusted receiver in place, with a private backup and automatic source rollback on a failed startup. It raises the default maximum to 100 GiB (107.4 GB), uses bounded 4 MiB streaming blocks, fixes missing receiving directories, and prints local Mac offer staging speed in Terminal. It keeps the installed phone app, original interface and receipt animation, certificates and pairing unchanged. No SDK, Java or Swift build is necessary.

## Installation
Extract to Downloads/AirRelay-Turbo, finish all transfers and download any existing Mac offers, then:
```bash
cd "$HOME/Downloads/AirRelay-Turbo" && bash upgrade.sh
```
Type y to confirm. If macOS blocks background execution, check System Settings → General → Login Items & Extensions. No need to turn on USB debugging or pair again.

## Finder Share Sheet / Quick Action (one-time manual setup)
Apple's Shortcuts app provides the supported integration; this does not install a native Share extension.
1. Open Shortcuts on the Mac. Create a new shortcut named AirRelay.
2. In Shortcut Details, turn on Show in Share Sheet and Use as Quick Action; enable Finder. Set accepted inputs to Files (not folders, not text; input must be an actual local file).
3. In Shortcuts Settings → Advanced, allow running scripts if prompted.
4. Add Run Shell Script, choose /bin/bash, set Input to Shortcut Input, and Pass Input to as arguments. Paste:
```bash
if [ "$#" -eq 0 ]; then
  echo "Select a file in Finder first."
  exit 1
fi
"$HOME/.local/bin/airrelay-gesture" send "$@"
```
The shortcut waits until the selected originals have been staged on the Mac; large files need time and additional free disk space. If prompted, allow access to the selected files. Optionally add Show Result with the shell output.
5. Finder: select the file(s) → Share → Shortcuts → AirRelay, or right-click → Quick Actions → AirRelay. If Shortcuts is missing, Share → Edit Extensions and enable Shortcuts.
6. On the phone, open AirRelay → From MacBook → Download, then choose an actual storage location.

## WhatsApp and AirPlay
Finder Share → Edit Extensions checks the available Sharing extensions. Enable WhatsApp if installed and listed. If it is absent or does not support that file type, AirRelay cannot add it; attach the file from inside WhatsApp instead. AirPlay streams compatible media/screens; it is not PDF or general file transfer. AirDrop is Apple's nearby file-sharing feature for supported Apple devices.

## Limits
- No guaranteed 100 MB/s. The Realme 5i radio, hotspot, storage and encryption determine real throughput. The previous implementation did not impose a bandwidth cap.
- Known-length Android input streams use the existing 64-bit length code. Unknown-length providers still have the old 2 GiB phone staging cap. This package does not rebuild the APK.
- The 100 GiB server limit is not a claim of a successful physical 100 GiB transfer. Test first with a smaller file, then a larger known-size file on both devices. A 64 GB phone cannot hold 80 GB internally.
- The existing protocol has whole-file retry, not persistent partial-file resume. A Mac-to-phone offer is still staged as a complete temporary copy; ensure free space, and remove finished offers from the local panel. It is not retained across receiver restart. No remote IPv6/WireGuard changes here.
- The existing SHA-256 integrity checks remain. No firewall ports changed, no compression, no SDK or signing key changes.
- The Linux/JVM loopback tests cover byte identity and receiver code; the macOS startup, Finder shortcut and actual Android networking are not native-tested.

## Rollback
Finish all transfers, then stop the receiver, restore airrelay.py from the backup path printed by upgrade.sh, and start again. The previous APK and identity files never change.
