#!/bin/sh
# Native FreeBSD version of the original iNiR InnerTube commands.
dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec "$dir/native-tools/quantum-innertube" "$@"
