import QtQuick

Item {
    id: dust
    property bool running: false
    property real phase: 0
    visible: running
    clip: true

    NumberAnimation on phase {
        from: 0
        to: 1
        duration: 10000
        loops: Animation.Infinite
        running: dust.running
    }

    Repeater {
        model: 13
        Rectangle {
            required property int index
            readonly property real offset: (index * 0.213 + dust.phase) % 1
            x: ((index * 0.382) % 1) * dust.width
            y: (1 - offset) * dust.height
            width: 1 + (index % 3) * 0.7
            height: width
            radius: width / 2
            color: "#c1b5ff"
            opacity: 0.45 * Math.sin(offset * Math.PI)
        }
    }
}
