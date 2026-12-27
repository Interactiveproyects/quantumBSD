import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    property var state: ({devices: [], networks: []})
    readonly property string statusCommand: "/usr/local/libexec/quantum-bsd/network status"
    readonly property string controlCommand: "/usr/local/bin/quantum-aero-network"
    readonly property bool wireless: !!state.interface
    readonly property string networkIcon: state.wifi?.connected ? "network-wireless-connected"
        : state.defaultRoute ? "network-wired" : "network-disconnect"
    toolTipMainText: i18n("Networks")
    toolTipSubText: state.wifi?.name ?? (state.defaultRoute ? i18n("Connected") : i18n("Disconnected"))
    compactRepresentation: MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        Kirigami.Icon { anchors.fill: parent; source: root.networkIcon }
        onClicked: root.expanded = !root.expanded
    }
    fullRepresentation: ColumnLayout {
        Layout.minimumWidth: 290
        Layout.minimumHeight: 156
        PC.Label { text: root.toolTipSubText; font.bold: true; Layout.fillWidth: true }
        PC.Label {
            text: root.wireless ? (root.state.wifiEnabled ? i18n("Wi-Fi enabled") : i18n("Wi-Fi disabled")) : i18n("Wired connection / no Wi-Fi device")
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        PC.Button { text: i18n("Manage network connections"); Layout.fillWidth: true; onClicked: { executable.connectSource(root.controlCommand); root.expanded = false } }
    }
    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        onNewData: (source, data) => {
            if (source === root.statusCommand && data["exit code"] === 0) {
                try { root.state = JSON.parse(data.stdout) } catch (error) { console.warn(error) }
            }
            disconnectSource(source)
        }
    }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: executable.connectSource(root.statusCommand) }
}
