#!/usr/bin/env python3
"""spectrum.py: live spectrum of what's playing, for the island's music tab.

Records the default output's monitor (what you hear, not the microphone) with parec, and serves
band levels on 127.0.0.1 for the island to poll:  GET /bands  ->  "0.12,0.48,..." (0..1 each).
Started by `island-helper.py spectrum`; quits by itself a few seconds after the island stops asking,
so nothing keeps running while the music tab is closed. No numpy needed: a small radix-2 FFT.
"""
import cmath
import http.server
import math
import os
import socketserver
import struct
import subprocess
import sys
import threading
import time

RATE = 22050
N = 1024                 # FFT size (~46 ms)
BANDS = 24
IDLE_EXIT = 5.0          # seconds without a request
RUN = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "cb-island-spectrum.port")

ring = [0.0] * N
lock = threading.Lock()
last_request = time.time()
levels = [0.0] * BANDS
last_calc = 0.0

# Hann window and log-spaced band edges (40 Hz .. 11 kHz), as FFT bin ranges.
WIN = [0.5 - 0.5 * math.cos(2 * math.pi * i / (N - 1)) for i in range(N)]
EDGES = [40 * (11000 / 40) ** (i / BANDS) for i in range(BANDS + 1)]
BINS = []
for i in range(BANDS):
    a = max(1, int(EDGES[i] * N / RATE))
    b = max(a + 1, int(EDGES[i + 1] * N / RATE))
    BINS.append((a, b))
REV = [int(format(i, "010b")[::-1], 2) for i in range(N)]
TW = [cmath.exp(-2j * math.pi * k / N) for k in range(N // 2)]


def fft(x):
    a = [complex(x[REV[i]]) for i in range(N)]
    size = 2
    while size <= N:
        half, step = size // 2, N // size
        for start in range(0, N, size):
            for k in range(half):
                t = TW[k * step] * a[start + k + half]
                u = a[start + k]
                a[start + k] = u + t
                a[start + k + half] = u - t
        size *= 2
    return a


def calc():
    global last_calc
    now = time.time()
    if now - last_calc < 0.03:
        return levels
    last_calc = now
    with lock:
        x = [ring[i] * WIN[i] for i in range(N)]
    spec = fft(x)
    for i, (a, b) in enumerate(BINS):
        m = max(abs(spec[k]) for k in range(a, min(b, N // 2)))
        db = 20 * math.log10(m / (N / 4) + 1e-9)
        v = max(0.0, min(1.0, (db + 62) / 52))
        # fast rise, slower fall
        levels[i] = v if v > levels[i] else levels[i] * 0.72 + v * 0.28
    return levels


def reader():
    p = subprocess.Popen(["parec", "-d", "@DEFAULT_MONITOR@", "--raw", "--format=s16le", f"--rate={RATE}",
                          "--channels=1", "--latency-msec=25", "--client-name=CB Island",
                          "--stream-name=Music spectrum"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    chunk = 512
    try:
        while True:
            data = p.stdout.read(chunk * 2)
            if not data:
                break
            vals = struct.unpack("<%dh" % (len(data) // 2), data)
            with lock:
                del ring[:len(vals)]
                ring.extend(v / 32768.0 for v in vals)
            if time.time() - last_request > IDLE_EXIT:
                break
    finally:
        p.kill()
        try:
            os.remove(RUN)
        except OSError:
            pass
        os._exit(0)


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        global last_request
        last_request = time.time()
        body = ",".join("%.3f" % v for v in calc()).encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *a):
        pass


def main():
    srv = socketserver.ThreadingTCPServer(("127.0.0.1", 0), Handler)
    srv.daemon_threads = True
    with open(RUN, "w") as f:
        f.write(str(srv.server_address[1]))
    threading.Thread(target=reader, daemon=True).start()

    def watchdog():
        while time.time() - last_request < IDLE_EXIT:
            time.sleep(1)
        try:
            os.remove(RUN)
        except OSError:
            pass
        os._exit(0)
    threading.Thread(target=watchdog, daemon=True).start()
    srv.serve_forever()


if __name__ == "__main__":
    main()
