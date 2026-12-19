#!/usr/bin/env python3
"""Prepare the X11-only companion from the pinned QuantumBSD 0.11.0 package.

For subsequent Wayfire releases apply pixman-x11.patch to the upstream source
and use the rebuilt executable instead. Never patch an unrecognized binary.
"""
import argparse
import hashlib
from pathlib import Path

ORIGINAL = "6d3b1abf3e3449b3262b1d174fb1fb2969d49c72fa70f21bb244696583b05751"
COMPAT = "ad64e13f7922cd49cba30c5dab00e98b3cfd1344021bcb5ef459e41b28ccfe81"
OFFSET = 0x1516F5


def prepare(original, destination):
    binary = original.read_bytes()
    if hashlib.sha256(binary).hexdigest() != ORIGINAL:
        raise ValueError("Unknown Wayfire package; rebuild from the upstream source patch")
    # main: js <DRM error>. In the X11/Pixman-only companion, allow the
    # renderer and allocator to probe their supported shared-memory path.
    if binary[OFFSET:OFFSET + 6] != bytes.fromhex("0f 88 90 00 00 00"):
        raise ValueError("Unexpected executable instruction")
    patched = binary[:OFFSET] + bytes.fromhex("90 90 90 90 90 90") + binary[OFFSET + 6:]
    if hashlib.sha256(patched).hexdigest() != COMPAT:
        raise ValueError("Unexpected compatibility executable hash")
    with destination.open("xb") as stream:
        stream.write(patched)
    destination.chmod(0o755)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    prepare(args.original, args.destination)
