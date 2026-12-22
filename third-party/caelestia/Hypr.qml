pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services

Singleton {
    id: root
    property var state: ({outputs: [], views: [], focused: {}, keyboard: {}})
    property var desktop: buildDesktop(state)
    readonly property var monitors: ({values: desktop.monitors})
    readonly property var workspaces: ({values: desktop.workspaces})
    readonly property var toplevels: ({values: desktop.windows})
    readonly property var focusedMonitor: desktop.monitors.find(m => m.id === state.focused?.id) || desktop.monitors[0] || null
    readonly property var focusedWorkspace: focusedMonitor?.activeWorkspace ?? null
    readonly property int activeWsNumber: Number(focusedWorkspace?.address) || 0
    readonly property var activeToplevel: desktop.windows.find(t => t.lastIpcObject.activated) || null
    readonly property bool capsLock: Boolean(state.keyboard?.capslock)
    readonly property bool numLock: Boolean(state.keyboard?.numlock)
    readonly property string kbLayout: String(state.keyboard?.layout || "")
    readonly property string defaultKbLayout: kbLayout
    readonly property string kbLayoutFull: kbLayout
    readonly property var focusedSpecialWorkspace: null
    property var lastSpecialWorkspace: null
    signal configReloaded

    function buildDesktop(data) {
        const monitors = [], workspaces = [], windows = [];
        const wayland = ToplevelManager.toplevels.values;
        for (const output of data.outputs || []) {
            const grid = output.workspace;
            if (!grid) continue;
            const mon = {id: output.id, focused: output.id === data.focused?.id, name: output.name, lastIpcObject: output, activeWorkspace: null};
            monitors.push(mon);
            for (let y = 0; y < grid.grid_height; y++) {
                for (let x = 0; x < grid.grid_width; x++) {
                    const index = y * grid.grid_width + x + 1;
                    const ws = {address: String(index), name: String(index), monitor: mon, x: x, y: y, toplevels: {values: []}, lastIpcObject: {type: "regular", windows: 0}};
                    workspaces.push(ws);
                    if (x === grid.x && y === grid.y) mon.activeWorkspace = ws;
                }
            }
            for (const view of (data.views || []).filter(v => v["output-id"] === output.id)) {
                const geometry = view.geometry;
                if (!geometry) continue;
                const x = grid.x + Math.floor((geometry.x + geometry.width / 2) / Math.max(1, output.geometry.width));
                const y = grid.y + Math.floor((geometry.y + geometry.height / 2) / Math.max(1, output.geometry.height));
                const workspace = workspaces.find(w => w.monitor === mon && w.x === x && w.y === y) || mon.activeWorkspace;
                const native = wayland.find(t => t.appId === view["app-id"] && t.title === view.title) || null;
                const window = {address: String(view.id), title: view.title, workspace: workspace, monitor: mon, wayland: native,
                    lastIpcObject: {class: view["app-id"], mapped: view.mapped, activated: view.activated, fullscreen: view.fullscreen ? 2 : 0,
                        floating: !view["tiled-edges"], pinned: view.sticky, at: [geometry.x, geometry.y], size: [geometry.width, geometry.height], tags: []}};
                windows.push(window);
                if (workspace) {
                    workspace.toplevels.values.push(window);
                    workspace.lastIpcObject.windows++;
                }
            }
        }
        return {monitors, workspaces, windows};
    }

    function monitorFor(screen) { return monitors.values.find(m => m.name === screen?.name) || null; }
    function workspaceByAddress(ws) { return workspaces.values.find(w => w.address === String(ws) && w.monitor === focusedMonitor) || null; }
    function isSpecialWorkspace(ws) { return false; }
    function specialWorkspaceFor(mon) { return null; }
    function hasFullscreenWindowOnWs(ws) { return ws?.toplevels.values.some(w => w.lastIpcObject.fullscreen > 1) || false; }
    function hasFullscreenWindow(mon) { return hasFullscreenWindowOnWs(mon?.activeWorkspace); }
    function trimWsName(name) { return name; }
    function isToplevelIgnored(window, ignoredTags) { return !window?.lastIpcObject.mapped; }
    function toplevelsForWs(ws, ignoredTags) { return workspaceByAddress(ws)?.toplevels.values || []; }

    function nativeCall(args) {
        Quickshell.execDetached(["/usr/local/bin/python3.12", Quickshell.shellDir + "/bsd-adapters/wayfire.py", ...args]);
    }
    function focusWorkspace(value) {
        let address = String(value);
        if (address.startsWith("r")) address = String(activeWsNumber + Number(address.substring(1)));
        const ws = workspaceByAddress(address);
        if (ws) nativeCall(["workspace", String(ws.monitor.id), String(ws.x), String(ws.y)]);
    }
    function dispatch(request) {
        const id = String(request).match(/address:0x(\d+)/);
        if (id && request.includes("window.kill")) nativeCall(["close", id[1]]);
        else if (id && request.includes("window.focus")) nativeCall(["focus", id[1]]);
        else if (id && request.includes("window.pin")) {
            const win = desktop.windows.find(w => w.address === id[1]);
            if (win) nativeCall(["pin", id[1], String(!win.lastIpcObject.pinned)]);
        } else if (id && request.includes("window.float")) {
            const win = desktop.windows.find(w => w.address === id[1]);
            if (win) nativeCall(["tile", id[1], win.lastIpcObject.floating ? "15" : "0"]);
        } else if (id && request.includes("window.move")) {
            const dest = String(request).match(/workspace = "(\d+)"/);
            const ws = dest && workspaceByAddress(dest[1]);
            if (ws) nativeCall(["move", id[1], String(ws.x), String(ws.y)]);
        }
    }
    function toggleSpecial(name) {}
    function cycleSpecialWorkspace(direction) {}

    Process {
        id: query
        command: ["/usr/local/bin/python3.12", Quickshell.shellDir + "/bsd-adapters/wayfire.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.state = JSON.parse(text); }
                catch (error) { console.warn("Wayfire IPC: " + error); }
            }
        }
    }
    Timer { interval: 1000; repeat: true; running: true; triggeredOnStart: true; onTriggered: query.running = true }
}
