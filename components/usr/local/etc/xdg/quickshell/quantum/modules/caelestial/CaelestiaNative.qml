import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Item {
    id: root
    readonly property bool requested: Shell.nativeSessionReady && Parts.shell === "caelestial" && !Parts.metro && !Parts.mixed
    property bool failed: false
    onFailedChanged: Shell.caelestiaNativeFailed = failed
    onRequestedChanged: if (!requested) failed = false
    Component.onDestruction: Shell.caelestiaNativeReady = false

    function receive(line: string): void {
        if (line.includes("QBSD_CAELESTIA_ORIGINAL_READY")) {
            Shell.caelestiaNativeReady = true;
            startupTimeout.stop();
        } else if (line.includes("ERROR")) {
            console.warn("Caelestial: " + line);
        }
    }
    Process {
        id: backend
        running: root.requested && !root.failed
        command: ["/usr/local/bin/python3.12", Quickshell.shellDir + "/modules/caelestial/launch-native.py"]
        stdout: SplitParser { onRead: line => root.receive(line) }
        stderr: SplitParser { onRead: line => root.receive(line) }
        onStarted: startupTimeout.restart()
        onExited: {
            startupTimeout.stop();
            Shell.caelestiaNativeReady = false;
            if (root.requested) root.failed = true;
        }
    }
    Timer {
        id: startupTimeout
        interval: 25000
        onTriggered: if (!Shell.caelestiaNativeReady) root.failed = true
    }
}
