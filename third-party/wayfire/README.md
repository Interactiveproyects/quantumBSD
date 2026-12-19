# X11/Pixman compatibility

Wayfire 0.11.0 is covered by the accompanying MIT license. Upstream source:
https://github.com/WayfireWM/wayfire/tree/v0.11.0.

The X11 shared-memory backend can operate without a DRM render node. The
shipped upstream executable instead terminates before probing its Pixman
renderer in that case. The source patch permits this specific backend.
For the pinned QuantumBSD release executable, prepare-compat.py produces a
separate, byte-for-byte reproducible companion with the corresponding
startup branch bypassed. It is only invoked by the X11/Pixman session. The
ordinary Wayfire executable and plugins remain the original package.
