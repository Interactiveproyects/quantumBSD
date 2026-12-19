import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import qs.components
import qs.services

PanelWindow {
    id: win
    screen: Wm.screen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Normal
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quantum-panel"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    property var selected: null
    readonly property var player: Mpris.players.values.includes(selected) ? selected : Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    Timer {
        interval: 1000
        repeat: true
        running: !!win.player && win.player.isPlaying && win.player.positionSupported
        onTriggered: win.player.positionChanged()
    }
    MouseArea { anchors.fill: parent; onClicked: Shell.materiumMusicOpen = false }
    Rectangle {
        id: card
        x: 10; y: 8
        width: Math.min(340, parent.width - 20)
        height: Math.min(610, parent.height - 18)
        radius: 17
        color: "transparent"
        focus: true
        Keys.onEscapePressed: Shell.materiumMusicOpen = false
        PanelGlass { anchors.fill: parent; radius: card.radius; position: Qt.point(card.x, card.y); screenSize: Qt.size(win.width, win.height) }
        MouseArea { anchors.fill: parent }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                Icon { text: "music_note"; size: 23; color: Theme.materiumInk }
                Txt { Layout.fillWidth: true; text: I18n.t("Música"); font.pixelSize: 20; font.weight: Font.DemiBold }
                IconButton { icon: "close"; onClicked: Shell.materiumMusicOpen = false }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(width, Math.max(80, card.height * .40))
                radius: 13; clip: true
                color: Theme.alpha(Theme.materiumInk, .12)
                Image { anchors.fill: parent; source: win.player?.trackArtUrl ?? ""; asynchronous: true; fillMode: Image.PreserveAspectCrop }
                Icon { anchors.centerIn: parent; visible: !win.player?.trackArtUrl; text: "album"; size: 64; color: Theme.materiumInk }
            }
            Txt { Layout.fillWidth: true; text: win.player?.trackTitle || I18n.t("Sin reproducción"); font.pixelSize: 19; font.weight: Font.DemiBold; elide: Text.ElideRight }
            Txt { Layout.fillWidth: true; text: win.player?.trackArtist || win.player?.identity || I18n.t("Abrí una aplicación de música"); color: Theme.fgMuted; elide: Text.ElideRight }
            Controls.Slider {
                Layout.fillWidth: true
                visible: !!win.player && win.player.positionSupported && win.player.lengthSupported
                enabled: !!win.player && win.player.canSeek
                from: 0
                to: Math.max(1, win.player?.length ?? 1)
                value: win.player?.position ?? 0
                onMoved: if (win.player && win.player.canSeek) win.player.position = value
            }
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 18
                IconButton { icon: "skip_previous"; enabled: !!win.player; onClicked: win.player.previous() }
                IconButton { icon: win.player?.isPlaying ? "pause" : "play_arrow"; enabled: !!win.player; onClicked: win.player.togglePlaying() }
                IconButton { icon: "skip_next"; enabled: !!win.player; onClicked: win.player.next() }
            }
            Txt { text: I18n.t("Reproductores activos"); color: Theme.materiumInk; font.weight: Font.DemiBold }
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: Mpris.players.values
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; height: 42; radius: 8
                    color: Theme.alpha(Theme.materiumInk, win.player === modelData ? .24 : .08)
                    RowLayout {
                        anchors.fill: parent; anchors.margins: 8
                        Icon { text: modelData.isPlaying ? "equalizer" : "music_note"; size: 20; color: Theme.materiumInk }
                        Txt { Layout.fillWidth: true; text: modelData.identity || modelData.trackTitle || ""; elide: Text.ElideRight }
                    }
                    MouseArea { anchors.fill: parent; onClicked: win.selected = parent.modelData; cursorShape: Qt.PointingHandCursor }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                IconButton { icon: "apps"; onClicked: Shell.toggleLauncher(false) }
                Txt { Layout.fillWidth: true; text: I18n.t("Abrir reproductor"); wrapMode: Text.WordWrap }
                IconButton { icon: "calendar_month"; onClicked: Shell.toggleDashboard() }
            }
        }
    }
}
