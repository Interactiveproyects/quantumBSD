"""Start the original Materium iNiR runtime with a separate user profile."""
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE / "inir-native"
SHELL = HERE.parent.parent / "shell.qml"


def migrate_widgets(profile):
    """Repair legacy imports without replacing the user's widget configuration."""
    for widget in (profile / "widgets").glob("*/*.qml"):
        if widget.is_symlink() or not widget.is_file():
            continue
        original = widget.read_text()
        updated = original.replace("import qs.modules.background.widgets\n",
                                   "import qs.modules.shared.background.widgets\n")
        if widget.name == "Lyrics.qml":
            updated = updated.replace("accentInk: CavaTheme.spectrumTone\n",
                                      "accentInk: CavaTheme.spectrumTone ?? Appearance.colors.colPrimary\n")
        if updated != original:
            pending = widget.with_suffix(".qml.new")
            pending.write_text(updated)
            pending.replace(widget)


def main():
    runtime = ROOT / "runtime/materium.qml"
    if not runtime.is_file():
        print("MATERIUM_INIR_MISSING", flush=True)
        return 1
    home = Path.home()
    config_home = Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config")
    state_home = Path(os.environ.get("XDG_STATE_HOME") or home / ".local/state")
    cache_home = Path(os.environ.get("XDG_CACHE_HOME") or home / ".cache")
    data_home = Path(os.environ.get("XDG_DATA_HOME") or home / ".local/share")
    root = config_home / "quantum/inir-native"
    profile = root / "inir"
    root.mkdir(parents=True, exist_ok=True)
    if not profile.is_dir():
        pending = root / "inir.new"
        if pending.exists():
            shutil.rmtree(pending)
        shutil.copytree(ROOT / "profile", pending)
        pending.rename(profile)
    migrate_widgets(profile)
    legacy = root / "illogical-impulse"
    if not legacy.exists():
        legacy.symlink_to("inir", target_is_directory=True)
    file = profile / "config.json"
    settings = json.loads(file.read_text())
    wallpaper = sys.argv[1] if len(sys.argv) > 1 else ""
    settings["background"]["wallpaperPath"] = wallpaper
    settings["background"]["wallpapersByMonitor"] = []
    settings["conflictKiller"] = {"autoKillNotificationDaemons": False, "autoKillTrays": False}
    settings["shellUpdates"]["enabled"] = False
    pending = file.with_suffix(".new")
    pending.write_text(json.dumps(settings, ensure_ascii=False))
    pending.replace(file)
    state = state_home / "quantum/inir-native"
    cache = cache_home / "quantum/inir-native"
    data = data_home / "quantum/inir-native"
    for folder in (state, cache, data):
        folder.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ,
               XDG_CONFIG_HOME=str(root), XDG_STATE_HOME=str(state), XDG_CACHE_HOME=str(cache),
               XDG_DATA_HOME=str(data),
               XDG_DATA_DIRS=f"{data_home}:{os.environ.get('XDG_DATA_DIRS', '/usr/local/share:/usr/share')}",
               MATERIUM_QUANTUM_SHELL=str(SHELL),
               MATERIUM_QUANTUM_SETTINGS=str(config_home / "quantum/settings.json"),
               MATERIUM_INIR_SHOW_BAR="1", MATERIUM_INIR_SHOW_DOCK="1", MATERIUM_INIR_SHOW_WIDGETS="1",
               QBSD_QUANTUM_COLORS=str(state_home / "quantum/colors.json"))
    for key in ("QS_CONFIG_PATH", "QS_CONFIG_NAME"):
        env.pop(key, None)
    qs = shutil.which("qs") or shutil.which("quickshell")
    if not qs:
        return 1
    child = subprocess.Popen([qs, "-p", str(runtime), "--no-color"], env=env,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    def stop(*_):
        if child.poll() is None:
            child.terminate()
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    try:
        with child.stdout:
            for line in child.stdout:
                line = line.rstrip()
                if "MATERIUM_INIR_READY" in line:
                    print("MATERIUM_INIR_READY", flush=True)
                elif "ERROR:" in line or "ERROR quickshell" in line:
                    print(line, flush=True)
    finally:
        stop()
        child.wait()
    return child.returncode


if __name__ == "__main__":
    raise SystemExit(main())
