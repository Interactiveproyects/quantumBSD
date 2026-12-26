#!/usr/bin/env python3
"""Refresh the platform distribution and its installer MANIFEST from an overlay."""
import argparse
import hashlib
import io
from pathlib import Path
import tarfile

REFERENCE = "quantumbsd.content.sha256"
LENGTH = "quantumbsd.content.size"
SHARED_MEDIA = (
    "usr/local/share/quantum/animations/",
    "usr/local/share/quantum/ai/",
    "usr/local/share/backgrounds/quantum/animados/",
)


def update_archive(source, overlay, destination, add_missing=True):
    pending = {
        path.relative_to(overlay).as_posix(): path
        for path in overlay.rglob("*") if path.is_file()
    }
    directories = {
        path.relative_to(overlay).as_posix(): path
        for path in overlay.rglob("*") if path.is_dir()
    }
    count = 0
    with tarfile.open(source, "r:xz") as old, tarfile.open(
        destination, "x:xz", format=tarfile.PAX_FORMAT, preset=1
    ) as new:
        for entry in old:
            relative = str(Path(entry.name))
            if entry.isdir():
                directories.pop(relative, None)
            path = pending.pop(relative, None)
            count += 1
            if path is None:
                new.addfile(entry, old.extractfile(entry) if entry.isfile() else None)
                continue
            data = path.read_bytes()
            entry.pax_headers.pop("size", None)
            if REFERENCE in entry.pax_headers:
                entry.pax_headers[REFERENCE] = hashlib.sha256(data).hexdigest()
                entry.pax_headers[LENGTH] = str(len(data))
                entry.size = 0
                new.addfile(entry)
            else:
                entry.size = len(data)
                new.addfile(entry, io.BytesIO(data))

        if not add_missing:
            return count

        # Explicit directory modes are essential because the installer uses umask 077.
        for relative, path in sorted(
            directories.items(), key=lambda item: (item[0].count("/"), item[0])
        ):
            entry = tarfile.TarInfo("./" + relative)
            entry.type = tarfile.DIRTYPE
            entry.mode = path.stat().st_mode & 0o777
            entry.uid = entry.gid = 0
            entry.uname = "root"
            entry.gname = "wheel"
            new.addfile(entry)
            count += 1

        for relative, path in sorted(pending.items()):
            data = path.read_bytes()
            entry = tarfile.TarInfo("./" + relative)
            entry.size = len(data)
            entry.mode = path.stat().st_mode & 0o777
            entry.uid = entry.gid = 0
            entry.uname = "root"
            entry.gname = "wheel"
            if relative.startswith(SHARED_MEDIA) and len(data) > 1024:
                entry.pax_headers[REFERENCE] = hashlib.sha256(data).hexdigest()
                entry.pax_headers[LENGTH] = str(len(data))
                entry.size = 0
                new.addfile(entry)
            else:
                new.addfile(entry, io.BytesIO(data))
            count += 1
    return count


def update_manifest(manifest, new_manifest, archive, count, distribution="quantum-platform.txz"):
    with archive.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    lines = manifest.read_text().splitlines()
    for index, line in enumerate(lines):
        if line.startswith(distribution + "\t"):
            fields = line.split("\t")
            fields[1:3] = [digest, str(count)]
            lines[index] = "\t".join(fields)
            break
    else:
        raise ValueError(f"{distribution} is missing from MANIFEST")
    new_manifest.write_text("\n".join(lines) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("source", "overlay", "destination", "manifest", "new_manifest"):
        parser.add_argument(name, type=Path)
    parser.add_argument("--distribution", default="quantum-platform.txz")
    parser.add_argument("--existing-only", action="store_true")
    args = parser.parse_args()
    count = update_archive(args.source, args.overlay, args.destination, not args.existing_only)
    update_manifest(args.manifest, args.new_manifest, args.destination, count, args.distribution)
