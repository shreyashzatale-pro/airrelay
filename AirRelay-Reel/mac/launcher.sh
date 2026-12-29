#!/bin/bash
set -euo pipefail
DIR="$HOME/.airrelay-gesture"
LABEL=local.airrelay.gesture
P="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"
PY="$(cat "$DIR/python-path")"
export PATH="$(cat "$DIR/platform-tools"):/opt/homebrew/bin:/usr/local/bin:$PATH"
loaded() { launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1; }
stop_receiver() { if loaded; then launchctl bootout "$DOMAIN/$LABEL"; fi; }
case "${1:-status}" in
  preview) [[ $# -eq 2 && -f "$2" && -x "$DIR/AirRelayOverlay" ]] || { echo "A photo path and the native preview tool are required.";exit 1; }
           exec "$DIR/AirRelayOverlay" "$2" right ;;
  ui) exec /usr/bin/open "http://127.0.0.1:8770" ;;
  stop) stop_receiver;echo "Receiver stopped until login or start." ;;
  disable) stop_receiver; if [[ -f "$P" ]];then mv "$P" "$DIR/disabled.plist"; fi;echo "Login startup disabled." ;;
  start|enable)
    if [[ ! -f "$P" && -f "$DIR/disabled.plist" ]]; then mv "$DIR/disabled.plist" "$P";fi
    if ! loaded; then launchctl bootstrap "$DOMAIN" "$P"; fi
    echo "AirRelay loaded for this login and future logins." ;;
  status|"") exec "$PY" -B "$DIR/airrelay.py" status ;;
  *) exec "$PY" -B "$DIR/airrelay.py" "$@" ;;
esac
