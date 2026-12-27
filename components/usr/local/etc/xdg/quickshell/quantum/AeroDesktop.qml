import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "modules/assistant"
import "modules/controlcenter"
import "modules/gamemode"
import "modules/personalize"
import "modules/session"
import "modules/updates"

// Plasmashell owns all desktop surfaces, the taskbar, start menu, KDE tray
// and the original Plasma gadgets. Keep only Quantum's optional utilities.
Scope {
    id: root
    property bool startupRevealed: false
    onStartupRevealedChanged: {
        Shell.nativeSessionReady = startupRevealed;
        if (startupRevealed && nativeShell.running)
            Quickshell.execDetached(["/usr/bin/touch", Quickshell.env("XDG_RUNTIME_DIR") + "/quantum-session-ready"]);
    }
    Process {
        id: nativeShell
        running: true
        command: ["/usr/local/libexec/quantum-bsd/aeroshell-desktop"]
        onExited: code => console.error("Native AeroShell exited: " + code)
    }
    Assistant {}
    Personalize {}
    LazyLoader { active: Shell.controlCenterOpen; ControlCenter {} }
    LazyLoader { active: Shell.gameBarOpen; GameBar {} }
    LazyLoader { active: Shell.sessionOpen; SessionMenu {} }
    LazyLoader { active: Updates.rebootNeeded; RebootPrompt {} }
}
