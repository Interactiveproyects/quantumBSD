"""Build the upstream InnerTube module without Linux-only system helpers."""
from pathlib import Path
import shutil


def assemble(upstream, destination):
    recipe = Path(__file__).resolve().parent
    source = upstream / "crates/inir-core/src"
    target = destination / "src"
    (target / "region").mkdir(parents=True)
    for name in ("innertube.rs", "net.rs", "ytmusic_auth.rs"):
        shutil.copy2(source / name, target / name)
    for name in ("Cargo.toml", "Cargo.lock"):
        path = recipe / name
        if path.exists():
            shutil.copy2(path, destination / name)
    shutil.copy2(recipe / "main.rs", target / "main.rs")
    sha = (source / "region/script.rs").read_text()
    start = sha.index("pub(crate) fn sha1_hex(")
    end = sha.index("\n}\n", start) + 3
    (target / "region/script.rs").write_text(sha[start:end])
    pyrt = (source / "pyrt.rs").read_text()
    start = pyrt.index("pub fn splitlines(")
    end = pyrt.index("\n}\n", start) + 3
    (target / "pyrt.rs").write_text(pyrt[start:end])
