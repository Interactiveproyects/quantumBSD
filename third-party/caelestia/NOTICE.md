# Caelestia Shell en QuantumBSD

Se utiliza el código QML y el plugin C++ de Caelestia, fijados a la revisión
392906cbcc7a6c8397f81af1140fb23020f964d7, que coincide con shell-main.zip.
https://github.com/caelestia-dots/shell

El proceso se integra a la sesión de QuantumBSD y usa el adaptador IPC de
Wayfire, los servicios de red y energía de QuantumBSD y estadísticas sysctl
de FreeBSD. Los módulos gráficos y animaciones provienen del proyecto original.
La librería Caelestia, M3Shapes, M3Colours y CAVA se compilan desde las fuentes
fijadas en prepare.py. Las licencias de cada fuente se distribuyen con el shell.
Las funciones exclusivas de Hyprland, como sus escritorios especiales, dependen
de un compositor compatible.
