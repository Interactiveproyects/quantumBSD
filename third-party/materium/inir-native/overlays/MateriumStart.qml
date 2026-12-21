pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.modules.common

Singleton {
    id: root

    property string mode: "overview"
    property real glassStrength: 0
    property string islandOutput: ""
    property var pillHost: null

    readonly property var quantumWidgetEntries: [
        {key: "quantum.clock", glyph: "schedule", name: "Reloj · Quantum", english: "Quantum clock", tint: "#b6a0ff", words: "reloj hora fecha", category: "today"},
        {key: "quantum.weather", glyph: "partly_cloudy_day", name: "Clima · Quantum", english: "Quantum weather", tint: "#79d7f0", words: "clima temperatura", category: "today"},
        {key: "quantum.notes", glyph: "sticky_note_2", name: "Notas · Quantum", english: "Quantum notes", tint: "#eed290", words: "notas texto", category: "notes"},
        {key: "quantum.sysmon", glyph: "monitoring", name: "Uso del PC · Quantum", english: "Quantum system monitor", tint: "#8de0bc", words: "cpu memoria disco sistema", category: "system"}
    ]
    property var quantumWidgets: []
    FileView {
        id: quantumSettings
        path: Quickshell.env("MATERIUM_QUANTUM_SETTINGS")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.quantumWidgets = JSON.parse(text()).appearance?.desktopWidgets ?? [];
            } catch (error) {}
        }
    }
    function isQuantumWidget(key: string): bool { return key.startsWith("quantum."); }
    function quantumWidgetEnabled(key: string): bool {
        return root.quantumWidgets.some(widget => widget.type === key.slice(8));
    }
    function addQuantumWidget(key: string, x: real, y: real): void {
        Quickshell.execDetached(["qs", "-p", Quickshell.env("MATERIUM_QUANTUM_SHELL"),
            "ipc", "call", "shell", "placeQuantumWidget", key.slice(8), String(x), String(y)]);
    }
    function removeQuantumWidget(key: string): void {
        Quickshell.execDetached(["qs", "-p", Quickshell.env("MATERIUM_QUANTUM_SHELL"),
            "ipc", "call", "shell", "removeQuantumWidget", key.slice(8)]);
    }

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
