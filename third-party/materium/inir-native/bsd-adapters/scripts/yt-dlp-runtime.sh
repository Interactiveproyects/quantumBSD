#!/bin/sh
# Native, pinned yt-dlp and QuickJS shipped with Materium.
set -eu
dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec /usr/local/bin/python3.12 "$dir/native-tools/yt-dlp" "$@"
