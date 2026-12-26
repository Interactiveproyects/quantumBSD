#!/usr/bin/env python3
"""Build the original Caelestia QML/C++ shell for QuantumBSD's FreeBSD desktop."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile
import urllib.request

HERE = Path(__file__).resolve().parent
SOURCES = {
    "source": ("caelestia-dots/shell", "392906cbcc7a6c8397f81af1140fb23020f964d7",
               "78f0c277ab424a646c28cf64fb05497bfaf24edce1981f62b2aff2ff3b2948df"),
    "lib": ("caelestia-dots/lib", "4b30efa6a40e8e3268d3980a992ffa9aae1a880e",
            "dd74a6389bcc9ce66b721f2f36324fbd53277b91eb8cad12b01a95aa9947d5eb"),
    "m3shapes": ("soramanew/m3shapes", "32ad9ce328bb77ed349b40a3be10ee9ea610b8ab",
                 "484e4ee71efe12f0b486532c4352b361b3fcda70ec3b260483d7cd6ef9f3778f"),
    "m3colours": ("soramanew/m3colours", "f38b9185357d22bd1b63e7dd14c0c044c268c4cd",
                  "30268a9119113e446a7bc0790d6c15fba934bb4129838539a06db778f72fa819"),
    "cava": ("karlstav/cava", "refs/tags/0.10.6",
             "b1ce6653659a138cbaebf0ef2643a1569525559c597162e90bf9304ac8781398"),
}
RUNTIME_LIBRARIES = (
    "libaubio.so.5", "libqalculate.so.23", "libtomlplusplus.so.3",
    "libfftw3.so.3", "libgmp.so.10", "libmpfr.so.6",
)


def fetch(work, name, cache):
    repository, revision, checksum = SOURCES[name]
    archive = work / (name + ".tar.gz")
    if cache:
        shutil.copyfile(cache / ("shell.tar.gz" if name == "source" else name + ".tar.gz"), archive)
    else:
        url = f"https://codeload.github.com/{repository}/tar.gz/{revision}"
        with urllib.request.urlopen(url, timeout=180) as response, archive.open("wb") as stream:
            shutil.copyfileobj(response, stream)
    with archive.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != checksum:
            raise ValueError(f"Invalid source checksum: {name}")
    target = work / name
    target.mkdir()
    with tarfile.open(archive) as source:
        for element in source:
            relative = element.name.split("/", 1)
            if len(relative) != 2 or not element.isfile():
                continue
            filename = target / relative[1]
            if not filename.resolve().is_relative_to(target.resolve()):
                raise ValueError(f"Invalid source path: {element.name}")
            filename.parent.mkdir(parents=True, exist_ok=True)
            with source.extractfile(element) as inp, filename.open("wb") as out:
                shutil.copyfileobj(inp, out)
            filename.chmod(0o755 if element.mode & 0o111 else 0o644)


def patch(work, name):
    subprocess.run(["patch", "-p1", "-i", str(HERE / name)], cwd=work, check=True)


def build(work):
    prefix = work / "prefix"
    env = dict(os.environ, CMAKE_PREFIX_PATH=f"{prefix}:/usr/local",
               LD_LIBRARY_PATH=str(prefix / "lib"),
               PKG_CONFIG_PATH=f"{prefix}/libdata/pkgconfig:/usr/local/libdata/pkgconfig")
    jobs = str(min(4, os.cpu_count() or 2))
    for name, args in (
        ("lib", ["-DVERSION=0.1.0", f"-DGIT_REVISION={SOURCES['lib'][1]}",
                 "-DBUILD_TESTING=OFF", f"-DFETCHCONTENT_SOURCE_DIR_M3COLOURS={work / 'm3colours'}"]),
        ("m3shapes", ["-DINSTALL_QMLDIR=lib/qt6/qml"]),
        ("source", ["-DVERSION=2.6.0", f"-DGIT_REVISION={SOURCES['source'][1]}",
                    "-DENABLE_MODULES=plugin"]),
    ):
        if name == "source":
            (prefix / "include/cava").mkdir(parents=True, exist_ok=True)
            (prefix / "libdata/pkgconfig").mkdir(parents=True, exist_ok=True)
            subprocess.run(["cc", "-O2", "-fPIC", "-shared", "-I/usr/local/include",
                            str(work / "cava/cavacore.c"), "-L/usr/local/lib", "-lfftw3", "-lm",
                            "-o", str(prefix / "lib/libcava.so")], check=True)
            shutil.copy2(work / "cava/cavacore.h", prefix / "include/cava")
            (prefix / "libdata/pkgconfig/libcava.pc").write_text(
                f"Name: libcava\nDescription: CAVA audio spectrum processor\nVersion: 0.10.6\n"
                f"Libs: -L{prefix}/lib -lcava\nCflags: -I{prefix}/include\n")
        output = work / (name + "-build")
        subprocess.run(["cmake", "-S", str(work / name), "-B", str(output), "-G", "Ninja",
                        "-DCMAKE_BUILD_TYPE=Release", f"-DCMAKE_INSTALL_PREFIX={prefix}",
                        "-DDISTRIBUTOR=QuantumBSD", *args], env=env, check=True)
        subprocess.run(["cmake", "--build", str(output), "-j", jobs], env=env, check=True)
        subprocess.run(["cmake", "--install", str(output)], env=env, check=True)
    return prefix


def stage(root, work, prefix):
    runtime = root / "runtime"
    runtime.mkdir(parents=True, exist_ok=True)
    for directory in ("assets", "components", "daemons", "modules", "services", "utils"):
        shutil.copytree(work / "source" / directory, runtime / directory, dirs_exist_ok=True)
    for filename in ("shell.qml", "LICENSE"):
        shutil.copy2(work / "source" / filename, runtime / filename)
    content = runtime / "modules/drawers/ContentWindow.qml"
    original = content.read_text()
    marker = "    id: root\n"
    if marker not in original:
        raise ValueError("Caelestia ContentWindow changed")
    content.write_text(original.replace(marker, marker + """
    FrameAnimation {
        id: firstFrame
        running: true
        onTriggered: {
            firstFrame.running = false;
            console.info("QBSD_CAELESTIA_ORIGINAL_READY");
        }
    }
""", 1))
    shutil.copy2(HERE / "quantum.qml", runtime / "quantum.qml")
    shutil.copy2(HERE / "Hypr.qml", runtime / "services/Hypr.qml")
    adapters = runtime / "bsd-adapters"
    adapters.mkdir(exist_ok=True)
    for filename in ("wayfire.py", "nmcli"):
        shutil.copy2(HERE / filename, adapters / filename)
    (adapters / "nmcli").chmod(0o755)

    libraries = root / "lib"
    libraries.mkdir(exist_ok=True)
    # Resolve installed library symlinks so the live repair manifest can hash them.
    for library in ("libcaelestia.so.0", "libcava.so"):
        shutil.copy2(prefix / "lib" / library, libraries / library, follow_symlinks=True)
    shutil.copytree(prefix / "lib/qt6/qml/Caelestia", libraries / "qml/Caelestia", dirs_exist_ok=True)
    shapes = prefix / "lib/qt6/qml/M3Shapes"
    if not shapes.exists():
        shapes = prefix / "usr/lib/qt6/qml/M3Shapes"
    shutil.copytree(shapes, libraries / "qml/M3Shapes", dirs_exist_ok=True)
    for library in RUNTIME_LIBRARIES:
        source = prefix / "lib/extra" / library
        if not source.exists():
            source = Path("/usr/local/lib") / library
        shutil.copy2(source, libraries / library, follow_symlinks=True)
    shutil.copy2(HERE / "NOTICE.md", root / "NOTICE.md")
    for name in SOURCES:
        licenses = list((work / name).glob("LICENSE*"))
        for license in licenses:
            shutil.copy2(license, root / f"{name}-{license.name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("--cache", type=Path)
    parser.add_argument("--native-prefix", type=Path)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as directory:
        work = Path(directory)
        for name in SOURCES:
            fetch(work, name, args.cache)
        patch(work, "library.patch")
        patch(work, "plugin.patch")
        patch(work, "qml.patch")
        stage(args.root, work, args.native_prefix or build(work))


if __name__ == "__main__":
    main()
