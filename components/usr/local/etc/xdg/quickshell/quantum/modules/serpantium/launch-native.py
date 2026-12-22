#!/usr/local/bin/python3.12
"""Run the upstream shell within the current QuantumBSD Wayland session."""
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

environment = dict(os.environ, PATH=str(runtime / "bin") + ":" + os.environ["PATH"],
                   SERPANTINUM_DIR=str(runtime / "src"),
                   QS_DIR=str(runtime / "src/quickshell"),
                   QS_CONFIG_DIR=str(config),
                   QS_STATE_DIR=str(Path.home() / ".local/state/quantum/serpantium-native"),
                   QS_CACHE_DIR=str(Path.home() / ".cache/quantum/serpantium-native"),
                   QBSD_QUANTUM_SHELL=str(shell / "shell.qml"))
os.execvpe("qs", ["qs", "-p", str(runtime / "src/quickshell/quantum.qml"), "--no-color"], environment)
