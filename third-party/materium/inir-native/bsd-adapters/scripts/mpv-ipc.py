"""Send one JSON request to the user's local mpv socket."""
import json
import socket
import sys

def main():
    if len(sys.argv) != 3:
        return 2
    request = json.loads(sys.argv[2])
    request["request_id"] = 1
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
            connection.settimeout(2)
            connection.connect(sys.argv[1])
            connection.sendall((json.dumps(request) + "\n").encode())
            with connection.makefile("rb") as stream:
                for line in stream:
                    reply = json.loads(line)
                    if reply.get("request_id") == 1:
                        print(json.dumps(reply), flush=True)
                        return 0
    except (OSError, ValueError):
        return 1
    return 1

if __name__ == "__main__":
    raise SystemExit(main())
