pragma Singleton

import QtQuick
import Quickshell
import qs
import qs.modules.common

Singleton {
    id: root

    property string mode: "overview"
    property real glassStrength: 0
    property string islandOutput: ""
    property var pillHost: null

    function passiveWidget(name: string): bool {
        return name === "visualizer" || name.startsWith("custom.music-bars")
            || ["custom.feather-live", "custom.rain-live", "custom.sakura-live", "custom.snow-live"].includes(name);
    }

    function toggle(output: string): void {
        if (mode !== "island") {
            islandOutput = "";
            GlobalStates.toggleOverview(output);
            return;
        }

        GlobalStates.closeOverview();
        if (pillHost) {
            if (pillHost.openSurface === "launcher")
                pillHost.close();
            else
                pillHost.openSurfaceByName("launcher");
            return;
        }

        const target = GlobalStates.resolveOutputName(output, []);
        islandOutput = target === islandOutput ? "" : target;
    }

    function close(): void {
        islandOutput = "";
        if (GlobalStates.overviewOpen)
            GlobalStates.closeOverview();
        if (pillHost?.openSurface === "launcher")
            pillHost.close();
    }

    function configure(menuMode: string, allApps: bool): void {
        if (mode !== menuMode)
            close();
        mode = menuMode;
        const enabled = allApps && mode === "overview";
        Config.setNestedValues({
            "overview.allAppsGrid": enabled,
            "overview.dashboard.enable": !enabled
        });
    }

    function openSettings(key: string): void {
        const pages = {
            niri: "windows", compositor: "windows", keybinds: "windows", binds: "windows",
            shortcuts: "windows", "workspace-strip": "bar", input: "input",
            cursor: "cursors", display: "display", bar: "bar", dock: "bar",
            wallpaper: "colors", appearance: "colors", launcher: "launcher", widgets: "desktop",
            desktop: "desktop", system: "profile"
        };
        close();
        GlobalStates.sidebarLeftOpen = false;
        GlobalStates.sidebarRightOpen = false;
        pillHost?.close();
        Quickshell.execDetached(["qs", "-p", Quickshell.env("MATERIUM_QUANTUM_SHELL"),
            "ipc", "call", "shell", "personalizePage", pages[key] ?? "styles"]);
    }

    function openWallpaperPicker(): void {
        close();
        Quickshell.execDetached(["qs", "-p", Quickshell.env("MATERIUM_QUANTUM_SHELL"),
            "ipc", "call", "shell", "wallpapers"]);
    }

    function wallpaper(path: string): void {
        Config.setNestedValue("background.wallpaperPath", path);
    }
}
