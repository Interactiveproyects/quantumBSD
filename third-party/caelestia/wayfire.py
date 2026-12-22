#!/usr/local/bin/python3.12
"""Read the running Wayfire compositor's native IPC state."""
import json
import os
import socket
import struct
import sys

MAX_REPLY = 8 * 1024 * 1024


def read(sock, size):
    data = bytearray()
    while len(data) < size:
        block = sock.recv(size - len(data))
        if not block:
            raise EOFError("Wayfire closed its IPC socket")
        data.extend(block)
    return data


def request(sock, method, data=None):
    message = json.dumps({"method": method, "data": data or {}}).encode()
    sock.sendall(struct.pack("=I", len(message)) + message)
    size = struct.unpack("=I", read(sock, 4))[0]
    if size > MAX_REPLY:
        raise ValueError("Wayfire IPC response is too large")
    reply = json.loads(read(sock, size))
    if isinstance(reply, dict) and reply.get("error"):
        raise RuntimeError(reply["error"])
    return reply


def snapshot(sock):
    outputs = request(sock, "window-rules/list-outputs")
    views = request(sock, "window-rules/list-views")
    focused = request(sock, "window-rules/get-focused-output")
    keyboard = request(sock, "wayfire/get-keyboard-state")
    return {"outputs": outputs, "views": [v for v in views if v.get("mapped") and v.get("role") == "toplevel"], "focused": focused.get("info", focused), "keyboard": keyboard}


def main():
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
        sock.settimeout(2)
        sock.connect(os.environ["WAYFIRE_SOCKET"])
        if len(sys.argv) == 1 or sys.argv[1] == "snapshot":
            print(json.dumps(snapshot(sock)))
        elif sys.argv[1] == "close":
            request(sock, "window-rules/close-view", {"id": int(sys.argv[2])})
        elif sys.argv[1] == "focus":
            request(sock, "window-rules/focus-view", {"id": int(sys.argv[2])})
        elif sys.argv[1] == "pin":
            request(sock, "window-rules/configure-view", {"id": int(sys.argv[2]), "sticky": sys.argv[3] == "true"})
        elif sys.argv[1] == "tile":
            request(sock, "window-rules/configure-view", {"id": int(sys.argv[2]), "tiled-edges": int(sys.argv[3])})
        elif sys.argv[1] == "move":
            request(sock, "vswitch/send-view", {"view-id": int(sys.argv[2]), "x": int(sys.argv[3]), "y": int(sys.argv[4])})
        elif sys.argv[1] == "workspace":
            request(sock, "vswitch/set-workspace", {"output-id": int(sys.argv[2]), "x": int(sys.argv[3]), "y": int(sys.argv[4])})


if __name__ == "__main__":
    main()
