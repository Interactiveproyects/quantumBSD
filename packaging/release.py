#!/usr/bin/env python3
"""Publish the tested native desktop package to the existing signed channel."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

SOURCE_URL = "https://github.com/Interactiveproyects/quantumBSD.git"
CATALOG_URL = "git@github.com:Interactiveproyects/quantumbsd-updates.git"
HOST_KEY = "github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl\n"
PACKAGE = re.compile(r"quantum-game-bar-(\d+)\.pkg")
STATE = "published-source.json"


def git(directory, *args, env=None):
    return subprocess.check_output(["git", "-C", str(directory), *args], text=True, env=env).strip()


def source_fingerprint(source):
    hashes = (git(source, "rev-parse", "HEAD:components"),
              git(source, "rev-parse", "HEAD:packaging/build.py"),
              git(source, "rev-parse", "HEAD:live/usr/local/bin/quantum-center"),
              git(source, "rev-parse", "HEAD:live/usr/local/bin/quantum-displays"),
              git(source, "rev-parse", "HEAD:client"),
              git(source, "rev-parse", "HEAD:install-channel.sh"),
              git(source, "rev-parse", "HEAD:third-party/materium/inir-native"),
              git(source, "rev-parse", "HEAD:third-party/serpantinum"),
              git(source, "rev-parse", "HEAD:third-party/caelestia"))
    return hashlib.sha256("\n".join(hashes).encode()).hexdigest()


def next_version(catalog):
    versions = [int(match.group(1)) for entry in (catalog / "repository").iterdir()
                if (match := PACKAGE.fullmatch(entry.name))]
    return max([6, *versions]) + 1


def plan(source, catalog):
    marker = catalog / STATE
    previous = json.loads(marker.read_text()) if marker.is_file() else {}
    if previous.get("fingerprint") == source_fingerprint(source):
        print("publish=false")
        return
    print("publish=true")
    print(f"version={next_version(catalog)}")


def publish(source, catalog, built, version):
    current = git(source, "rev-parse", "HEAD")
    latest = git(source, "ls-remote", SOURCE_URL, "refs/heads/main").split()[0]
    if current != latest:
        print("Hay una versión más reciente de las fuentes. Se publicará en la siguiente ejecución.")
        return
    if version != next_version(catalog):
        raise RuntimeError("La versión debe suceder a la del catálogo descargado.")
    package = f"quantum-game-bar-{version}.pkg"
    for name in (package, "meta.conf", "packagesite.pkg", "data.pkg"):
        if not (built / name).is_file():
            raise RuntimeError(f"Falta el archivo verificado {name}.")
    output = catalog / "repository"
    for file in output.iterdir():
        if PACKAGE.fullmatch(file.name):
            file.unlink()
    for file in built.iterdir():
        if file.is_file():
            shutil.copy2(file, output / file.name)
    (catalog / STATE).write_text(json.dumps({
        "commit": current, "fingerprint": source_fingerprint(source),
        "version": version,
    }, indent=2) + "\n")
    git(catalog, "config", "user.name", "QuantumBSD Release")
    git(catalog, "config", "user.email", "quantumbsd@users.noreply.github.com")
    for name in ("update-system", "updates", "QuantumDesktop.conf"):
        shutil.copy2(source / "client" / name, catalog / "client" / name)
    shutil.copy2(source / "install-channel.sh", catalog / "install-channel.sh")
    git(catalog, "add", "--", "repository", STATE, "client", "install-channel.sh")
    git(catalog, "commit", "-m", f"QuantumBSD desktop {version} ({current[:12]})")
    key = os.environ["DEPLOY_KEY"]
    if not key:
        raise RuntimeError("Falta la clave de publicación del catálogo.")
    with tempfile.TemporaryDirectory(prefix="qbsd-publish-") as directory:
        key_file = Path(directory) / "deploy"
        key_file.write_text(key.rstrip() + "\n")
        key_file.chmod(0o600)
        known_hosts = Path(directory) / "known_hosts"
        known_hosts.write_text(HOST_KEY)
        env = dict(os.environ)
        env.pop("DEPLOY_KEY", None)
        env["GIT_SSH_COMMAND"] = (
            f"ssh -i {key_file} -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes "
            f"-o UserKnownHostsFile={known_hosts}"
        )
        git(catalog, "push", CATALOG_URL, "HEAD:refs/heads/main", env=env)
    print(f"QuantumBSD {version} publicado desde {current}.")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=("plan", "publish"))
    parser.add_argument("catalog", type=Path)
    parser.add_argument("built", type=Path, nargs="?")
    parser.add_argument("version", type=int, nargs="?")
    args = parser.parse_args()
    source = Path(__file__).resolve().parent.parent
    if args.action == "plan":
        plan(source, args.catalog)
    else:
        if args.built is None or args.version is None:
            parser.error("publish requiere directorio de paquetes y versión")
        publish(source, args.catalog, args.built, args.version)


if __name__ == "__main__":
    main()
