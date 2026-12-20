import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules.common
import qs.modules.common.pill
import qs.modules.ii.pill

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property ShellScreen modelData
        readonly property bool opened: MateriumStart.islandOutput === modelData.name
        screen: modelData
        visible: opened
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "materium-inicio-isla"
        WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; left: true; bottom: true; right: true }
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: "#320c1116"
            MouseArea { anchors.fill: parent; onClicked: MateriumStart.close() }
        }
        MateriumGlass {
            id: glass
            width: Math.min(win.width - 28, 555)
            height: Math.min(win.height - y - 18, 445)
            y: Math.min(win.height * 0.2, Config.options?.material?.bar?.height + 12 || 52)
            anchors.horizontalCenter: parent.horizontalCenter
            radius: 25
            fallbackColor: "#f31b202b"
            overlayColor: "#1b202b"
            liquidLight: false
            border.color: PillTheme.frameBorder
            border.width: 1

            MouseArea { anchors.fill: parent }
            PillLauncher {
                open: win.opened
                morphCloseness: 1
                onRequestClose: MateriumStart.close()
                Component.onCompleted: if (win.opened) Qt.callLater(focusField)
            }
        }
    }
}
