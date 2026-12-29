#!/bin/bash
set -e
cd "$(dirname "$0")"
exec bash upgrade.sh "$@"
