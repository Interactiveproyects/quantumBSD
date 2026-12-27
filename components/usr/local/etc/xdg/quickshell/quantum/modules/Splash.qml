import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services

// Keep the session-ready handshake without displaying the desktop-loading clip.
Scope {
    id: root
    required property bool desktopReady
    signal sessionStarted
    signal overlayDismissed
    readonly property string marker: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/quantum-session-ready"
    property bool needed: false
    property bool checked: false
    property bool leaving: false
    property bool gone: false
    property bool started: false
    property bool sessionAlreadyStarted: false
    property bool cycleDone: false
    property int frameIndex: 0
    property double playbackStart: 0
    property bool desktopMayLoad: false
    readonly property int frameCount: 260
    readonly property int frameRate: 30
    readonly property real playbackDuration: frameCount * 1000 / frameRate
    function framePath(index: int): string {
        return "file:///usr/local/share/quantum/animations/frames/desktop-loading/frame-" + String(index).padStart(5, "0") + ".jpg";
    }
    function finishStartup(): void {
        if (started) return;
        started = true;
        leaving = true;
        mark.running = true;
        console.info("QuantumBSD desktop animation: session ready");
        if (!sessionAlreadyStarted) {
            root.sessionStarted();
            // Retain the desktop-ready sound and first-login notification.
            Qt.callLater(root.overlayDismissed);
        }
    }
    Process {
        running: true
        command: ["sh", "-c", "[ -e \"$1\" ]", "sh", root.marker]
        onExited: code => {
            root.sessionAlreadyStarted = code === 0;
            root.needed = false;
            root.checked = true;
            if (!root.needed) root.desktopMayLoad = true;
        }
    }
    Process { id: mark; command: ["sh", "-c", ": > \"$1\"", "sh", root.marker] }
    Process {
        id: clipAudio
        command: ["/usr/local/libexec/quantum-bsd/animation-audio", "desktop-loading"]
        onExited: code => console.info("QuantumBSD desktop clip audio exited: " + code)
    }
    Timer {
        running: root.checked && root.desktopReady && !root.started && (!root.needed || root.cycleDone)
        interval: 100
        onTriggered: root.finishStartup()
    }
    // Let the overlay paint first, with a short escape hatch for unusual monitors.
    Timer {
        running: root.checked && !root.desktopMayLoad
        interval: 450
        onTriggered: root.desktopMayLoad = true
    }
    // Independent of multimedia EOF: a broken decoder cannot leave the overlay up.
    Timer {
        running: root.needed && !root.cycleDone
        interval: 11000
        onTriggered: {
            console.warn("QuantumBSD desktop animation: playback deadline reached");
            root.cycleDone = true;
        }
    }
    LazyLoader {
        active: root.needed && !root.gone
        PanelWindow {
            id: win
            screen: Quickshell.screens[0]
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quantum-splash"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "#080710"
            property real fade: root.leaving ? 0 : 1
            Behavior on fade { NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }
            onFadeChanged: if (fade === 0 && !root.gone) {
                root.gone = true;
                if (clipAudio.running) clipAudio.running = false;
                Qt.callLater(root.overlayDismissed);
            }
            Item {
                width: win.width
                height: win.height
                opacity: win.fade
                Image {
                    id: frame
                    anchors.fill: parent
                    source: root.framePath(root.frameIndex)
                    sourceSize: Qt.size(Math.min(1920, Math.max(1, win.width)),
                                        Math.min(1080, Math.max(1, win.height)))
                    fillMode: Image.PreserveAspectFit
                    cache: false
                    asynchronous: true
                    retainWhileLoading: true
                    smooth: true
                    onStatusChanged: {
                        if (status === Image.Error) {
                            console.warn("QuantumBSD desktop animation: unreadable frame " + root.frameIndex);
                            root.cycleDone = true;
                        }
                    }
                }
                Timer {
                    interval: 16
                    running: frame.status === Image.Ready && root.playbackStart === 0 && win.width === win.screen.width && win.height === win.screen.height && win.width > 100 && win.height > 100
                    onTriggered: {
                        root.playbackStart = Date.now();
                        clipAudio.running = true;
                        root.desktopMayLoad = true;
                        console.info("QuantumBSD desktop animation: cargando escritorio playing; viewport=" + win.width + "x" + win.height);
                    }
                }
                Timer {
                    interval: Math.floor(1000 / root.frameRate)
                    repeat: true
                    running: root.playbackStart > 0 && !root.cycleDone
                    onTriggered: {
                        const elapsed = Date.now() - root.playbackStart;
                        if (elapsed >= root.playbackDuration) {
                            root.frameIndex = root.frameCount - 1;
                            root.cycleDone = true;
                            console.info("QuantumBSD desktop animation: cargando escritorio completed");
                        } else root.frameIndex = Math.floor(elapsed * root.frameRate / 1000);
                    }
                }
                Image {
                    anchors.centerIn: parent
                    width: Math.min(win.width * 0.55, win.height * 0.7)
                    height: width
                    fillMode: Image.PreserveAspectFit
                    source: "file:///usr/local/share/quantum/animations/logo.png"
                    visible: frame.status === Image.Error
                }
            }
        }
    }
}
