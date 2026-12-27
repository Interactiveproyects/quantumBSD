#!/bin/sh
# Register the signed desktop channel in a FreeBSD image mounted for building.
set -eu
root=$(realpath "$1")
channel=$(realpath "$2")
source=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
[ "$root" != / ] && [ -f "$root/etc/quantumbsd-live" ] || exit 1
(
 cd "$channel/bootstrap"
 read -r wanted member < seed.sha256
 [ "$member" = quantum-game-bar-3.pkg ]
 [ "$(sha256 -q "$member")" = "$wanted" ]
)
install -d -m 0755 "$root/usr/local/etc/pkg/keys" "$root/usr/local/etc/pkg/repos"
install -m 0644 "$channel/keys/repository.pub" "$root/usr/local/etc/pkg/keys/quantumbsd-desktop.pub"
install -m 0644 "$source/client/QuantumDesktop.conf" "$root/usr/local/etc/pkg/repos/QuantumDesktop.conf"
install -m 0755 "$source/client/update-system" "$root/usr/local/libexec/quantum-bsd/update-system"
install -m 0755 "$source/client/updates" "$root/usr/local/libexec/quantum-bsd/updates"
install -m 0755 "$source/live/usr/local/etc/rc.d/quantum_offline_update" "$root/usr/local/etc/rc.d/quantum_offline_update"
if ! chroot "$root" /usr/local/sbin/pkg-static info -e quantum-game-bar; then
 install -m 0644 "$channel/bootstrap/quantum-game-bar-3.pkg" "$root/tmp/quantum-game-bar-3.pkg"
 chroot "$root" /usr/local/sbin/pkg-static add /tmp/quantum-game-bar-3.pkg
 unlink "$root/tmp/quantum-game-bar-3.pkg"
fi
