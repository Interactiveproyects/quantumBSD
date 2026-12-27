#!/usr/local/bin/python3.12
"""Refresh live-backed installer archives after installing native AeroShell."""
import argparse
import hashlib
import lzma
from pathlib import Path
import shutil
import subprocess
import tarfile

REF = "quantumbsd.content.sha256"
LENGTH = "quantumbsd.content.size"


def package_versions(root):
    prefix = ["chroot", str(root)] if root != Path("/") else []
    result = subprocess.check_output(prefix + ["pkg", "query", "-a", "%n %v"], text=True)
    return dict(line.split(" ", 1) for line in result.splitlines() if line)


def get_changed(root, stage, overlay):
    old = package_versions(Path("/"))
    new = package_versions(root)
    paths = set()
    for name, version in new.items():
        if old.get(name) != version:
            files = subprocess.check_output(["chroot", str(root), "pkg", "query", "%Fp", name], text=True)
            paths.update(path.strip().lstrip("/") for path in files.splitlines() if path.startswith("/"))
    for path in stage.rglob("*"):
        relative = path.relative_to(stage).as_posix()
        if not relative.startswith(("usr/local/share/sddm/themes/", "usr/local/etc/xdg/autostart/x-vtpootb.desktop")):
            paths.add(relative)
    with tarfile.open(overlay) as archive:
        paths.update(str(Path(member.name)) for member in archive if member.name != ".")
    paths.add("var/db/pkg/local.sqlite")
    cache = root / "usr/local/share/quantum/live-pkg-db"
    if cache.is_dir():
        db = cache / "local.sqlite"
        if db.exists():
            shutil.copy2(root / "var/db/pkg/local.sqlite", db)
            paths.add(str(db.relative_to(root)))
    return {path for path in paths if path and path != "."}


def put_file(writer, root, name, source_path):
    info = writer.gettarinfo(str(source_path), arcname=name)
    if info is None:
        return
    relative = str(Path(name))
    eligible = (relative.startswith(("usr/local/", "compat/linux/"))
                and not relative.startswith(("usr/local/etc/", "usr/local/share/quantum/live-pkg-cache/", "usr/local/share/quantum/live-pkg-db/")))
    if info.isfile() and info.size >= 1024 and eligible and source_path.resolve() == source_path:
        with source_path.open("rb") as stream:
            info.pax_headers[REF] = hashlib.file_digest(stream, "sha256").hexdigest()
        info.pax_headers[LENGTH] = str(info.size)
        info.size = 0
        writer.addfile(info)
    elif info.isfile():
        with source_path.open("rb") as stream:
            writer.addfile(info, stream)
    else:
        writer.addfile(info)


def refresh(source, target, changed, seen, output, add_missing=False):
    count = 0
    with tarfile.open(source, "r|xz") as old, lzma.LZMAFile(output, "w", preset=1) as compressed:
        with tarfile.open(fileobj=compressed, mode="w|", format=tarfile.PAX_FORMAT) as writer:
            for entry in old:
                relative = str(Path(entry.name))
                seen.add(relative)
                path = target / relative
                if REF in entry.pax_headers and not (path.exists() or path.is_symlink()):
                    base = Path("/") / relative
                    if not base.is_file():
                        raise ValueError(f"Missing live reference: {relative}")
                    path.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(base, path)
                if relative in changed or REF in entry.pax_headers:
                    if path.exists() or path.is_symlink():
                        put_file(writer, target, entry.name, path)
                        count += 1
                else:
                    writer.addfile(entry, old.extractfile(entry) if entry.isfile() else None)
                    count += 1
                writer.members.clear()
                old.members.clear()
            if add_missing:
                remaining = set()
                for relative in changed - seen:
                    path = target / relative
                    if path.exists() or path.is_symlink():
                        remaining.add(relative)
                        remaining.update(parent.as_posix() for parent in Path(relative).parents
                                         if parent != Path(".") and parent.as_posix() not in seen)
                for relative in sorted(remaining, key=lambda x: (x.count("/"), x)):
                    path = target / relative
                    if path.exists() or path.is_symlink():
                        put_file(writer, target, "./" + relative, path)
                        count += 1
                        writer.members.clear()
    return count


def main():
    p = argparse.ArgumentParser()
    p.add_argument("target", type=Path)
    p.add_argument("stage", type=Path)
    p.add_argument("overlay", type=Path)
    p.add_argument("output", type=Path)
    a = p.parse_args()
    a.target = a.target.resolve()
    a.stage = a.stage.resolve()
    a.output.mkdir(parents=True, exist_ok=True)
    changed = get_changed(a.target, a.stage, a.overlay)
    seen = set()
    lines = Path("/usr/freebsd-dist/MANIFEST").read_text().splitlines()
    for name, add in (("quantum.txz", False), ("quantum-platform.txz", True)):
        out = a.output / name
        count = refresh(Path("/usr/freebsd-dist") / name, a.target, changed, seen, out, add)
        with out.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        for index, line in enumerate(lines):
            fields = line.split("\t")
            if fields[0] == name:
                fields[1:3] = [digest, str(count)]
                lines[index] = "\t".join(fields)
                break
        print("QBSD_DISTRIBUTION_READY", name, count, flush=True)
    (a.output / "MANIFEST").write_text("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
