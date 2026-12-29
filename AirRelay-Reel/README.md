# AirRelay Reel Edition 4.1
Upgrade for AirRelay Trusted 4.0 and the repaired Mac receiver. This is an original UI with a comparable interaction. It does not copy the reference application's interface.

## Upgrade once
1. Save and extract AirRelay-Reel.zip on your Mac. Keep the existing ~/.airrelay-gesture directory and the installed Android app. Turn on USB debugging temporarily and connect the unlocked Realme 5i with a data cable. Keep the Mac connected to the hotspot.
2. Finish any pending transfers and offers. Run:
   ```bash
   cd "$HOME/Downloads/AirRelay-Reel" && bash upgrade.sh
   ```
3. Accept SDK license prompts if you agree. Confirm the receiver restart when prompted. Approve Android's app update if prompted. The APK is built locally and installed with adb install -r using the existing signing key. You do not need to pair again. The build needs an existing JDK, ADB, Python and Apple Command Line Tools. If the Android 35 SDK and build tools are missing, the script installs them into a disposable temporary directory. Its EXIT trap removes only this directory. Any existing installed SDK packages, Java, ADB, scrcpy and personal files remain untouched. The initial download needs internet; ordinary sharing works locally.
4. The new native shelf opens automatically. Disconnect USB after the app update and turn off USB debugging. For subsequent sharing the Mac needs to be awake, logged in, on the same private network, and have AirRelay running. If macOS prompts for local network, incoming connection, or file access, approve the minimum permissions needed.

## Phone to Mac
Gallery or Files → select one or more files → Share → AirRelay. A floating preview of the first selected file appears. Hold and drag it down into the MacBook target, release to send all selected items. Send now is the accessible alternate action. The source apps choose what original bytes they expose. No extra compression is applied. Keep the transfer screen open until verified. If Gallery cannot share the original, use Files to select it.

The Mac shelf appears automatically on the right. It receives live progress snapshots from the actual bytes read by the receiver. A thumbnail/icon enters the shelf, and a green verification state appears after SHA-256 and disk verification. The original is saved as a file in the configured destination. Drag a completed tile into Finder or another app that accepts file URLs. Double-click to reveal it in Finder. Dragging offers a copy operation; the original remains in the receive folder. The shelf shows up to three recent transfers, while the actual files remain in Downloads/AirRelay (or AirRelay/Received if Downloads was inaccessible).

## Mac to phone
Run `~/.local/bin/airrelay-gesture shelf` to open the native shelf. Drop one or more local files from Finder into the green drop target. This queues originals for the phone. Open AirRelay on Android and choose Download under From MacBook. Choose a save location using the system picker. The Mac shelf's outgoing progress appears when downloading begins and is marked verified only when the phone confirms the saved bytes. The Mac offers are temporary staged copies; the receiver's existing UI lets you remove them. The receiver restart clears pending offers. Dragging directly from the installed shelf to an Android app is not an OS-level drag session; Android still uses the download picker.

## Commands
- `~/.local/bin/airrelay-gesture shelf` opens the new native panel.
- `~/.local/bin/airrelay-gesture status` checks receiver and pairing.
- `~/.local/bin/airrelay-gesture ui` opens the optional original Mac panel.
- `~/.local/bin/airrelay-gesture folder` opens saved originals.
- `~/.local/bin/airrelay-gesture stop` and `start` manage the receiver.
- Pin keeps the native shelf open; close it or it exits after two minutes without a state change. A later transfer starts it again.
- If discovery is blocked, enter the Mac's current private IPv4 address in the phone app. The saved certificate remains required. No cloud or external service.
- Per-file limit remains 2 GiB. Unknown-size content may need temporary Android storage. Sending an original from Mac needs a temporary local staging copy. The Mac native animation is a receiver-side view of real progress; a small file may complete before the shelf launches, and Wi-Fi can cause visible differences in timing. Android Gallery cannot be modified by this APK, so the drag gesture takes place within the AirRelay share screen.

## Testing and rollback
The existing certificate pin, one-use pairing, encrypted phone token, SHA-256 codec, transfer endpoints and default LaunchAgent stay the same. Mac stores a small private event snapshot under its existing identity directory. Tests use a real Python receiver and desktop JVM, including a slow upload that captures intermediate bytes and a failed checksum. The Android Java syntax and shell scripts are checked. Swift/AppKit and Android UI behavior must be tested on a real Mac and phone. No signed APK or macOS executable is shipped; both are compiled locally. Demo MP4 is a silent simulation.

The upgrade keeps the prior receiver and command in ~/.airrelay-gesture/reel-rollback. To restore the previous Mac receiver, run `bash rollback.sh` from this folder after any transfers finish. Your new phone APK continues to use the original protocol. Keep the signing key and identity directory private. Never uninstall the phone app unless you intend to reset its data and pairing.
