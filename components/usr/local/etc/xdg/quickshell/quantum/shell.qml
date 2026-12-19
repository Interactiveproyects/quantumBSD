//@ pragma UseQApplication
//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "modules"

ShellRoot {
    id: root
    property bool introChecked: false
    property bool introPending: false
    property bool introRevealed: false
    property bool sessionAnnounced: false

    function sessionApps(): void {
        if (sessionAnnounced || startupSplash.sessionAlreadyStarted) return;
        sessionAnnounced = true;
        Quickshell.execDetached(["quantum-center", "--autostart"]);
        if (Settings.ui.welcomed) Quickshell.execDetached(["sh", "-c", "sleep 20; exec quantum-drivers --check"]);
    }
    function beginIntro(): void {
        if (introPending && !introRevealed && !intro.running) intro.running = true;
        else if (introChecked && !introPending) sessionApps();
    }
    Process {
        running: true
        command: ["sh", "-c", '[ ! -f /etc/quantumbsd-live ] && [ -f "$HOME/.config/quantum/first-start-video.pending" ]']
        onExited: code => {
            root.introPending = code === 0;
            root.introChecked = true;
            if (startupSplash.started && !startupSplash.needed) root.beginIntro();
        }
    }
    Process {
        id: intro
        command: ["/usr/local/libexec/quantum-bsd/first-boot-intro"]
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() === "revealed") {
                    root.introRevealed = true;
                    root.sessionApps();
                }
            }
        }
        onExited: {
            root.introRevealed = true;
            root.sessionApps();
        }
    }
    Connections {
        target: Wm
        function onWindowsChanged(): void {
            for (const window of Wm.windows) {
                if (["quantum-install-media", "quantum-welcome-media"].includes(window.appId))
                    window.activate();
            }
        }
    }
    Splash {
        id: startupSplash
        desktopReady: desktop.active
        onOverlayDismissed: {
            console.info("QuantumBSD desktop animation: overlay dismissed; playing quantumdesktop.mp3");
            Quickshell.execDetached(["/usr/local/libexec/quantum-bsd/animation-audio", "desktop-ready"]);
            if (root.introPending) welcomeDelay.start();
        }
        onSessionStarted: {
            if (root.introChecked && !root.introPending) root.sessionApps();
            else if (root.introChecked && !startupSplash.needed) root.beginIntro();
        }
    }

    Timer {
        id: welcomeDelay
        interval: 1400
        onTriggered: root.beginIntro()
    }

    LazyLoader {
        id: desktop
        activeAsync: startupSplash.desktopMayLoad
        source: "Desktop.qml"
    }
    Binding {
        target: desktop.active ? desktop.item : null
        property: "startupRevealed"
        value: startupSplash.started && root.introChecked && (!root.introPending || root.introRevealed)
        when: desktop.active
    }
}
