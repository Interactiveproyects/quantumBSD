# Materium for QuantumBSD

Adaptation of the supplied Materium-Quantum-Linux sources to the native
QuantumBSD Wayfire/Quickshell session. The original GPL-3.0 license and the
iNiR shader credits accompany the integrated files.

The existing QuantumBSD launcher, dock, desktop icons, widgets, game bar,
control center and dynamic island remain available. The Materium desktop adds
the scenic wallpaper, a depth clock, glass cards, weather, music, system
metrics and battery widgets, plus the independent Clima application.

The supplied animated Yami wallpaper and the original welcome and installation
videos are distribution media, included in the ISO.

The iNiR interface is selectable from Personalizar → Estilos → Materium.
It adapts Elvislrd's supplied inir-niri layout to the native shell: a compact
rail, a left-side MPRIS player, glass control and resource panels, an audio
spectrum from the actual PulseAudio output monitor, and lyrics from MPRIS
metadata or a neighboring local LRC file. The animated Yami and Cordillera
wallpapers remain selectable. The glass shader is GPU accelerated; the
software rendering fallback uses a readable translucent surface. Music
controls require a player exposing MPRIS; the spectrum requires PulseAudio
output-monitor support. Lyrics appear when supplied by the player or LRC.

The complete Materium option now launches the original iNiR 3.2 runtime and
its pinned Material family and supplied profile. The native FreeBSD network,
resource and audio-monitor adapters are bundled by the reproducible build recipe
under inir-native/. QuantumBSD retains its boot media and session services.
The earlier Materium layout remains available through the iNiR toggle.

The network adapter uses FreeBSD interface and default-route information for
iNiR's online state. Weather queries use HTTPS and existing fallback providers.
YouTube Music uses the pinned yt-dlp universal Python archive (2026.12.12),
native QuickJS-ng 0.18.0 compiled from source, mpv, and bounded local JSON IPC.
An account or an external provider's access requirements are handled by the
service's normal login and availability mechanisms.
