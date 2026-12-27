#!/usr/bin/env python3
"""Use exported KDE CMake targets and native prefix paths."""
import re
from pathlib import Path
import sys

source = Path(sys.argv[1]) / "vistathemeplasma-Plasma-6.8"
for file in (source / "plasma/plasmoids/src").rglob("CMakeLists.txt"):
    old = file.read_text()
    text = old.replace("/usr/include/", "${CMAKE_INSTALL_PREFIX}/include/")
    text = re.sub(r"(?m)^(\s+)Plasma(Quick)?(\s*)$", r"\1Plasma::Plasma\2\3", text)
    text = re.sub(r"(?m)^(\s+)notificationmanager(\s*)$", r"\1PW::LibNotificationManager\2", text)
    if text != old:
        file.write_text(text)
