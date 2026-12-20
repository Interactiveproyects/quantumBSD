import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Item {
    id: root
    readonly property bool requested: Parts.shell === "materium" && Settings.materium.inirLayout && !Parts.mixed
    property bool failed: false
    readonly property string runtime: Quickshell.shellDir + "/modules/materium/inir-native/runtime/materium.qml"
    readonly property string appearanceOptions: JSON.stringify({
        barStyle: Settings.materium.inirBarStyle, dockStyle: Settings.materium.inirDockStyle,
        barHeight: Settings.materium.inirBarHeight, dockHeight: Settings.materium.inirDockHeight,
        menu: Settings.materium.inirStartMode, allApps: Settings.materium.inirAllApps,
        glass: Settings.appearance.blur ? Settings.materium.blur : 0
    })
    function syncAppearance(): void {
        if (Shell.materiumNativeReady)
            appearanceSync.restart();
    }
    onAppearanceOptionsChanged: syncAppearance()
    Timer {
        id: appearanceSync
        interval: 180
        onTriggered: if (Shell.materiumNativeReady)
            Quickshell.execDetached(["qs", "-p", root.runtime, "ipc", "call", "quantumMaterium", "configureAppearance", root.appearanceOptions])
    }
    onRequestedChanged: if (!requested) failed = false
    Component.onDestruction: Shell.materiumNativeReady = false
    Process {
        id: backend
        running: root.requested && !root.failed
        command: ["/usr/local/bin/python3.12", Quickshell.shellDir + "/modules/materium/launch-inir.py", Settings.resolveWallpaper(Settings.appearance.wallpaper)]
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() === "MATERIUM_INIR_READY") {
                    Shell.materiumNativeReady = true;
                    startupTimeout.stop();
                    root.syncAppearance();
                } else if (line.includes("ERROR")) console.warn("Materium iNiR: " + line);
            }
        }
        onStarted: startupTimeout.restart()
        onExited: {
            startupTimeout.stop();
            Shell.materiumNativeReady = false;
            if (root.requested) {
                root.failed = true;
                console.warn("Materium: no se pudo iniciar iNiR; se conserva el escritorio Quantum");
            }
        }
    }
    Timer {
        id: startupTimeout
        interval: 25000
        onTriggered: {
            if (!Shell.materiumNativeReady) {
                root.failed = true;
                backend.running = false;
            }
        }
    }
    Connections {
        target: Settings.appearance
        function onWallpaperChanged(): void {
            if (Shell.materiumNativeReady)
                Quickshell.execDetached(["qs","-p",root.runtime,"ipc","call","quantumMaterium","wallpaper",Settings.resolveWallpaper(Settings.appearance.wallpaper)]);
        }
    }
}
