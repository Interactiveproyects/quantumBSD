//@ pragma UseQApplication
//@ pragma ShellId materium-inir
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.ii
import qs.modules.ii.critical
import qs.modules.shared.background as IiDesktop
import qs.modules.ii.bar as IiBar
import qs.modules.ii.dock as IiDock
import qs.modules.ii.pill as IiPill

ShellRoot {
    id: shell
    settings.watchFiles: false
    readonly property bool showBar: Quickshell.env("MATERIUM_INIR_SHOW_BAR") === "1"
    readonly property bool showDock: Quickshell.env("MATERIUM_INIR_SHOW_DOCK") === "1"
    readonly property bool showWidgets: Quickshell.env("MATERIUM_INIR_SHOW_WIDGETS") === "1"
    readonly property bool pillBar: Config.options?.material?.bar?.appearanceStyle === "pill"
    property bool reportedReady: false
    property bool layoutReady: false

    Component.onCompleted: {
        GlobalStates.shellEntryReady = true;
        GlobalStates.deferredPanelsReady = true;
    }

    LazyLoader { active: Config.ready && shell.layoutReady && shell.showBar && !shell.pillBar; IiBar.Bar {} }
    LazyLoader { id: nativeIsland; active: Config.ready && shell.layoutReady && shell.showBar && shell.pillBar; IiPill.PillBar {} }
    LazyLoader { active: Config.ready && shell.layoutReady && shell.showDock; IiDock.Dock {} }
    Loader {
        active: Config.ready && shell.layoutReady && shell.showWidgets
        sourceComponent: IiDesktop.Background { family: "ii" }
    }
    MaterialVerbs {}
    LazyLoader { active: Config.ready && shell.layoutReady; ShellIiPanelsImpl {} }
    LazyLoader { active: Config.ready && MateriumStart.islandOutput !== ""; InicioIsla {} }

    Binding { target: MateriumStart; property: "pillHost"; value: nativeIsland.item ?? null }

    Connections {
        target: GlobalStates
        function onSettingsOverlayOpenChanged(): void {
            if (!GlobalStates.settingsOverlayOpen) return;
            const requested = GlobalStates.settingsOverlayRequestedKey;
            GlobalStates.settingsOverlayOpen = false;
            GlobalStates.settingsOverlayRequestedKey = "";
            MateriumStart.openSettings(requested);
        }
        function onWallpaperSelectorOpenChanged(): void {
            if (!GlobalStates.wallpaperSelectorOpen) return;
            GlobalStates.wallpaperSelectorOpen = false;
            MateriumStart.openWallpaperPicker();
        }
        function onWallpaperLauncherOpenChanged(): void {
            if (!GlobalStates.wallpaperLauncherOpen) return;
            GlobalStates.wallpaperLauncherOpen = false;
            MateriumStart.openWallpaperPicker();
        }
    }

    IpcHandler {
        target: "materiumStart"
        function toggleConfigured(mode: string, allApps: bool, output: string): void {
            MateriumStart.configure(mode, allApps);
            MateriumStart.toggle(output);
        }
        function close(): void { MateriumStart.close(); }
        function settings(page: string): void { MateriumStart.openSettings(page); }
        function configure(mode: string, allApps: bool): void { MateriumStart.configure(mode, allApps); }
        function widgets(): void {
            MateriumStart.close();
            GlobalStates.setWidgetEditMode(true);
            GlobalStates.widgetSearchOpen = true;
        }
        function wallpaper(path: string): void { MateriumStart.wallpaper(path); }
        function configureGlass(strength: real): void { MateriumStart.glassStrength = strength; }
        function spotify(): string { return MateriumSpotify.showPanel(); }
        function youtube(): string { return MateriumSpotify.showYoutubePanel(); }
        function status(): string {
            if (GlobalStates.overviewOpen) return "overview";
            if (MateriumStart.islandOutput !== "" || MateriumStart.pillHost?.openSurface === "launcher") return "island";
            return "closed";
        }
        function background(): string { return Config.options?.background?.wallpaperPath ?? ""; }
    }

    function mapOutputs(): void {
        const records = DesktopWidgetLayout.records;
        if (records.length === 0) { layoutReady = true; return; }
        const next = JSON.parse(JSON.stringify(records));
        let changed = false;
        for (const output of Quickshell.screens) {
            if (next.some(record => record.output === output.name)) continue;
            const record = JSON.parse(JSON.stringify(records[0]));
            const sx = output.width / Math.max(1, record.width || 1920);
            const sy = output.height / Math.max(1, record.height || 1080);
            const scale = Math.min(1, sx, sy);
            for (const widget of Object.values(record.widgets ?? {})) {
                if (typeof widget.x === "number") widget.x = Math.round(widget.x * sx);
                if (typeof widget.y === "number") widget.y = Math.round(widget.y * sy);
                if (widget.freeWidth > 0) widget.freeWidth = Math.round(widget.freeWidth * scale);
                if (widget.freeHeight > 0) widget.freeHeight = Math.round(widget.freeHeight * scale);
                if (widget.widgetScale > 0) widget.widgetScale = Math.max(40, Math.round(widget.widgetScale * scale));
            }
            record.output = output.name;
            record.width = output.width;
            record.height = output.height;
            record.arranged = true;
            next.push(record);
            changed = true;
        }
        if (changed) DesktopWidgetLayout.writeRecords(next);
        layoutReady = true;
    }

    Connections {
        target: Quickshell
        function onScreensChanged(): void { if (Config.ready) shell.mapOutputs(); }
    }
    Timer {
        interval: 350
        running: Config.ready && !shell.layoutReady && Quickshell.screens.length > 0
        onTriggered: shell.mapOutputs()
    }

    IpcHandler {
        target: "quantumMaterium"
        function configureAppearance(options: string): void {
            const v = JSON.parse(options);
            const values = {};
            if (["scenic", "islands", "pill"].includes(v.barStyle))
                values["material.bar.appearanceStyle"] = v.barStyle;
            if (["pill", "island", "m3"].includes(v.dockStyle))
                values["material.dock.style"] = v.dockStyle;
            if (v.barHeight >= 28 && v.barHeight <= 56)
                values["material.bar.height"] = v.barHeight;
            if (v.dockHeight >= 32 && v.dockHeight <= 64)
                values["material.dock.height"] = v.dockHeight;
            Config.setNestedValues(values);
            MateriumStart.configure(v.menu === "island" ? "island" : "overview", v.allApps === true);
            MateriumStart.glassStrength = Math.max(0, Math.min(1, Number(v.glass) || 0));
        }
        function appearanceStatus(): string {
            return JSON.stringify({bar: Config.options.material.bar.appearanceStyle,
                dock: Config.options.material.dock.style, barHeight: Config.options.material.bar.height,
                dockHeight: Config.options.material.dock.height, menu: MateriumStart.mode,
                allApps: Config.options.overview.allAppsGrid, glass: MateriumStart.glassStrength});
        }
        function launcher(): void { MateriumStart.toggle(Quickshell.screens[0]?.name ?? ""); }
        function control(): void { GlobalStates.controlPanelOpen = !GlobalStates.controlPanelOpen; }
        function music(): void { GlobalStates.mediaControlsOpen = !GlobalStates.mediaControlsOpen; }
        function left(): void { GlobalStates.toggleSidebarLeft(Quickshell.screens[0]?.name ?? ""); }
        function right(): void { GlobalStates.toggleSidebarRight(Quickshell.screens[0]?.name ?? ""); }
        function wallpaper(path: string): void { Config.setNestedValue("background.wallpaperPath", path); }
    }

    Timer {
        interval: 550
        running: Config.ready && shell.layoutReady && Quickshell.screens.length > 0 && !shell.reportedReady
        onTriggered: {
            shell.reportedReady = true;
            console.info("MATERIUM_INIR_READY");
        }
    }
}
