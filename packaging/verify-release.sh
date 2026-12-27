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
# The disposable package root represents a FreeBSD installation. QuickJS is a
# native executable, so provide the base runtime library it normally sees.
mkdir -p "$work/installed/lib" "$work/installed/libexec" "$work/installed/var/run"
cp /lib/libc.so.7 /lib/libm.so.5 /lib/libthr.so.3 "$work/installed/lib/"
# The Rust InnerTube executable uses FreeBSD's base unwinding library.
if [ -f /lib/libgcc_s.so.1 ]; then
    cp /lib/libgcc_s.so.1 "$work/installed/lib/"
else
    cp /usr/lib/libgcc_s.so.1 "$work/installed/lib/"
fi
cp /libexec/ld-elf.so.1 "$work/installed/libexec/"
# The native QML plugins use Qt, Mesa and multimedia libraries installed by
# the QuantumBSD desktop. Seed the disposable root with the same libraries
# from the FreeBSD build environment so pkg can validate their SONAMEs.
for directory in /lib /usr/lib /usr/local/lib; do
    mkdir -p "$work/installed$directory"
    for library in "$directory"/*.so*; do
        if [ -f "$library" ]; then
            cp -L "$library" "$work/installed$directory/"
        fi
    done
done
if [ -f /var/run/ld-elf.so.hints ]; then
    cp /var/run/ld-elf.so.hints "$work/installed/var/run/"
fi
# pkg resolves required SONAMEs against the installed-package database.
# Copy the build machine metadata into the disposable desktop root, whose
# shared libraries were copied above. The signed package itself is still
# installed and checksum-verified from the newly built catalog.
mkdir -p "$work/installed/var/db/pkg"
cp /var/db/pkg/local.sqlite "$work/installed/var/db/pkg/local.sqlite"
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
test -x "$work/installed/usr/local/bin/quantum-center"
test -x "$work/installed/usr/local/bin/quantum-displays"
test -x "$work/installed/usr/local/bin/quantum-aero-network"
grep -q 'root.needed = false;' "$work/installed/usr/local/etc/xdg/quickshell/quantum/modules/Splash.qml"
test -x "$work/installed/usr/local/libexec/quantum-bsd/network"
native="$work/installed/usr/local/etc/xdg/quickshell/quantum/modules/materium/inir-native/runtime/scripts"
"$native/native-tools/qjs" -e 'if (6 * 7 !== 42) throw Error("QuickJS")'
"$native/yt-dlp-runtime.sh" --version
"$native/innertube-runtime.sh" ping | grep -q '"available":true'
serp="$work/installed/usr/local/etc/xdg/quickshell/quantum/modules/serpantium/native"
test -f "$serp/src/quickshell/Bar.qml" || test -f "$serp/src/quickshell/bar/Bar.qml"
test -x "$serp/bin/serpantinum-core"
cael="$work/installed/usr/local/etc/xdg/quickshell/quantum/modules/caelestial/native"
test -f "$cael/runtime/modules/drawers/Drawers.qml"
test -f "$cael/lib/qml/M3Shapes/qmldir"
test -f "$cael/lib/qml/Caelestia/Services/qmldir"
env LD_LIBRARY_PATH="$cael/lib:$cael/lib/qml/Caelestia/lib" ldd "$cael/lib/qml/Caelestia/lib/libcaelestia-services.so" > "$work/caelestia-ldd"
if grep -q "not found" "$work/caelestia-ldd"; then
    cat "$work/caelestia-ldd"
    exit 1
fi
"$pkg" -r "$work/installed" check -s quantum-game-bar
printf 'Catálogo firmado y paquete %s verificados.\n' "$version"
