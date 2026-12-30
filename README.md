# QuantumBSD

QuantumBSD es una distribución de escritorio de código abierto basada en FreeBSD 15.1-RELEASE para equipos amd64. La versión actual es **QuantumBSD 2.9 Pulsar RC**. El proyecto se desarrolla en colaboración entre Telmo e Interactive Proyects.

Incluye interfaces Winztum, Materium, Serpantium, Caelestial, Lunarium, Nimbus y Aurora, un medio Live con instalador, Centro Quantum y actualizaciones firmadas. La compatibilidad de hardware y aplicaciones depende de los controladores y de cada aplicación.

**[Descargar la ISO oficial en SourceForge](https://sourceforge.net/projects/quantumbsd/)** · [Sitio del proyecto](https://quantumbsd.sourceforge.io/)

## Código fuente

- [Escritorio](components/) — tema Metro, optimización, Barra de Juego y otros componentes de la sesión.
- [Medio Live](live/) — instalador, distribución compartida y reparador del inicio con recuperación de UFS.
- [Actualizador](client/) y [empaquetado](packaging/) — código del cliente y herramientas de generación de paquetes.

El medio Live incorpora estos componentes a una imagen base de FreeBSD con sus dependencias y recursos. Las descargas de la ISO se publican en SourceForge. El catálogo firmado y las instrucciones para activar el canal están en [quantumbsd-updates](https://github.com/Interactiveproyects/quantumbsd-updates).

## Licencias

La [licencia del proyecto](LICENSE) es BSD de 3 cláusulas. La [adaptación de la Barra de Juego](third-party/moonos-game-bar/) conserva sus créditos y su licencia GPL-3.0.

## Publicación automática

Cada cambio incorporado a `main` ejecuta GitHub Actions. Si cambia el
contenido del escritorio, el flujo asigna una versión superior, compila el
paquete en FreeBSD, firma y verifica el catálogo y lo publica en
[quantumbsd-updates](https://github.com/Interactiveproyects/quantumbsd-updates).
Actualizaciones muestra esa versión en las instalaciones con el canal firmado
habilitado. Los cambios del Live, del instalador y del kernel se distribuyen
mediante sus ISO.
