import QtQuick
import Quickshell.Io
import qs.components
import qs.services

Item {
    id: root
    property var player: null
    property color ink: Theme.materiumInk
    readonly property string trackUrl: player?.metadata?.["xesam:url"] ?? ""
    readonly property string embedded: player?.metadata?.["xesam:asText"] ?? ""
    readonly property string localPath: trackUrl.startsWith("file://") ? decodeURIComponent(trackUrl.slice(7)).replace(/\.[^/.]+$/, ".lrc") : ""
    readonly property string sourceText: (localPath ? lyrics.text() : "") || embedded
    readonly property var timed: {
        const result = [];
        for (const line of sourceText.split("\n")) {
            const match = line.match(/^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$/);
            if (match) result.push({ at: Number(match[1]) * 60 + Number(match[2]), text: match[3] });
        }
        return result.sort((a, b) => a.at - b.at);
    }
    readonly property int current: {
        const pos = player?.position ?? 0;
        let index = -1;
        for (let n = 0; n < timed.length && timed[n].at <= pos; n++) index = n;
        return index;
    }
    readonly property string line: timed.length ? (timed[current]?.text ?? "") : sourceText.trim().split("\n").slice(0, 3).join("\n")
    implicitHeight: label.implicitHeight + 12
    visible: line.length > 0
    FileView {
        id: lyrics
        path: root.localPath
        preload: true
        printErrors: false
        watchChanges: false
    }
    Timer {
        interval: 500
        running: root.visible && root.timed.length > 0 && !!root.player && root.player.isPlaying
        repeat: true
        onTriggered: root.player.positionChanged()
    }
    Txt {
        id: label
        anchors.fill: parent
        text: root.line
        color: root.ink
        font.pixelSize: Math.max(18, Math.min(32, root.width / 24))
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
        maximumLineCount: 3
        elide: Text.ElideRight
        style: Text.Outline
        styleColor: "#201331"
    }
}
