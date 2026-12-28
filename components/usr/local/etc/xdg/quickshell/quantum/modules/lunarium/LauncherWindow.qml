import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
PanelWindow {
    screen: Wm.screen
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quantum-lunarium-launcher"
    exclusionMode: ExclusionMode.Ignore
    color: "#e6070911"
    OrbitalLauncher { anchors.fill: parent }
}
