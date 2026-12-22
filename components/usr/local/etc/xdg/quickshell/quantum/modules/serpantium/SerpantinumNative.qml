import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Item {
    id: root
    readonly property bool requested: Shell.nativeSessionReady && Parts.shell === "serpantium" && !Parts.metro && !Parts.mixed
    property bool failed: false
    onFailedChanged: Shell.serpNativeFailed = failed
    onRequestedChanged: if (!requested) failed = false
    Component.onDestruction: Shell.serpNativeReady = false

    Process {
        id: backend
        running: root.requested && !root.failed
        command: ["/usr/local/bin/python3.12", Quickshell.shellDir + "/modules/serpantium/launch-native.py"]
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("QBSD_SERPANTINUM_ORIGINAL_READY")) {
                    Shell.serpNativeReady = true;
                    startupTimeout.stop();
                }
            }
        }
        stderr: SplitParser {
            onRead: line => {
                if (line.includes("QBSD_SERPANTINUM_ORIGINAL_READY")) {
                    Shell.serpNativeReady = true;
                    startupTimeout.stop();
                } else if (line.includes("ERROR")) console.warn("Serpantium: " + line);
            }
        }
        onStarted: startupTimeout.restart()
        onExited: {
            startupTimeout.stop();
            Shell.serpNativeReady = false;
            if (root.requested) root.failed = true;
        }
    }
    Timer {
        id: startupTimeout
        interval: 25000
        onTriggered: {
            if (!Shell.serpNativeReady) root.failed = true;
        }
    }
}
