#!/usr/local/bin/python3.12
"""Manage Quarki's local Interactive AI models using native Ollama."""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
import zipfile

HERE = Path(__file__).resolve().parent
ROOT = Path(os.environ.get("QUARKI_AI_HOME", Path.home() / ".local/share/interactive-ai/0.1"))
MODELS = ROOT / "models"
HOST = "127.0.0.1:" + os.environ.get("QUARKI_AI_PORT", "11439")
REGISTRY = "https://registry.ollama.ai/v2/library/qwen2.5/blobs/"
LIMIT = 512_000_000
COMPACT = "interactive-ai:compacta"
BUNDLED = Path("/usr/local/share/quantum/ai/Interactive-AI-Compacta-0.1.zip")
COMPACT_SHA = "a8b0c51577010a279d933d14c2a8ab4b268079d44c5c8830c0a93900f1827c67"
FULL = {
    "interactive-ai:0.1": "models/manifests-v2/ollama.com/library/interactive-ai/0.1",
    "interactive-ai:8b": "models/manifests/registry.ollama.ai/library/qwen3/8b",
    "interactive-ai:vision": "models/manifests/registry.ollama.ai/library/qwen3-vl/2b-instruct",
}


def manifest_path(name):
    model, tag = name.split(":", 1)
    return MODELS / "manifests/registry.ollama.ai/library" / model / tag


def descriptors(raw):
    manifest = json.loads(raw)
    entries = [manifest["config"], *manifest["layers"]]
    for entry in entries:
        digest = entry["digest"]
        size = entry["size"]
        if not re.fullmatch(r"sha256:[0-9a-f]{64}", digest) or not isinstance(size, int) or size < 0:
            raise ValueError("Manifest contiene un archivo inválido")
    return entries


def blob_path(entry):
    return MODELS / "blobs" / entry["digest"].replace(":", "-", 1)


def save_blob(entry, open_source):
    path = blob_path(entry)
    path.parent.mkdir(parents=True, exist_ok=True)
    expected = entry["digest"].split(":")[1]
    if path.is_file() and path.stat().st_size == entry["size"]:
        with path.open("rb") as stream:
            if hashlib.file_digest(stream, "sha256").hexdigest() == expected:
                return
    digest = hashlib.sha256()
    temporary = None
    total = 0
    try:
        with open_source(entry) as source, tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as out:
            temporary = Path(out.name)
            while chunk := source.read(1024 * 1024):
                total += len(chunk)
                if total > entry["size"]:
                    raise ValueError("El archivo excede el tamaño del manifiesto")
                out.write(chunk)
                digest.update(chunk)
        if total != entry["size"] or digest.hexdigest() != expected:
            raise ValueError("SHA-256 incorrecto: " + entry["digest"])
        temporary.replace(path)
        print(f"Verificado {path.name[:22]}… ({total:,} bytes)", flush=True)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


def install_manifest(name, raw, open_source, compact=False):
    entries = descriptors(raw)
    if compact:
        if hashlib.sha256(raw).hexdigest() != COMPACT_SHA:
            raise ValueError("El manifiesto compacto no coincide con la versión aprobada")
        if sum(entry["size"] for entry in entries) + len(raw) > LIMIT:
            raise ValueError("El modelo compacto excede 512 MB")
    for entry in entries:
        save_blob(entry, open_source)
    target = manifest_path(name)
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as out:
        out.write(raw)
        temporary = Path(out.name)
    temporary.replace(target)
    print(f"Modelo instalado: {name}", flush=True)


def compact_download():
    if BUNDLED.is_file():
        import_archive(BUNDLED)
        return
    raw = (HERE / "interactive-ai-compact.json").read_bytes()
    install_manifest(COMPACT, raw, lambda entry: urllib.request.urlopen(REGISTRY + entry["digest"], timeout=120), compact=True)


def import_archive(path):
    with zipfile.ZipFile(path) as archive:
        names = set(archive.namelist())
        compact_path = "models/manifests/registry.ollama.ai/library/interactive-ai/compacta"
        if compact_path in names:
            selected = {COMPACT: compact_path}
        else:
            selected = {name: path for name, path in FULL.items() if path in names}
        if not selected:
            raise ValueError("El archivo no incluye modelos de Interactive AI compatibles")
        for name, source in selected.items():
            raw = archive.read(source)
            install_manifest(name, raw, lambda entry: archive.open("models/blobs/" + entry["digest"].replace(":", "-", 1)), compact=name == COMPACT)
    print("Importación finalizada.", flush=True)


def tags():
    with urllib.request.urlopen("http://" + HOST + "/api/tags", timeout=2) as response:
        return {m["name"] for m in json.load(response)["models"]}


def ensure_server():
    if not shutil.which("ollama"):
        raise RuntimeError("Instalá Ollama nativo de FreeBSD desde Quarki")
    expected = {name for name in (COMPACT, *FULL) if manifest_path(name).is_file()}
    if not expected:
        raise RuntimeError("Instalá o importá un modelo de Interactive AI")
    try:
        running = tags()
    except (OSError, ValueError, urllib.error.URLError):
        running = None
    if running is not None:
        if not (expected & running):
            raise RuntimeError("El puerto de Interactive AI está ocupado por otro servicio")
        return
    environment = dict(os.environ, OLLAMA_HOST=HOST, OLLAMA_MODELS=str(MODELS),
                       OLLAMA_NO_CLOUD="1", OLLAMA_MAX_LOADED_MODELS="1",
                       OLLAMA_CONTEXT_LENGTH="2048", OLLAMA_KEEP_ALIVE="1m")
    with (ROOT / "ollama.log").open("ab") as log:
        process = subprocess.Popen(["ollama", "serve"], env=environment,
                                   stdin=subprocess.DEVNULL, stdout=log, stderr=log,
                                   start_new_session=True)
    for _ in range(100):
        if process.poll() is not None:
            raise RuntimeError("Ollama no pudo iniciar. Revisá " + str(ROOT / "ollama.log"))
        try:
            if expected & tags():
                return
        except (OSError, ValueError, urllib.error.URLError):
            pass
        time.sleep(.2)
    process.terminate()
    raise RuntimeError("Interactive AI no respondió a tiempo")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["compact-install", "import", "start", "status"])
    parser.add_argument("archive", type=Path, nargs="?")
    args = parser.parse_args()
    ROOT.mkdir(parents=True, exist_ok=True, mode=0o700)
    with (ROOT / ".lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if args.action == "compact-install":
            compact_download()
        elif args.action == "import":
            if not args.archive:
                parser.error("Indicá el archivo .pyz o .zip")
            import_archive(args.archive)
        elif args.action == "status":
            print(json.dumps({"models": sorted(tags())}))
            return
        ensure_server()
        print("Interactive AI lista.", flush=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, KeyError, zipfile.BadZipFile) as error:
        raise SystemExit(str(error))
