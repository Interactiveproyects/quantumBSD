"""Emit frequency bands from the active output monitor, while music plays."""
import array
import cmath
import json
import math
import shutil
import signal
import subprocess

SIZE = 1024
RATE = 16000
BANDS = 32
WINDOW = [0.5 - 0.5 * math.cos(2 * math.pi * i / (SIZE - 1)) for i in range(SIZE)]
EDGES = [max(1, round(2 * (SIZE / 4) ** (i / BANDS))) for i in range(BANDS + 1)]
REVERSE = [int(f"{i:010b}"[::-1], 2) for i in range(SIZE)]
TWIDDLES = [cmath.exp(-2j * math.pi * i / SIZE) for i in range(SIZE // 2)]


def spectrum(samples):
    values = [complex(samples[i] * WINDOW[i] / 32768) for i in REVERSE]
    width = 2
    while width <= SIZE:
        half = width // 2
        for start in range(0, SIZE, width):
            for i in range(half):
                left = start + i
                right = left + half
                product = values[right] * TWIDDLES[i * (SIZE // width)]
                values[right] = values[left] - product
                values[left] += product
        width *= 2
    return [round(min(1, math.sqrt(max(abs(v) for v in values[a:max(a + 1, b)]) / (SIZE / 4))), 3)
            for a, b in zip(EDGES, EDGES[1:])]


def main():
    if not shutil.which("pactl") or not shutil.which("parec"):
        return
    try:
        sink = subprocess.check_output(["pactl", "get-default-sink"], text=True, timeout=3).strip()
        if not sink:
            return
    except (OSError, subprocess.SubprocessError):
        return
    with subprocess.Popen(["parec", "--raw", "--format=s16le", "--rate=16000",
                           "--channels=1", "--device=" + sink + ".monitor"],
                          stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) as capture:
        def stop(*_):
            capture.terminate()
        signal.signal(signal.SIGTERM, stop)
        signal.signal(signal.SIGINT, stop)
        try:
            while data := capture.stdout.read(SIZE * 2):
                if len(data) != SIZE * 2:
                    break
                print(json.dumps(spectrum(array.array("h", data))), flush=True)
        finally:
            capture.terminate()
            capture.wait(timeout=3)


if __name__ == "__main__":
    main()
