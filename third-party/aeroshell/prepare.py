#!/usr/bin/env python3
"""Prepare the supplied AeroShell source trees for a native FreeBSD build."""
import argparse
import json
from pathlib import Path
import shutil

parser = argparse.ArgumentParser()
parser.add_argument("sources", type=Path)
parser.add_argument("quantum_logo", type=Path)
args = parser.parse_args()
base = args.sources / "vistathemeplasma-Plasma-6.8"
template = Path(__file__).resolve().parent
shell = base / "plasma/shells/io.gitgud.catpswin56.desktop"
layout = shell / "contents/layout.js"
layout_text = layout.read_text()
layout_text = layout_text.replace("panel.height = 30", "panel.height = 42")
# The supplied tree has no WMP toolbar plugin. Plasma's native controller
# preserves the media action without making a broken applet at first login.
layout_text = layout_text.replace(
    'panel.addWidget("io.gitgud.catpswin56.wmptoolbar")',
    'panel.addWidget("org.kde.plasma.mediacontroller")')
layout_text += """
// QuantumBSD defaults: upstream gadgets are real Plasma applets.
for (const desktop of desktops()) {
    desktop.wallpaperPlugin = "org.kde.image";
    desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    desktop.writeConfig("Image", "file:///usr/local/share/backgrounds/quantum/winztum.jpg");
    const geometry = screenGeometry(desktop.screen);
    const x = Math.max(24, geometry.width - 190);
    desktop.addWidget("io.gitgud.catpswin56.gadgets.clock", x, 28, 152, 152);
    desktop.addWidget("io.gitgud.catpswin56.gadgets.cpu", x, 195, 152, 152);
}
"""
layout.write_text(layout_text)
meta = shell / "metadata.json"
data = json.loads(meta.read_text())
data["KPlugin"]["Name"] = "Winztum (AeroShell)"
data["KPlugin"]["Description"] = "QuantumBSD native AeroShell desktop"
meta.write_text(json.dumps(data, ensure_ascii=False, indent=4) + "\n")
start = base / "plasma/plasmoids/io.gitgud.catpswin56.vistastart/contents/ui/orbs"
# Keep the original three-state sprite behavior, but apply Quantum branding.
for item in start.glob("orb_*.png"):
    shutil.copyfile(args.quantum_logo, item)
# The FreeBSD port doesn't ship the Linux Plasma-NM applet backend.
# Preserve all upstream QML and substitute its entry point with the BSD adapter.
network = base / "plasma/plasmoids/io.gitgud.catpswin56.networkmanagement/contents/ui"
main = network / "main.qml"
if not (network / "LinuxNetworkManagement.qml").exists():
    main.rename(network / "LinuxNetworkManagement.qml")
shutil.copyfile(template / "FreeBSDNetwork.qml", main)

# Use the existing Quantum power transition for native Start menu actions.
menu = base / "plasma/plasmoids/io.gitgud.catpswin56.vistastart/contents/ui/MenuRepresentation.qml"
menu_text = menu.read_text()
needle = 'systemModel.trigger(sourceIndex.row, "", null);'
replacement = """const decoration = sourceModel.data(sourceIndex, sourceModel.KItemModels.KRoleNames.role("decoration"));
                const action = ({"system-shutdown": "poweroff", "system-reboot": "reboot", "system-suspend": "suspend"})[String(decoration)];
                if (action) {
                    executable.exec("/usr/local/bin/quantum-session-control " + action);
                    return;
                }
                systemModel.trigger(sourceIndex.row, "", null);"""
if needle not in menu_text:
    raise ValueError("Original system action handler missing")
menu.write_text(menu_text.replace(needle, replacement))
