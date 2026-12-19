import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services
import "../bar" as Bar

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property ShellScreen modelData
        readonly property bool hasOutput: Quickshell.screens.includes(modelData)
        readonly property bool floating: Settings.layout.topBar.floating
        readonly property bool hiddenByFullscreen: !!Wm.active && !!Wm.active.fullscreen && (Wm.active.screens ?? []).includes(modelData)
        readonly property bool autoHide: Settings.layout.topBar.autohide
        readonly property real glass: Settings.layout.topBar.opacity >= 0
            ? Settings.layout.topBar.opacity : Theme.glassOpacity("bar")
        readonly property bool revealed: !hiddenByFullscreen && (!autoHide || resting
            || Shell.controlCenterOpen || Shell.launcherOpen || Shell.dashboardOpen)
        property bool resting: false

        screen: hasOutput ? modelData : null
        visible: hasOutput && Settings.layout.style !== "single" && Settings.dock.position !== "top"
        implicitHeight: floating ? 61 : 46
        color: "transparent"
        anchors { left: true; right: true; top: true }
        exclusionMode: ExclusionMode.Auto
        exclusiveZone: hiddenByFullscreen || autoHide ? 0 : implicitHeight
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quantum-bar"

        mask: Region { item: win.hiddenByFullscreen ? null : win.revealed ? surface : trigger }

        Item {
            id: trigger
            width: parent.width
            height: 3
            HoverHandler {
                enabled: !win.hiddenByFullscreen && win.autoHide
                onHoveredChanged: {
                    if (hovered) {
                        win.resting = true;
                        linger.restart();
                    }
                }
            }
        }
        Timer { id: linger; interval: 650; onTriggered: win.resting = hover.hovered }

        Rectangle {
            id: surface
            x: win.floating ? 12 : 0
            y: win.floating ? 7 : 0
            width: parent.width - 2 * x
            height: win.floating ? 46 : win.implicitHeight
            radius: win.floating ? 13 : 0
            opacity: win.revealed ? 1 : 0
            color: Theme.alpha(Theme.materiumChrome, win.glass)
            border.width: win.glass > 0.05 ? 1 : 0
            border.color: Theme.alpha(Theme.materiumInk, 0.31)
            Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
            HoverHandler {
                id: hover
                enabled: win.autoHide && !win.hiddenByFullscreen
                onHoveredChanged: {
                    if (hovered)
                        win.resting = true;
                    else
                        linger.restart();
                }
            }

            component RailButton: Rectangle {
                id: key
                required property string icon
                required property string label
                property string value: ""
                property bool emphasized: false
                signal triggered

                implicitWidth: keyRow.implicitWidth + 18
                implicitHeight: 32
                radius: 8
                color: hit.containsMouse ? Theme.alpha(Theme.materiumInk, 0.22)
                    : emphasized ? Theme.alpha(Theme.materiumInk, 0.12) : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: label
                Accessible.onPressAction: key.triggered()
                activeFocusOnTab: true
                border.width: activeFocus ? 1 : 0
                border.color: Theme.materiumInk
                Keys.onReturnPressed: key.triggered()
                Keys.onSpacePressed: key.triggered()

                RowLayout {
                    id: keyRow
                    anchors.centerIn: parent
                    spacing: 7
                    Image { visible: key.icon === "quantum-logo"; source: Quickshell.shellDir + "/assets/quantum-mark.svg"; Layout.preferredWidth: 22; Layout.preferredHeight: 22; sourceSize: Qt.size(44,44) }
                    Icon { visible: key.icon !== "quantum-logo"; text: key.icon; color: Theme.materiumInk; size: 19 }
                    Txt { text: key.value; visible: text !== ""; font.weight: Font.DemiBold; color: Theme.fg }
                }
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: key.triggered()
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 8
                spacing: 6

                RailButton {
                    icon: "quantum-logo"
                    label: I18n.t("Abrir el menú Inicio")
                    value: win.width >= 950 ? I18n.t("Aplicaciones") : ""
                    emphasized: true
                    onTriggered: Shell.toggleLauncher(false)
                }

                RailButton {
                    visible: win.width >= 625
                    icon: "dashboard_customize"
                    label: I18n.t("Personalizar")
                    onTriggered: Shell.personalizePage("styles")
                }

                Rectangle {
                    visible: Settings.layout.topBar.showApp && win.width >= 830
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 21
                    color: Theme.alpha(Theme.materiumInk, 0.32)
                }

                Txt {
                    visible: Settings.layout.topBar.showApp && win.width >= 830
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    leftPadding: 5
                    text: Wm.active && !Wm.active.minimized ? Wm.nameFor(Wm.active.appId) : I18n.t("Escritorio")
                    elide: Text.ElideRight
                    color: Theme.fgMuted
                }
                Item { visible: !Settings.layout.topBar.showApp || win.width < 830; Layout.fillWidth: true }

                RailButton {
                    visible: Settings.materium.weather
                    icon: Weather.ready ? Weather.icon : "partly_cloudy_day"
                    label: I18n.t("Abrir Clima")
                    value: win.width < 740 ? "" : (Weather.ready ? Math.round(Weather.temp) + "°" : I18n.t("Clima"))
                    onTriggered: Weather.openApp()
                    Component.onCompleted: Weather.refresh()
                    Timer { interval: 1800000; repeat: true; running: win.visible; onTriggered: Weather.refresh() }
                }

                Bar.SystemArea { window: win; compact: win.width < 1120 }
            }
        }
    }
}
