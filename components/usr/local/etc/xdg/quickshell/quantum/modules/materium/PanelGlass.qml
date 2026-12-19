import QtQuick
import Quickshell
import qs.services
import "inir/vidrio" as Inir

// The panel samples one reduced-size still of the current wallpaper.
Item {
    id: root
    property real radius: 16
    required property point position
    required property size screenSize
    readonly property bool software: Quickshell.env("QUANTUM_GRAPHICS_MODE") === "pixman" || Quickshell.env("QT_QUICK_BACKEND") === "software"
    readonly property bool glass: Settings.appearance.blur && Settings.appearance.glass.panels && !software
    Loader {
        anchors.fill: parent
        active: root.visible && root.glass && root.width > 0 && root.height > 0
        sourceComponent: Item {
            Inir.WallpaperTexture {
                id: texture
                width: Math.max(1, root.screenSize.width / 2)
                height: Math.max(1, root.screenSize.height / 2)
                wallpaper: Settings.stillUrl(Settings.appearance.wallpaper)
                active: true
            }
            Inir.LiquidGlass {
                anchors.fill: parent
                textureSource: texture.texture
                textureReady: texture.ready
                position: root.position
                screenSize: root.screenSize
                radius: root.radius
                surface: Theme.materiumChrome
                highlight: Theme.materiumInk
                light: !Theme.dark
                amount: Settings.materium.blur
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theme.alpha(Theme.materiumChrome, root.glass ? 0.24 : Settings.appearance.glass.panels ? Math.max(.82, Theme.glassOpacity("panels")) : 0.97)
        border.color: Theme.alpha(Theme.materiumInk, 0.58)
        border.width: 1
    }
}
