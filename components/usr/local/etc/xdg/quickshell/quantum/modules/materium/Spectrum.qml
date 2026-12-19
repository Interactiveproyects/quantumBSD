import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Item {
    id: root
    property bool active: false
    property var bands: []
    visible: active && bands.length > 0
    Process {
        running: root.active
        command: ["/usr/local/bin/python3.12", Quickshell.shellDir + "/modules/materium/spectrum.py"]
        stdout: SplitParser {
            onRead: data => {
                try {
                    const values = JSON.parse(data);
                    if (values.length === 32) root.bands = values;
                } catch (_) {}
            }
        }
        onExited: root.bands = []
    }
    Repeater {
        model: root.bands.length
        Rectangle {
            required property int index
            width: (root.width - 31 * 3) / 32
            x: index * (width + 3)
            height: Math.max(1, root.bands[index] * root.height)
            anchors.bottom: root.bottom
            radius: Math.min(3, width / 2)
            color: Theme.alpha(Theme.materiumInk, .66)
            Behavior on height { NumberAnimation { duration: 58 } }
        }
    }
}
