import QtQuick
import QtQuick.Controls
import Quickshell
import qs.services
import qs.components
import "../materium/inir/vidrio" as Inir

Item {
    id: root
    required property var panelWindow
    required property Item textureSource
    required property bool textureReady
    property real value: 0
    property string icon: ""
    signal moved(real value)
    signal iconClicked()
    readonly property bool softwareRendering: Quickshell.env("QUANTUM_GRAPHICS_MODE") === "pixman" || Quickshell.env("QT_QUICK_BACKEND") === "software"
    implicitHeight: 54

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: Theme.alpha(Theme.surfaceHighest, 0.74)
        border.color: Theme.alpha(Theme.fg, 0.12)
    }
    IconButton {
        anchors.left: parent.left
        anchors.leftMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        icon: root.icon
        onClicked: root.iconClicked()
    }
    Txt {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(root.value * 100) + "%"
        font.pixelSize: Theme.textSmall
    }
    Slider {
        id: slider
        x: 48
        width: Math.max(1, parent.width - 104)
        height: parent.height
        from: 0
        to: 1
        Binding { target: slider; property: "value"; value: root.value; when: !slider.pressed }
        onMoved: root.moved(value)
        background: Rectangle {
            x: slider.leftPadding
            y: (slider.height - height) / 2
            width: slider.availableWidth
            height: 12
            radius: 6
            color: Theme.alpha(Theme.fg, 0.14)
            Rectangle {
                width: Math.max(0, parent.width * slider.visualPosition)
                height: parent.height
                radius: parent.radius
                color: Theme.primary
            }
        }
        handle: Item {
            id: thumb
            width: 42
            height: 30
            x: slider.leftPadding + slider.visualPosition * Math.max(0, slider.availableWidth - width)
            y: (slider.height - height) / 2
            scale: slider.pressed ? 1.12 : 1
            Behavior on scale { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
            Behavior on x { enabled: !slider.pressed; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Rectangle {
                anchors.fill: parent
                radius: 15
                gradient: Gradient {
                    GradientStop { position: 0; color: Theme.alpha(Theme.primary, 0.96) }
                    GradientStop { position: 1; color: Theme.alpha(Theme.panelBase, 0.95) }
                }
                border.color: Theme.alpha(Theme.fg, 0.68)
            }
            Loader {
                anchors.fill: parent
                active: !root.softwareRendering && root.textureReady && Settings.appearance.blur
                sourceComponent: Inir.LiquidGlass {
                    textureSource: root.textureSource
                    textureReady: root.textureReady
                    position: thumb.mapToItem(null, 0, 0)
                    screenSize: Qt.size(root.panelWindow.width, root.panelWindow.height)
                    radius: 15
                    surface: Theme.primary
                    highlight: Theme.fg
                    light: !Theme.dark
                    amount: slider.pressed ? 1.0 : 0.75
                }
            }
            Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.topMargin: 3
                width: 24
                height: 2
                radius: 1
                color: "#bfffffff"
            }
        }
    }
}
