import QtQuick
import QtQuick.Effects
import QtMultimedia
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs.services
import qs.components
import "materium"
import "materium/inir/vidrio" as Inir

// Fondo de pantalla en cada monitor. Al cambiarlo, el nuevo se revela con un
// círculo que crece desde el centro, con un anillo de luz en el borde.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property ShellScreen modelData
        // «quantum:live» = fondo vivo (el átomo de Quantum animado); si no, una imagen
        readonly property bool live: Settings.appearance.wallpaper === "quantum:live"
        // la imagen que revela el círculo (en los fondos animados, un cuadro fijo del video)
        readonly property string source: !live && wall ? Settings.stillUrl(wall) : ""
        // Fondos animados (video o GIF): se pausan con juegos o videos a pantalla completa,
        // el Modo juego, la batería baja o la pantalla bloqueada
        readonly property string wall: Settings.resolveWallpaper(Settings.appearance.wallpaper)
        readonly property string bundledClip: Settings.bundledClip(wall)
        readonly property bool anim: Settings.isAnimated(wall)
        readonly property var battery: UPower.displayDevice
        readonly property bool lowBattery: (battery?.isLaptopBattery ?? false) && (battery?.percentage ?? 1) < 0.2
                                           && battery?.state !== UPowerDeviceState.Charging
        // también se pausa detrás de una ventana maximizada (no se ve y ahorra CPU: el video cuesta ~9 % de un núcleo)
        readonly property bool covered: !!Wm.active && !Wm.active.minimized && ((Wm.active.fullscreen ?? false) || (Wm.active.maximized ?? false))
        readonly property bool paused: Shell.gameMode || covered || lowBattery || Shell.locked
        // radio del círculo que revela el fondo nuevo
        property real radius: 0
        readonly property real maxRadius: Math.hypot(width, height) / 2 + 40
        property bool revealing: false

        screen: modelData
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "quantum-background"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: Theme.surface

        Component.onCompleted: under.source = source
        onSourceChanged: {
            if (!under.source.toString() || Theme.animMult === 0)
                under.source = source;
            else
                over.source = source;
        }

        component Wall: Image {
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            sourceSize: Qt.size(win.width, win.height)
        }

        // el fondo actual
        Wall { id: under; visible: !win.live }

        // el fondo animado, encima del cuadro fijo (aparece con un fundido cuando ya corre).
        // Se crea un reproductor NUEVO por cada fondo (Repeater con la ruta como modelo): antes se reutilizaba
        // el mismo y, si el anterior estaba en pausa (ventana maximizada, Modo juego…) o el cambio de archivo
        // lo detenía, el nuevo nunca arrancaba y solo se veía la imagen fija.
        Repeater {
            id: animRep
            model: win.anim && !win.live && !win.bundledClip ? [win.wall] : []
            Loader {
                id: animLayer
                required property string modelData
                anchors.fill: parent
                sourceComponent: Settings.isVideo(modelData) ? videoC : gifC
                property bool ready: false
                property int tries: 0
                opacity: ready && !win.revealing ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 450 } }
                // si el reproductor falla (archivo aún copiándose, decodificador ocupado…), se reintenta hasta 2 veces
                function retry(): void {
                    if (tries >= 2) return;
                    tries++; ready = false; active = false; retryT.restart();
                }
                Timer { id: retryT; interval: 1200; onTriggered: animLayer.active = true }
            }
        }
        Repeater {
            model: win.bundledClip ? [win.bundledClip] : []
            BundledWallpaper {
                required property string modelData
                clip: modelData
                paused: win.paused
                opacity: win.revealing ? 0 : 1
            }
        }
        // ruta → URL de archivo (los nombres con #, % o ? rompían «file://» + ruta)
        function fileUrl(p: string): string {
            return "file://" + p.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F");
        }
        Component {
            id: videoC
            Video {
                id: vid
                readonly property Item host: parent
                source: win.fileUrl(host.modelData)
                fillMode: VideoOutput.PreserveAspectCrop
                loops: MediaPlayer.Infinite
                muted: true
                autoPlay: false
                readonly property bool hold: win.paused
                onHoldChanged: hold ? pause() : play()
                // arranca explícitamente al crearse (y se pausa enseguida si no se ve: así queda el primer cuadro listo)
                Component.onCompleted: { play(); if (hold) Qt.callLater(pause); }
                onPlaybackStateChanged: if (playbackState === MediaPlayer.PlayingState) host.ready = true
                onErrorOccurred: host.retry()
            }
        }
        Component {
            id: gifC
            AnimatedImage {
                readonly property Item host: parent
                source: win.fileUrl(host.modelData)
                fillMode: Image.PreserveAspectCrop
                cache: false
                playing: !win.paused
                onStatusChanged: {
                    if (status === Image.Ready) host.ready = true;
                    else if (status === Image.Error) host.retry();
                }
            }
        }

        // el fondo nuevo: se carga escondido y se muestra a través del círculo
        Wall {
            id: over
            visible: false
            onStatusChanged: {
                if (status === Image.Ready && source.toString() === win.source) {
                    win.radius = 0;
                    win.revealing = true;
                    reveal.restart();
                }
            }
        }
        NumberAnimation {
            id: reveal
            target: win
            property: "radius"
            to: win.maxRadius
            duration: Math.round(1100 * Math.max(0.5, Theme.animMult))
            easing.type: Easing.InOutCubic
            // al terminar, el nuevo pasa a ser el de abajo
            onFinished: under.source = over.source
        }
        Connections {
            target: under
            function onStatusChanged() {
                if (under.status === Image.Ready && under.source === over.source) {
                    win.revealing = false;
                    over.source = "";
                }
            }
        }

        Item {
            id: mask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle {
                x: parent.width / 2 - win.radius
                y: parent.height / 2 - win.radius
                width: win.radius * 2
                height: width
                radius: win.radius
                color: "white"
            }
        }
        MultiEffect {
            anchors.fill: parent
            visible: win.revealing && !win.live
            source: over
            maskEnabled: true
            maskSource: mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 0.2
        }
        // anillo de luz con los colores de Quantum en el borde del círculo
        Rectangle {
            visible: win.revealing && !win.live && win.radius < win.maxRadius - 1
            x: win.width / 2 - win.radius
            y: win.height / 2 - win.radius
            width: win.radius * 2
            height: width
            radius: win.radius
            color: "transparent"
            border.width: 3
            border.color: Theme.alpha(Theme.brandCyan, 0.7 * (1 - win.radius / win.maxRadius))
        }

        Loader {
            anchors.fill: parent
            active: (Parts.shell === "materium" || Settings.materium.sharedFeatures) && Settings.materium.homeCenter && !Shell.materiumNativeReady
            sourceComponent: Item {
                Inir.WallpaperTexture {
                    id: texture
                    anchors.fill: parent
                    wallpaper: win.source
                    active: Settings.appearance.blur && !win.anim && !win.live
                        && Quickshell.env("QT_QUICK_BACKEND") !== "software"
                }
                HomeSurface {
                    anchors.fill: parent
                    screen: win.modelData
                    wallpaperTexture: texture.texture
                    wallpaperReady: texture.ready
                    foregroundSource: win.anim || win.live ? "" :
                        win.wall === Settings.cordilleraWallpaper ? Quickshell.shellDir + "/assets/materium/cordillera-frente.webp" :
                        Settings.materium.foreground ? "file://" + Settings.materium.foreground : ""
                }
            }
        }

        // Un secreto: cada tanto (8 a 20 minutos) una mariposa rosada cruza el fondo volando.
        // No sale con juegos, pantalla completa ni bloqueo. QUANTUM_BUTTERFLY=<segundos> para probarla.
        Item {
            id: butterfly
            property real t: -1                       // 0..1 mientras vuela
            property real flap: 0
            property real startY: win.height * 0.4
            property bool rtl: false
            visible: t >= 0
            width: 46; height: 46
            x: (rtl ? 1 - t : t) * (win.width + 120) - 60
            y: startY - Math.sin(t * Math.PI) * win.height * 0.12 + Math.sin(t * 18) * 18
            rotation: (rtl ? -1 : 1) * (8 * Math.cos(t * 18))
            Image {
                anchors.fill: parent
                source: Quickshell.shellDir + "/assets/mariposa-izq.svg"
                sourceSize: Qt.size(92, 92)
                transform: Scale { origin.x: 23; xScale: 0.25 + 0.75 * Math.abs(Math.cos(butterfly.flap)) }
            }
            Image {
                anchors.fill: parent
                source: Quickshell.shellDir + "/assets/mariposa-der.svg"
                sourceSize: Qt.size(92, 92)
                transform: Scale { origin.x: 23; xScale: 0.25 + 0.75 * Math.abs(Math.cos(butterfly.flap)) }
            }
            Image {
                anchors.fill: parent
                source: Quickshell.shellDir + "/assets/mariposa-cuerpo.svg"
                sourceSize: Qt.size(92, 92)
            }
            FrameAnimation {
                running: butterfly.t >= 0
                onTriggered: {
                    butterfly.flap += frameTime * 11;
                    butterfly.t += frameTime / 11;            // cruza en 11 s
                    if (butterfly.t > 1) butterfly.t = -1;
                }
            }
            Timer {
                readonly property int test: parseInt(Quickshell.env("QUANTUM_BUTTERFLY") || "0")
                running: true
                interval: test > 0 ? test * 1000 : (8 + Math.random() * 12) * 60000
                repeat: true
                onTriggered: {
                    if (!win.paused && butterfly.t < 0) {
                        butterfly.startY = win.height * (0.25 + 0.35 * Math.random());
                        butterfly.rtl = Math.random() < 0.5;
                        butterfly.t = 0;
                    }
                    if (test <= 0) interval = (8 + Math.random() * 12) * 60000;
                }
            }
        }

        // Fondo vivo: se pausa con juegos, ventanas a pantalla completa o maximizadas,
        // el modo juego o la pantalla bloqueada, para no gastar batería ni gráfica.
        LazyLoader {
            active: win.live
            LiveWallpaper {
                parent: win.contentItem
                anchors.fill: parent
                running: !Shell.gameMode && !(Wm.active?.fullscreen ?? false) && !(Wm.active?.maximized ?? false)
                         && Settings.windows.animations !== "none"
            }
        }
    }
}
