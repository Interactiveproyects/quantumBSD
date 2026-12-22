#!/usr/local/bin/python3.12
"""Start Caelestia's original shell and its FreeBSD QML plugins."""
import json
import os
from pathlib import Path

shell = Path(__file__).resolve().parents[2]
native = shell / "modules/caelestial/native"
library = native / "lib"
qml = library / "qml"
config = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "caelestia"
config.mkdir(parents=True, exist_ok=True)
settings = config / "shell.json"
if not settings.exists():
    settings.write_text(json.dumps({"background": {"wallpaperEnabled": False}}) + "\n")

state = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "caelestia/wallpaper/path.txt"
if not state.exists() or not Path(state.read_text().strip()).is_file():
    try:
        quantum = json.loads((config.parent / "quantum/settings.json").read_text())
        wallpaper = Path(quantum.get("appearance", {}).get("wallpaper", ""))
    except (OSError, ValueError):
        wallpaper = Path("")
    if not wallpaper.is_file():
        wallpaper = native / "runtime/assets/wallpaper.webp"
    state.parent.mkdir(parents=True, exist_ok=True)
    state.write_text(str(wallpaper) + "\n")

environment = dict(os.environ,
    LD_LIBRARY_PATH=":".join(filter(None, (str(library), str(qml / "Caelestia/lib"), os.environ.get("LD_LIBRARY_PATH")))),
    QML_IMPORT_PATH=":".join(filter(None, (str(qml), os.environ.get("QML_IMPORT_PATH")))),
    QBSD_QUANTUM_SHELL=str(shell / "shell.qml"),
)
# Caelestia's original shader-based panel geometry needs Qt's RHI renderer.
# Mesa can provide OpenGL in software on systems without GPU acceleration.
if environment.get("QT_QUICK_BACKEND") == "software":
    environment.pop("QT_QUICK_BACKEND")
    environment["QSG_RHI_BACKEND"] = "opengl"

os.execvpe("qs", ["qs", "-p", str(native / "runtime/quantum.qml"), "--no-color"], environment)
