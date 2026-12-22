#!/usr/local/bin/python3.12
"""Run the upstream shell within the current QuantumBSD Wayland session."""
import json
import os
from pathlib import Path
import shutil

shell = Path(__file__).resolve().parents[2]
runtime = shell / "modules/serpantium/native"
config = Path.home() / ".config/quantum/serpantium-native"
config.mkdir(parents=True, exist_ok=True)
settings = config / "settings.json"
if not settings.exists():
    shutil.copyfile(runtime / "config/serpantinum/settings.json", settings)

# Replace the upstream default file manager only when Ski is absent.
try:
    profile = json.loads(settings.read_text())
    apps = profile.get("dock", {}).get("apps", [])
    migrated = False
    if not Path("/usr/local/share/applications/ski.desktop").exists():
        for app in apps:
            if app.get("desktop_id") in ("ski", "ski.desktop"):
                app.update(name="Archivos", comment="Administrador de archivos de QuantumBSD",
                           desktop_id="quantum-files", icon="system-file-manager")
                migrated = True
    if migrated:
        temporary = settings.with_suffix(".tmp")
        temporary.write_text(json.dumps(profile, indent=2) + "\n")
        temporary.replace(settings)
except (OSError, ValueError):
    pass

environment = dict(os.environ, PATH=str(runtime / "bin") + ":" + os.environ["PATH"],
                   SERPANTINUM_DIR=str(runtime / "src"),
                   QS_DIR=str(runtime / "src/quickshell"),
                   QS_CONFIG_DIR=str(config),
                   QS_STATE_DIR=str(Path.home() / ".local/state/quantum/serpantium-native"),
                   QS_CACHE_DIR=str(Path.home() / ".cache/quantum/serpantium-native"),
                   QBSD_QUANTUM_SHELL=str(shell / "shell.qml"))
if environment.get("QT_QUICK_BACKEND") == "software":
    environment.pop("QT_QUICK_BACKEND")
    environment["QSG_RHI_BACKEND"] = "opengl"
os.execvpe("qs", ["qs", "-p", str(runtime / "src/quickshell/quantum.qml"), "--no-color"], environment)
