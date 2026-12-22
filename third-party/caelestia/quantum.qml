//@ pragma ShellId caelestia-quantumbsd
//@ pragma DefaultEnv QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.services
import qs.modules.background
import qs.modules.drawers

ShellRoot {
    id: root
    settings.watchFiles: false
    FontLoader {
        source: Quickshell.shellPath("assets/google-sans-flex/GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf")
    }
    Binding { target: ShellState; property: "shellRoot"; value: root }
    Background {}
    Drawers {}
    IpcHandler {
        target: "quantumCaelestia"
        function toggle(drawer: string): void {
            const state = ShellState.forActive();
            if (state && ["launcher", "dashboard", "sidebar", "session", "utilities"].includes(drawer))
                state[drawer] = !state[drawer];
        }
        function close(): void {
            const state = ShellState.forActive();
            if (state)
                for (const key of ["launcher", "dashboard", "sidebar", "session", "utilities"])
                    state[key] = false;
        }
    }
    Component.onCompleted: console.info("QBSD_CAELESTIA_ORIGINAL_READY")
}
