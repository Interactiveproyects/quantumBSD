#!/usr/bin/env python3
"""Stage the original Serpantinum shell with FreeBSD integration patches."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import tarfile
import tempfile
import urllib.request

HERE = Path(__file__).resolve().parent
REVISION = "6e6d8319b0e6ca1a4b366e85b9f6736d835e59b5"
SHA256 = "51387d59698e27e7c70aad9f515e200ef6b811decb439a1b6b7b986594c4e7a1"
URL = f"https://codeload.github.com/ilyamiro/serpantinum/tar.gz/{REVISION}"
FONTS = {"AdwaitaMonoNerdFont-Regular.ttf", "GoogleSansFlex.ttf",
         "JetBrainsMono-Regular.ttf", "JetBrainsMono-SemiBold.ttf",
         "SymbolsNerdFontMono-Regular.ttf"}


def replace(path, old, new):
    text = path.read_text()
    if old not in text:
        raise ValueError(f"Upstream changed: {path}: {old}")
    path.write_text(text.replace(old, new, 1))


def prepare(root, archive):
    with archive.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    if digest != SHA256:
        raise ValueError("Invalid upstream checksum")
    root.mkdir(parents=True, exist_ok=True)
    prefix = f"serpantinum-{REVISION}/"
    with tarfile.open(archive) as tar:
        for member in tar:
            name = member.name.removeprefix(prefix)
            if not member.isfile():
                continue
            if name.startswith("src/assets/fonts/") and Path(name).name not in FONTS:
                continue
            if name.startswith("src/assets/sounds/start/"):
                continue
            if not (name.startswith(("src/quickshell/", "src/scripts/", "src/assets/"))
                    or name in {"LICENSE.md", "config/serpantinum/settings.json"}):
                continue
            target = root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            with tar.extractfile(member) as source, target.open("wb") as destination:
                shutil.copyfileobj(source, destination)
            target.chmod(0o755 if member.mode & 0o111 else 0o644)

    qml = root / "src/quickshell"
    shutil.copy2(HERE / "quantum.qml", qml / "quantum.qml")
    bar = qml / "bar/Bar.qml"
    replace(bar, "PanelWindow {", """PanelWindow {
                        FrameAnimation {
                            id: firstFrame
                            running: true
                            onTriggered: {
                                firstFrame.running = false;
                                console.info("QBSD_SERPANTINUM_ORIGINAL_READY");
                            }
                        }""")
    (root / "bin").mkdir(exist_ok=True)
    shutil.copy2(HERE / "serpantinum-core", root / "bin/serpantinum-core")
    (root / "bin/serpantinum-core").chmod(0o755)
    settings = root / "config/serpantinum/settings.json"
    data = json.loads(settings.read_text())
    data.setdefault("general", {}).update(autoUpdate=False, language="es")
    data.setdefault("theme", {})["matugen"] = False
    for app in data.get("dock", {}).get("apps", []):
        if app.get("desktop_id") == "ski":
            app.update(name="Archivos", comment="Administrador de archivos de QuantumBSD",
                       desktop_id="quantum-files", icon="system-file-manager")
    settings.write_text(json.dumps(data, indent=2) + "\n")

    compositor = qml / "singletons/system/Compositor.qml"
    replace(compositor, "import Quickshell\n", "import Quickshell\nimport Quickshell.Io\n")
    replace(compositor, '        const desktop =', '        if (Quickshell.env("WAYFIRE_SOCKET")) return "wayfire";\n        const desktop =')
    replace(compositor, "    property int workspacesRevision: 0", """    property int wayfireIndex: -1
    property int wayfireCount: 1
    property var wayfireOccupied: []
    Process {
        id: workspaceQuery
        command: ["quantum-wf", "ws"]
        stdout: StdioCollector {
            onStreamFinished: {
                const fields = text.trim().split(/\\s+/);
                if (fields.length < 2 || isNaN(Number(fields[0])) || isNaN(Number(fields[1]))) return;
                root.wayfireIndex = Number(fields[0]);
                root.wayfireCount = Number(fields[1]);
                root.wayfireOccupied = (fields[2] || "").split(",").filter(x => x !== "").map(Number);
                root._bumpWorkspaces();
            }
        }
    }
    Timer { interval: 750; running: root.name === "wayfire"; repeat: true; triggeredOnStart: true; onTriggered: workspaceQuery.running = true }
    property int workspacesRevision: 0""")
    for signature, body in {
        "activeWorkspaceIndexFor(outputName)": "return root.wayfireIndex;",
        "isWorkspaceOccupied(outputName, index)": "return root.wayfireOccupied.indexOf(index) !== -1;",
        "workspaceCountFor(outputName, fallbackCount)": "return root.wayfireCount;",
        "focusWorkspace(outputName, index)": 'Quickshell.execDetached(["quantum-wf", "ws", String(index)]); return;',
    }.items():
        replace(compositor, f"function {signature} {{", f'function {signature} {{\n        if (root.name === "wayfire") {{ {body} }}')
    wifi = qml / "bar/faces/wifi/WifiFace.qml"
    replace(wifi, "import Quickshell\n", "import Quickshell\nimport Quickshell.Io\n")
    replace(wifi, "property bool isWifiOn: isPreview ? true : Networking.wifiEnabled", """property bool isWifiOn: isPreview ? true : Boolean(nativeNetwork.wifiEnabled)
    property var nativeNetwork: ({})
    Process {
        id: networkQuery
        command: ["/usr/local/libexec/quantum-bsd/network", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.nativeNetwork = JSON.parse(text);
                    root.updateNetworkData();
                } catch (error) { console.warn("QuantumBSD network: " + error); }
            }
        }
    }
    Timer { interval: 5000; running: !root.isPreview; repeat: true; triggeredOnStart: true; onTriggered: networkQuery.running = true }""")
    replace(wifi, "function updateNetworkData() {", """function updateNetworkData() {
        if (!root.isPreview) {
            const data = root.nativeNetwork;
            const wifi = data.wifi;
            root.ethStatus = (data.devices || []).some(d => d.type === "wired" && d.connected) ? "Connected" : "Ethernet";
            root.wifiStatus = data.wifiEnabled ? "Enabled" : "Off";
            root.wifiSsid = wifi ? wifi.name : "";
            root.wifiIcon = !data.wifiEnabled ? "󰤮" : !wifi ? "󰤯" : wifi.signalStrength > .65 ? "󰤨" : wifi.signalStrength > .35 ? "󰤥" : "󰤟";
            return;
        }""")
    info = qml / "singletons/info/SystemInfo.qml"
    replace(info, "onTriggered: uptimeFile.reload()", "onTriggered: nativeInfo.running = true")
    begin = info.read_text()
    start = begin.index("        osReleaseFile.reload();")
    end = begin.index("        return {", start)
    begin = begin[:start] + "        nativeInfo.running = true;\n        root.refreshAvatar();\n\n" + begin[end:]
    start = begin.index("    FileView {\n        id: chassisFile")
    end = begin.index("    Process {\n        id: avatarProc", start)
    begin = begin[:start] + """    Process {
        id: nativeInfo
        command: ["serpantinum-core", "system-info"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    for (const key in data) root[key] = data[key];
                    root.isDesktop = !root.hasBatSupply;
                    const sec = root.uptimeSeconds;
                    root.bootTime = Date.now() - sec * 1000;
                    root.uptime = Math.floor(sec / 86400) + "d " + Math.floor(sec % 86400 / 3600) + "h " + Math.floor(sec % 3600 / 60) + "m";
                } catch (error) { console.warn("QuantumBSD system info: " + error); }
            }
        }
    }

""" + begin[end:]
    info.write_text(begin)

    wallpaper = qml / "singletons/theme/Wallpaper.qml"
    replace(wallpaper, "    property var engines: ({})", """    property var engines: ({})
    property string quantumWallpaper: ""
    FileView {
        path: Caching.home + "/.config/quantum/settings.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.quantumWallpaper = JSON.parse(text()).appearance.wallpaper || ""; }
            catch (error) { console.warn("QuantumBSD wallpaper: " + error); }
        }
    }""")
    replace(wallpaper, 'root.wallpaperChanged(screenName, path, transition ? transition : "fade");', 'Quickshell.execDetached(["qs", "-p", Quickshell.env("QBSD_QUANTUM_SHELL"), "ipc", "call", "shell", "setWallpaper", path]);')
    for getter in ("getWallpaper", "getWallpaperPath"):
        replace(wallpaper, f"function {getter}(screenName: string): string {{", f"function {getter}(screenName: string): string {{\n        if (root.quantumWallpaper) return root.quantumWallpaper;")
    notifications = qml / "notifications/NotificationManager.qml"
    replace(notifications, 'running: true\n        command: ["serpantinum-core", "notifications", "claim", String(Quickshell.processId)]', 'running: false\n        command: ["serpantinum-core", "notifications", "claim", String(Quickshell.processId)]')
    router = qml / "singletons/widgetcontrols/ShellRouter.qml"
    for method in ("open", "toggle"):
        replace(router, f"function {method}(id, arg, screen) {{", f'''function {method}(id, arg, screen) {{
        if (["network", "wifi", "ethernet"].indexOf(id) !== -1) {{
            closeAll();
            Quickshell.execDetached(["qs", "-p", Quickshell.env("QBSD_QUANTUM_SHELL"), "ipc", "call", "shell", "wifi"]);
            return;
        }}''')
    for script in (root / "src/scripts/system").glob("*.sh"):
        if script.stem in {"reboot", "poweroff", "sleep", "suspend"}:
            action = "suspend" if script.stem == "sleep" else script.stem
            script.write_text(f'#!/bin/sh\nexec quantum-session-control {action}\n')
    for script in (root / "src/scripts").glob("*.sh"):
        body = script.read_text()
        script.write_text(body.replace("stat -c %Y", "stat -f %m"))
    for name in ("LICENSE.md", "Font-LICENSE"):
        if name != "LICENSE.md":
            shutil.copy2(HERE / name, root / name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("--archive", type=Path)
    args = parser.parse_args()
    if args.archive:
        prepare(args.root, args.archive)
    else:
        with tempfile.TemporaryDirectory() as directory:
            archive = Path(directory) / "upstream.tar.gz"
            with urllib.request.urlopen(URL, timeout=180) as response, archive.open("wb") as destination:
                shutil.copyfileobj(response, destination)
            prepare(args.root, archive)
