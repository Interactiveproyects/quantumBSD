#!/usr/bin/env python3
"""Assemble the original iNiR interface from pinned, GPL-licensed sources."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.request
import linux_port

HERE = Path(__file__).resolve().parent
ARCHIVES = {
    "inir.tar.gz": ("https://codeload.github.com/snowarch/iNiR/tar.gz/6f808a11527c33e36fbb324b1f52c584bd21c99a", "78a13e8577ad664b4a8aa2a8f844a2dbfc396d562210422b98831f709bed7697"),
    "profile.tar.gz": ("https://codeload.github.com/Elvislrd/inir-niri/tar.gz/ea06b92a5c0c763e19379acb6d2beb60138399de", "2b19b9802dba6afdd2ae68ef709084d1925a1729cb3691db444ae8b625ae2407"),
    "ii-2.36.31.tar.gz": ("https://github.com/snowarch/inir-hub/releases/download/packages/ii-2.36.31.tar.gz", "445bb23ac46a8d64e9abf18f4538d356d7641dab8a10c31d63daec0dc7252a4e"),
    "iris-2.33.170.tar.gz": ("https://github.com/snowarch/inir-hub/releases/download/packages/iris-2.33.170.tar.gz", "f59043aba91c4a904737122a6be9be12472cbb648c11d8631584337fb018ba6b"),
    "nihil-4.9.5.tar.gz": ("https://github.com/snowarch/inir-hub/releases/download/packages/nihil-4.9.5.tar.gz", "75aab0114a095cd3015d0bc142372c637522e00e0087166ed319d8f0e9417573"),
    "waffle-2.34.46.tar.gz": ("https://github.com/snowarch/inir-hub/releases/download/packages/waffle-2.34.46.tar.gz", "c08a98ae8b8193ddfec5fcdb65d4bf0294517aa5effb945a433dd54995d459aa"),
}
MUSIC_ARCHIVES = {
    "inir-accel.tar.gz": ("https://codeload.github.com/snowarch/inir-accel/tar.gz/16624d37ff53374a9e5687cebfca4bdfa691c144", "e6dae408737646392880fefc6c9eb974ec3992ce187a323e044489a89f82e296"),
    "yt-dlp": ("https://github.com/yt-dlp/yt-dlp/releases/download/2026.12.12/yt-dlp", "64dc23fcd1838b1c085d20b4e60c63add7d8847f93348f58f28dc91ddf9a07cf"),
    "quickjs.tar.gz": ("https://codeload.github.com/quickjs-ng/quickjs/tar.gz/refs/tags/v0.18.0", "28bcd89aa3683fd2a946537e5ce3f11cc46b5cbf3383c7561aaef3df5ff9f1dd"),
}
MAPPINGS = {
    "popups/bar": "modules/ii/bar",
    "popups/controlPanel": "modules/ii/controlPanel",
    "popups/mediaControls": "modules/shared/mediaControls",
    "widgets": "modules/shared/background/widgets",
    "common/widgets": "modules/common/widgets",
    "iris/widgets": "modules/iris/widgets",
}


def archive(name, cache):
    url, digest = (ARCHIVES | MUSIC_ARCHIVES)[name]
    target = cache / name
    if not target.exists():
        with urllib.request.urlopen(url, timeout=120) as response, target.open("xb") as output:
            shutil.copyfileobj(response, output)
    with target.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
            raise ValueError(f"Checksum incorrecto: {name}")
    return target


def unpack(source, target):
    with tarfile.open(source) as stream:
        stream.extractall(target, filter="data")


def merge(source, target):
    for f in source.rglob("*"):
        if not f.is_file():
            continue
        output = target / f.relative_to(source)
        output.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(f, output)
        manifest = output.parent / "qmldir"
        if output.suffix == ".qml" and manifest.exists():
            text = manifest.read_text()
            if not re.search(r"(?m)^[^\n#]*\b" + re.escape(output.name) + r"(\s|$)", text):
                prefix = "singleton " if f.read_text().startswith("pragma Singleton") else ""
                manifest.write_text(text.rstrip() + f"\n{prefix}{output.stem} 1.0 {output.name}\n")


def replace(path, old, new):
    text = path.read_text()
    if old not in text:
        raise ValueError(f"Unexpected upstream file: {path.name}")
    path.write_text(text.replace(old, new, 1))


def prepare_innertube(runtime, cache, native_innertube):
    from importlib.util import spec_from_file_location, module_from_spec
    recipe = HERE / "innertube/assemble.py"
    spec = spec_from_file_location("innertube_assemble", recipe)
    module = module_from_spec(spec)
    spec.loader.exec_module(module)
    tools = runtime / "scripts/native-tools"
    with tempfile.TemporaryDirectory() as work:
        work = Path(work)
        unpack(archive("inir-accel.tar.gz", cache), work)
        upstream = next(work.glob("inir-accel-*"))
        shutil.copy2(upstream / "LICENSE", tools / "InnerTube-LICENSE")
        if native_innertube:
            shutil.copy2(native_innertube, tools / "quantum-innertube")
        else:
            if not sys.platform.startswith("freebsd"):
                raise RuntimeError("Build InnerTube on FreeBSD or supply --native-innertube")
            build = work / "build"
            module.assemble(upstream, build)
            subprocess.run(["cargo", "build", "--locked", "--release"], cwd=build, check=True)
            shutil.copy2(build / "target/release/quantum-innertube", tools / "quantum-innertube")
    (tools / "quantum-innertube").chmod(0o755)
    (runtime / "scripts/innertube-runtime.sh").chmod(0o755)


def prepare_music(runtime, cache, native_qjs=None, native_innertube=None):
    tools = runtime / "scripts/native-tools"
    tools.mkdir(parents=True)
    shutil.copy2(archive("yt-dlp", cache), tools / "yt-dlp")
    with tempfile.TemporaryDirectory() as work:
        work = Path(work)
        unpack(archive("quickjs.tar.gz", cache), work)
        source = work / "quickjs-0.18.0"
        if native_qjs:
            shutil.copy2(native_qjs, tools / "qjs")
        else:
            if not sys.platform.startswith("freebsd"):
                raise RuntimeError("Build native QuickJS on FreeBSD or supply --native-qjs")
            subprocess.run(["cc", "-O2", "-D_GNU_SOURCE", "-I.", "-pthread", "-Wl,-E",
                            "qjs.c", "gen/repl.c", "gen/standalone.c", "quickjs.c", "quickjs-libc.c",
                            "dtoa.c", "libregexp.c", "libunicode.c", "-lm", "-o", str(tools / "qjs")],
                           cwd=source, check=True)
        shutil.copy2(source / "LICENSE", tools / "QuickJS-LICENSE")
    (tools / "qjs").chmod(0o755)
    (runtime / "scripts/yt-dlp-runtime.sh").chmod(0o755)
    prepare_innertube(runtime, cache, native_innertube)
    home = runtime / "modules/ii/sidebarLeft/innertune/InnerTuneHome.qml"
    home.write_text(home.read_text().replace("YT Music runtime unavailable. Run inir doctor, then tap to retry.",
                                            "No se pudo iniciar YouTube Music. Tocá para reintentar."))
    music = runtime / "services/YtMusic.qml"
    text = music.read_text()
    for prop in ("time-pos", "duration", "pause", "eof-reached"):
        pattern = r'^\s*command: .*echo .*get_property.*' + re.escape(prop) + r'.*socat.*$'
        replacement = '        command: ["/usr/local/bin/python3.12", Directories.scriptPath + "/mpv-ipc.py", root.ipcSocket, JSON.stringify({command: ["get_property", "' + prop + '"]})]'
        text, n = re.subn(pattern, lambda _: replacement, text, count=1, flags=re.M)
        if n != 1:
            raise ValueError("Unexpected mpv IPC query: " + prop)
    text = re.sub(r'^\s*command: .*echo .*commandData.*socat.*$', '        command: ["/usr/local/bin/python3.12", Directories.scriptPath + "/mpv-ipc.py", root.ipcSocket, commandData]', text, count=1, flags=re.M)
    text = text.replace('property string ipcSocket: "/tmp/qs-ytmusic-mpv.sock"', 'property string ipcSocket: Quickshell.env("XDG_RUNTIME_DIR") + "/qs-ytmusic-mpv.sock"')
    text = text.replace('["--js-runtimes", "deno", "--remote-components", "ejs:github"]', '["--js-runtimes", "quickjs:" + Directories.scriptPath + "/native-tools/qjs", "--remote-components", "ejs:github"]')
    text = text.replace('js-runtimes=deno,remote-components=ejs:github', 'js-runtimes=quickjs:" + Directories.scriptPath + "/native-tools/qjs,remote-components=ejs:github')
    check = '        command: ["/bin/sh", "-c", ' + json.dumps('command -v mpv >/dev/null && test -x "$2" && "$1" --version >/dev/null && "$2" --version >/dev/null') + ', "_", root._ytDlpRunner, Directories.scriptPath + "/native-tools/qjs"]'
    text, count = re.subn(r'^\s*command: .*missing=.*socat.*deno.*$', lambda _: check, text, count=1, flags=re.M)
    if count != 1:
        raise ValueError("Unexpected YouTube Music dependency probe")
    text = text.replace("YT Music runtime unavailable. Run inir doctor.", "YouTube Music runtime unavailable")
    text = text.replace('    function search(query, filter): void {', """    property string pendingSearchQuery: ""
    property string pendingSearchFilter: "songs"
    function retryPendingSearch(): void {
        if (!root.pendingSearchQuery || (!root.available && !InnerTube.available)) return
        const query = root.pendingSearchQuery
        const filter = root.pendingSearchFilter
        root.pendingSearchQuery = ""
        Qt.callLater(() => root.search(query, filter))
    }
    onAvailableChanged: root.retryPendingSearch()

    function search(query, filter): void {""", 1)
    text = text.replace("            if (!_checkAvailability.running) _checkAvailability.running = true\n            return",
                        """            root.pendingSearchQuery = query.trim()
            root.pendingSearchFilter = filter || "songs"
            root.searching = true
            InnerTube.ensureInitialized()
            if (!_checkAvailability.running) _checkAvailability.running = true
            return""", 1)
    text = text.replace("        target: InnerTube\n        function onConnectingChanged()",
                        "        target: InnerTube\n        function onAvailableChanged() { root.retryPendingSearch() }\n        function onConnectingChanged()", 1)
    text = text.replace('        target: "ytmusic"\n', """        target: "ytmusic"
        function search(query: string): void { root.search(query, "songs"); }
        function playResult(index: int): void { root.playFromSearch(index); }
        function status(): string {
            return JSON.stringify({available: root.available, browsing: InnerTube.available,
                searching: root.searching, results: root.searchResults.length, playing: root.isPlaying,
                videoId: root.currentVideoId, error: root.error || InnerTube.error});
        }
""", 1)
    music.write_text(text)


def prepare(destination, cache, native_qjs=None, native_innertube=None):
    destination.mkdir(parents=True)
    with tempfile.TemporaryDirectory() as temp:
        temp = Path(temp)
        unpack(archive("inir.tar.gz", cache), temp)
        unpack(archive("profile.tar.gz", cache), temp)
        base = next(temp.glob("iNiR-*"))
        profile = next(temp.glob("inir-niri-*"))
        runtime = destination / "runtime"
        runtime.mkdir()
        for name in ("GlobalStates.qml", "VERSION", "LICENSE", "NOTICE", "assets", "defaults", "modules", "scripts", "sdata", "services", "translations"):
            src = base / name
            if src.is_dir():
                shutil.copytree(src, runtime / name)
            else:
                shutil.copy2(src, runtime / name)
        families = [key for key in ARCHIVES if key not in ("inir.tar.gz", "profile.tar.gz")]
        for name in families:
            family = name.split("-")[0]
            unpack(archive(name, cache), runtime / "modules" / family)
        (runtime / "plugins.list").write_text("ii\niris\nnihil\nwaffle\n")
        for src, dst in MAPPINGS.items():
            merge(profile / src, runtime / dst)
        merge(HERE / "overlays", runtime)
        os.environ["WAYFIRE_SOCKET"] = "build"
        os.environ.pop("NIRI_SOCKET", None)
        linux_port.wire_quantum_controls(runtime)
        linux_port.wire_search_glass(runtime)
        linux_port.wire_desktop_overlay(runtime)
        linux_port.wire_desktop_glass(runtime)
        linux_port.wire_quantum_widgets(runtime)
        linux_port.wire_media_glass(runtime)
        linux_port.wire_spotify(runtime)
        merge(HERE / "bsd-adapters", runtime)
        prepare_music(runtime, cache, native_qjs, native_innertube)
        shutil.copy2(HERE / "materium.qml", runtime / "materium.qml")
        # Preserve native branding and live colors from Quantum's actual theme.
        path = runtime / "modules/common/Directories.qml"
        replace(path, 'property string generatedMaterialThemePath: `${Directories.stateUserPath}/generated/colors.json`',
                'property string generatedMaterialThemePath: Quickshell.env("QBSD_QUANTUM_COLORS") || `${Directories.stateUserPath}/generated/colors.json`')
        path = runtime / "modules/ii/kit/CustomIcon.qml"
        replace(path, "const fullPathWhenSourceIsIconName", 'if (root.source === "quantum-symbolic") return "file:///usr/local/etc/xdg/quickshell/quantum/assets/quantum-mark.svg";\n            const fullPathWhenSourceIsIconName')
        path = runtime / "modules/ii/bar/LeftSidebarButton.qml"
        replace(path, "SystemInfo.distroIcon :", '"quantum-symbolic" :')
        replace(path, "colorize: true", 'colorize: root.iconName !== "distro" && root.iconName !== "avatar"')
        path = runtime / "services/AppLauncher.qml"
        replace(path, "function launchNetworkSettings(useEthernet: bool): void {",
                'function launchNetworkSettings(useEthernet: bool): void {\n        Quickshell.execDetached(["qs", "-p", Quickshell.env("MATERIUM_QUANTUM_SHELL"), "ipc", "call", "shell", "wifi"]); return;')
        appearance = runtime / "modules/common/Appearance.qml"
        replace(appearance, "property bool effectsEnabled: !Config.options", 'property bool effectsEnabled: Quickshell.env("QT_QUICK_BACKEND") !== "software" && !Config.options')
        for relative in ("modules/ii/sidebarLeft/SidebarLeftContent.qml", "modules/ii/sidebarRight/SidebarRightContent.qml", "modules/ii/sidebarRight/CompactSidebarRightContent.qml"):
            path = runtime / relative
            path.write_text(path.read_text().replace("layer.enabled: root.panelVisible", "layer.enabled: Appearance.effectsEnabled && root.panelVisible"))
        # Both IP providers use HTTPS and accept zero-degree coordinates.
        weather = runtime / "services/Weather.qml"
        text = weather.read_text()
        text = text.replace("http://ip-api.com/json/?fields=lat,lon,city,regionName,countryCode", "https://ipwho.is/")
        text = text.replace('if (data.lat && data.lon)', 'if (data.success !== false && Number.isFinite(data.latitude) && Number.isFinite(data.longitude))')
        text = text.replace("lat: data.lat,", "lat: data.latitude,").replace("lon: data.lon,", "lon: data.longitude,")
        text = text.replace('data.regionName ? `, ${data.regionName}`', 'data.region ? `, ${data.region}`')
        text = text.replace('String(data.countryCode ?? "")', 'String(data.country_code ?? "")')
        text = text.replace('id: fallbackLocator\n        command: ["curl", "-s", "--max-time", "10", "https://ipwho.is/"]',
                            'id: fallbackLocator\n        command: ["curl", "-fsSL", "--connect-timeout", "5", "--max-time", "12", "https://ipapi.co/json/"]')
        text = text.replace("if (data.latitude && data.longitude)", "if (Number.isFinite(data.latitude) && Number.isFinite(data.longitude))")
        text = text.replace('["curl", "-s", "--max-time", "10", "https://ipwho.is/"]', '["curl", "-fsSL", "--connect-timeout", "5", "--max-time", "12", "https://ipwho.is/"]')
        text = text.replace('["curl", "-s", "--max-time", "10",\n                    "https://nominatim', '["curl", "-fsSL", "-A", "QuantumBSD/2.0 (https://quantumbsd.sourceforge.io/)", "--connect-timeout", "5", "--max-time", "12",\n                    "https://nominatim')
        text = text.replace('["curl", "-s", "--max-time", "10",\n                "https://nominatim', '["curl", "-fsSL", "-A", "QuantumBSD/2.0 (https://quantumbsd.sourceforge.io/)", "--connect-timeout", "5", "--max-time", "12",\n                "https://nominatim')
        text = text.replace('["curl", "-s", "--max-time", "15",', '["curl", "-fsSL", "--connect-timeout", "5", "--max-time", "15",')
        text = text.replace('console.info("[Weather] Location (fallback):", root.location.name)', 'console.info("[Weather] Location (fallback):", root.redactedLogLocationName(root.location.name))')
        weather.write_text(text)
        vpn = runtime / "services/Vpn.qml"
        replace(vpn, "profilesProc.running = true", "if (root.hasNmcli) profilesProc.running = true")

        # The full supplied profile is retained, with platform-dependent paths fixed.
        profile_dest = destination / "profile"
        shutil.copytree(profile / "config/inir", profile_dest)
        # Apply the supplied archive's compatibility corrections to new profiles.
        launcher = HERE.parents[2] / "components/usr/local/etc/xdg/quickshell/quantum/modules/materium"
        sys.path.insert(0, str(launcher))
        from importlib import import_module
        import_module("launch-inir").migrate_widgets(profile_dest)
        file = profile_dest / "config.json"
        data = json.loads(file.read_text())
        data["conflictKiller"] = {"autoKillNotificationDaemons": False, "autoKillTrays": False}
        data["shellUpdates"]["enabled"] = False
        data["screenTime"]["enable"] = False
        data["appearance"]["typography"]["syncWithSystem"] = False
        data["appearance"]["iconTheme"] = ""
        data["material"]["bar"]["screenList"] = []
        data["material"]["dock"]["screenList"] = []
        data["background"]["backend"]["provider"] = "quantum"
        data["background"]["wallpaperPath"] = "/usr/local/share/backgrounds/quantum/animados/materium-yami.mp4"
        data["background"]["wallpapersByMonitor"] = []
        data["enabledPanels"] = ["iiBar", "iiBackground", "iiControlPanel", "iiDock", "iiDashboard", "iiMediaControls", "iiOverview", "iiSidebarLeft", "iiSidebarRight"]
        data["background"]["widgets"]["custom"]["inircam-widget"]["enable"] = False
        data["background"]["widgets"]["customImage"]["path"] = ""
        data["background"]["widgets"]["customImage"]["folder"] = ""
        data["overlay"]["floatingImage"]["imageSource"] = ""
        data["ytmusic"]["connected"] = False
        data["ytmusic"]["cookiesPath"] = ""
        data["hotspot"].pop("password", None)
        file.write_text(json.dumps(data, ensure_ascii=False))
        shutil.copy2(HERE / "LICENSE", destination / "LICENSE")
        shutil.copy2(HERE / "NOTICE.md", destination / "NOTICE.md")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--cache", type=Path)
    parser.add_argument("--native-qjs", type=Path)
    parser.add_argument("--native-innertube", type=Path)
    args = parser.parse_args()
    if args.cache:
        args.cache.mkdir(parents=True, exist_ok=True)
        prepare(args.destination, args.cache, args.native_qjs, args.native_innertube)
    else:
        with tempfile.TemporaryDirectory() as cache:
            prepare(args.destination, Path(cache), args.native_qjs, args.native_innertube)
