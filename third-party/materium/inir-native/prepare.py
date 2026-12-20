#!/usr/bin/env python3
"""Assemble the original iNiR interface from pinned, GPL-licensed sources."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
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
MAPPINGS = {
    "popups/bar": "modules/ii/bar",
    "popups/controlPanel": "modules/ii/controlPanel",
    "popups/mediaControls": "modules/shared/mediaControls",
    "widgets": "modules/shared/background/widgets",
    "common/widgets": "modules/common/widgets",
    "iris/widgets": "modules/iris/widgets",
}


def archive(name, cache):
    url, digest = ARCHIVES[name]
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


def prepare(destination, cache):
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
        linux_port.wire_media_glass(runtime)
        linux_port.wire_spotify(runtime)
        merge(HERE / "bsd-adapters", runtime)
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
        # The full supplied profile is retained, with platform-dependent paths fixed.
        profile_dest = destination / "profile"
        shutil.copytree(profile / "config/inir", profile_dest)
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
        file.write_text(json.dumps(data, ensure_ascii=False))
        shutil.copy2(HERE / "LICENSE", destination / "LICENSE")
        shutil.copy2(HERE / "NOTICE.md", destination / "NOTICE.md")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--cache", type=Path)
    args = parser.parse_args()
    if args.cache:
        args.cache.mkdir(parents=True, exist_ok=True)
        prepare(args.destination, args.cache)
    else:
        with tempfile.TemporaryDirectory() as cache:
            prepare(args.destination, Path(cache))
