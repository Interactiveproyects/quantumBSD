#!/bin/sh
# Test the signed catalog and package in a disposable FreeBSD root.
set -eu
repository=$(realpath "$1")
key=$(realpath "$2")
version=$3
pkg=/usr/local/sbin/pkg-static
work=$(mktemp -d)
trap 'python3.12 -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$work"' EXIT
mkdir "$work/repos" "$work/db" "$work/installed"
cat > "$work/repos/QuantumDesktop.conf" <<EOF
QuantumDesktop: {
    url: "file://$repository",
    enabled: yes,
    signature_type: "pubkey",
    pubkey: "$key"
}
EOF
"$pkg" -o "PKG_DBDIR=$work/db" -R "$work/repos" update -f -r QuantumDesktop
test "$("$pkg" -o "PKG_DBDIR=$work/db" -R "$work/repos" rquery -U -r QuantumDesktop '%v' quantum-game-bar)" = "$version"
"$pkg" -r "$work/installed" add "$repository/quantum-game-bar-$version.pkg"
test "$("$pkg" -r "$work/installed" query '%v' quantum-game-bar)" = "$version"
test "$(cat "$work/installed/usr/local/share/quantum/game-bar-version")" = "$version"
test -x "$work/installed/usr/local/bin/quantum-optimize"
test -x "$work/installed/usr/local/bin/quantum-theme"
test -x "$work/installed/usr/local/libexec/quantum-bsd/network"
native="$work/installed/usr/local/etc/xdg/quickshell/quantum/modules/materium/inir-native/runtime/scripts"
"$native/native-tools/qjs" -e 'if (6 * 7 !== 42) throw Error("QuickJS")'
"$native/yt-dlp-runtime.sh" --version
"$pkg" -r "$work/installed" check -s quantum-game-bar
printf 'Catálogo firmado y paquete %s verificados.\n' "$version"
