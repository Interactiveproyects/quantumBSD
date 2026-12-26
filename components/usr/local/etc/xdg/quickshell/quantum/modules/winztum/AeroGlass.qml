import QtQuick
import Quickshell
import qs.services
import "../materium/inir/vidrio" as Texture

Item {
    id: root
    required property point position
    required property size screenSize
    property string frame: "panel"
    readonly property bool accelerated: Quickshell.env("QUANTUM_GRAPHICS_MODE") !== "pixman" && Quickshell.env("QT_QUICK_BACKEND") !== "software" && Settings.appearance.blur
    Rectangle {
        anchors.fill: parent
        radius: root.frame === "panel" ? 0 : 12
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.dark ? "#669ab7" : "#dbeaf2" }
            GradientStop { position: 0.43; color: Theme.dark ? "#365c77" : "#a9ccd9" }
            GradientStop { position: 1; color: Theme.dark ? "#16364d" : "#779bab" }
        }
    }
    Loader {
        anchors.fill: parent
        active: root.visible && root.accelerated
        sourceComponent: Item {
            Texture.WallpaperTexture {
                id: wallpaper
                width: Math.max(1, root.screenSize.width / 2)
                height: Math.max(1, root.screenSize.height / 2)
                wallpaper: Settings.stillUrl(Settings.appearance.wallpaper)
                active: true
            }
            ShaderEffect {
                anchors.fill: parent
                visible: wallpaper.ready
                property Item texUnit: wallpaper.texture
                property vector4d place: Qt.vector4d(root.position.x, root.position.y, root.screenSize.width, root.screenSize.height)
                property vector4d tint: Qt.vector4d(0.16, 0.50, 0.65, 1.0)
                property size surfaceSize: Qt.size(width, height)
                fragmentShader: Qt.resolvedUrl("AeroGlass.frag.qsb")
            }
        }
    }
    AeroFrame { anchors.fill: parent; frame: root.frame; opacity: 0.78 }
}
