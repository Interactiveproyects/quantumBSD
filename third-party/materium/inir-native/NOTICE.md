# Créditos y licencias

Este repositorio (**inir-niri**) es la capa de personalización de **Elvislrd**:
widgets, popups y archivos de configuración. No incluye el shell ni el compositor.

## Proyectos de terceros

| Proyecto | Autor | Licencia | Enlace |
|---|---|---|---|
| **iNiR** (shell de Quickshell) | [snowarch](https://github.com/snowarch) | GPL-3.0 | https://github.com/snowarch/iNiR |
| **niri** (compositor Wayland) | [YaLTeR](https://github.com/YaLTeR) | GPL-3.0-or-later | https://github.com/YaLTeR/niri |
| **Quickshell** | [quickshell-mirror](https://github.com/quickshell-mirror) | LGPL-3.0 | https://github.com/quickshell-mirror/quickshell |

niri y Quickshell **no** se distribuyen aquí: se instalan desde los repositorios
de tu distribución.

## Archivos derivados de iNiR

Varios archivos de `widgets/`, `popups/`, `common/`, `iris/` y `config/inir/`
parten del código de iNiR y por eso se distribuyen bajo **GPL-3.0**
(ver [`LICENSE`](LICENSE)).

Las capturas de `docs/screenshots/` son mías y del wallpaper incluido; puedes
usarlas para mostrar el setup.

El shader `LiquidGlass.frag` y su compilación QSB provienen de iNiR
(snowarch y colaboradores) y se distribuyen bajo GPL-3.0.

## Contacto

- GitHub: https://github.com/Elvislrd

## Integración de Materium en QuantumBSD

La forma Materium usa el runtime de iNiR sobre Wayfire, con el perfil del usuario
en un directorio separado. Las opciones del compositor Niri del archivo KDL
se adaptan a los controles nativos de QuantumBSD: ventanas y espacios de
trabajo, mouse y touchpad, cursores, pantalla y barra. Se conservan los atajos
y servicios de la sesión QuantumBSD. Los comandos de arranque de Niri, el
agente de autenticación de Linux y las rutas de systemd, cgroups y entornos
Python de Arch no se ejecutan en FreeBSD.

El perfil actualizado corrige los imports de widgets para iNiR 3.2 y usa el
fondo elegido en QuantumBSD. La migración actualiza también los widgets
instalados previamente sin reemplazar las preferencias del usuario.

El motor de navegación YouTube Music usa los módulos InnerTube, net y ytmusic_auth
de [inir-accel](https://github.com/snowarch/inir-accel) (Hikari, LGPL-3.0-only),
compilados nativamente para FreeBSD. La receta fija la revisión y verifica
la descarga. La reproducción emplea el mpv y yt-dlp ya integrados.
