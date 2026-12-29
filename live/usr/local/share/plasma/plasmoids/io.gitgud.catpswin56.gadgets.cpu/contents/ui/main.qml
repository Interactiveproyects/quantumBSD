import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support

PlasmoidItem {
    id: root

    // BEGIN GADGET STUFF
    readonly property string plasmoidType: "Gadget"
    readonly property bool resizable: false
    signal requestSizeUpdate()
    // END GADGET STUFF

    Layout.minimumWidth: 130
    Layout.minimumHeight: 103
    Layout.maximumWidth: 130
    Layout.maximumHeight: 103

    Plasmoid.backgroundHints: "NoBackground"

    property int cpu_usage: 0
    property real memory_usage: 0.0
    property real max_memory: 0.0
    property var lastCpu: []

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            var exitCode = data["exit code"]
            var exitStatus = data["exit status"]
            var stdout = data["stdout"]
            var stderr = data["stderr"]
            exited(sourceName, exitCode, exitStatus, stdout, stderr)
            disconnectSource(sourceName)
        }
        function exec(cmd) {
            if (cmd) {
                connectSource(cmd)
            }
        }
        signal exited(string cmd, int exitCode, int exitStatus, string stdout, string stderr)
    }

    Connections {
        target: executable

        function onExited(cmd: string, exitCode: int, exitStatus: int, stdout: string, stderr: string) {
            if (exitCode !== 0) return;
            const lines = stdout.trim().split(/\n/);
            if (lines.length !== 5) return;
            const current = lines[0].trim().split(/\s+/).map(Number);
            if (current.length !== 5 || current.some(value => !Number.isFinite(value))) return;
            if (root.lastCpu.length === 5) {
                const delta = current.map((value, index) => Math.max(0, value - root.lastCpu[index]));
                const total = delta.reduce((sum, value) => sum + value, 0);
                if (total > 0) root.cpu_usage = Math.round(100 * (total - delta[4]) / total);
            }
            root.lastCpu = current;
            const memory = lines.slice(1).map(Number);
            if (memory.some(value => !Number.isFinite(value)) || memory[0] <= 0) return;
            root.max_memory = memory[0] / 1073741824;
            root.memory_usage = Math.min(root.max_memory, memory[1] * (memory[2] + memory[3]) / 1073741824);
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            executable.exec("/sbin/sysctl -n kern.cp_time hw.physmem hw.pagesize vm.stats.vm.v_active_count vm.stats.vm.v_wire_count");
        }
    }

    Image {
        id: bg

        anchors.centerIn: parent

        source: "resources/background.png"
    }

    Image {
        id: cpu_dial

        anchors.centerIn: bg
        anchors.horizontalCenterOffset: -23
        anchors.verticalCenterOffset: 6

        source: "resources/dials/cpu.png"

        // -127 = 0%
        // 120 = 100%
        rotation: Math.floor(((root.cpu_usage / 100) * 247) - 127)
        Behavior on rotation {
            NumberAnimation { duration: 1000 }
        }
    }

    Image {
        id: memory_dial

        anchors.centerIn: bg
        anchors.horizontalCenterOffset: 30
        anchors.verticalCenterOffset: -15

        source: "resources/dials/memory.png"

        // -114 = 0%
        // 114 = 100%
        rotation: Math.floor((((root.memory_usage - 0) / (root.max_memory - 0)) * 228) - 114)
        Behavior on rotation {
            NumberAnimation { duration: 1000 }
        }
    }

    Image {
        id: dots

        anchors.centerIn: bg

        source: "resources/dials/dots.png"
    }

    Text {
        anchors.top: cpu_dial.bottom
        anchors.topMargin: -16
        anchors.horizontalCenter: cpu_dial.horizontalCenter

        text: root.cpu_usage + "%"
        font.pointSize: 7
        font.bold: true
        color: "white"
    }

    Text {
        anchors.top: memory_dial.bottom
        anchors.topMargin: -18
        anchors.horizontalCenter: memory_dial.horizontalCenter

        text: Math.round(((root.memory_usage - 0) / (root.max_memory - 0)) * 100) + "%"
        font.pointSize: 7
        font.bold: true
        color: "white"
    }

    Image {
        id: reflection

        anchors.centerIn: bg

        source: "resources/reflection.png"
    }
}
