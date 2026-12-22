//@ pragma ShellId serpantinum-quantum
//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io
import "widgets"
import "."
ShellRoot {
    settings.watchFiles: false
    Main {}
    Bar {}
    LazyLoader { active: LauncherController.isVisible; Launcher {} }
    LazyLoader { active: ClipboardController.isVisible; Clipboard {} }
    LazyLoader { active: DashboardController.isVisible; Dashboard {} }
    Loader { active: Config.getSetting("dock.enabled", true) !== false; sourceComponent: Dock {} }
    PopoutManager {}
    WidgetRedactor {}
    Variants {
        model: Config.getSetting("general.performance", false) ? [] : Quickshell.screens
        delegate: WidgetLoader {
            required property var modelData
            screen: modelData
            monitorName: modelData.name
        }
    }
    IpcHandler {
        target: "quantumSerp"
        function launcher(): void { ShellRouter.toggle("launcher"); }
        function clipboard(): void { ShellRouter.toggle("clipboard"); }
        function control(): void { ShellRouter.toggle("system"); }
        function dashboard(): void { ShellRouter.toggle("calendar"); }
        function wallpaper(): void { ShellRouter.toggle("wallpaper"); }
        function close(): void { ShellRouter.closeAll(); }
    }
    Component.onCompleted: console.info("QBSD_SERPANTINUM_ORIGINAL_READY")
}
