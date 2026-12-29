#!/bin/bash
set -euo pipefail
D="$HOME/.airrelay-gesture"
BIN="$HOME/.local/bin/airrelay-gesture"
B="$D/reel-rollback"
[[ -f "$B/airrelay.py" && -f "$B/launcher" ]] || { echo 'No prior receiver saved.';exit 1; }
"$BIN" stop
install -m 600 "$B/airrelay.py" "$D/airrelay.py"
install -m 700 "$B/launcher" "$BIN"
"$BIN" start
"$BIN" status
