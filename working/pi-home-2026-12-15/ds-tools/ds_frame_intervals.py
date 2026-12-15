#!/usr/bin/env python3
"""ds_frame_intervals.py - T56 test 0.2: log preview_frame timestamp_us from Core's socket.

Read-only: connects to the Core control socket and only reads. It sends NOTHING.
Core broadcasts `preview_frame` to every connected client (no subscribe needed;
CC ApertarCoreApp.cpp:14965 via ControlServer::broadcast, ControlServer.cpp:175).
`preview_buffer` events (which carry file descriptors) and all other events are ignored.

Event shape (ApertarCoreApp.cpp:14965-14968):
  {"event":"preview_frame","slot":N,"frame_id":N,"timestamp_us":N}

Standard library only. Run:  python3 ds_frame_intervals.py --seconds 60 --out f25.csv
"""
import argparse
import csv
import json
import os
import signal
import socket
import statistics
import sys
import tempfile
import threading
import time

DEFAULT_SOCKET = "/tmp/apertar-core.sock"


def read_frames(sock, seconds, stop_flag):
    """Read newline-delimited JSON from sock; return list of (frame_id, slot, timestamp_us)."""
    frames = []
    buf = b""
    deadline = None if seconds is None else time.monotonic() + seconds
    sock.settimeout(0.25)
    while not stop_flag["stop"]:
        if deadline is not None and time.monotonic() >= deadline:
            break
        try:
            chunk = sock.recv(65536)
        except socket.timeout:
            continue
        if not chunk:
            break
        buf += chunk
        while b"\n" in buf:
            line, buf = buf.split(b"\n", 1)
            line = line.strip()
            if not line:
                continue
            try:
                ev = json.loads(line.decode("utf-8", "replace"))
            except ValueError:
                continue
            if not isinstance(ev, dict) or ev.get("event") != "preview_frame":
                continue
            if "timestamp_us" not in ev:
                continue
            frames.append((ev.get("frame_id", ""), ev.get("slot", ""), int(ev["timestamp_us"])))
    return frames


def intervals(frames):
    return [frames[i][2] - frames[i - 1][2] for i in range(1, len(frames))]


def summarize(frames, outlier_us):
    """Return (lines, stats dict)."""
    iv = intervals(frames)
    out = ["frames: %d" % len(frames)]
    if not iv:
        out.append("not enough frames for an interval")
        return out, {"n": len(frames)}
    mean = statistics.fmean(iv)
    sd = statistics.pstdev(iv) if len(iv) > 1 else 0.0
    out.append("intervals: %d" % len(iv))
    out.append("mean interval: %.3f us" % mean)
    out.append("sigma (population): %.3f us" % sd)
    out.append("min: %d us   max: %d us" % (min(iv), max(iv)))
    outl = [(i + 1, frames[i + 1][2], v) for i, v in enumerate(iv) if abs(v - mean) > outlier_us]
    out.append("outliers (|interval - mean| > %g us): %d" % (outlier_us, len(outl)))
    for idx, ts, v in outl:
        out.append("  index %d  timestamp_us %d  interval %d us  (%+.1f us from mean)" % (idx, ts, v, v - mean))
    return out, {"n": len(frames), "mean": mean, "sigma": sd, "min": min(iv), "max": max(iv),
                 "outliers": [o[0] for o in outl]}


def write_csv(path, frames):
    with open(path, "w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["index", "frame_id", "slot", "timestamp_us", "interval_us"])
        prev = None
        for i, (fid, slot, ts) in enumerate(frames):
            w.writerow([i, fid, slot, ts, "" if prev is None else ts - prev])
            prev = ts


def self_test():
    d = tempfile.mkdtemp(prefix="dsfi")
    path = os.path.join(d, "s.sock")
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(path)
    srv.listen(1)
    ts = [1000000]
    for i in range(1, 11):
        ts.append(ts[-1] + 40000)
    ts[6] += 1500  # one late frame -> intervals 6 (+1500) and 7 (-1500)
    received = []

    def serve():
        c, _ = srv.accept()
        c.settimeout(0.3)
        try:
            received.append(c.recv(1024))  # must stay empty: the tool sends nothing
        except socket.timeout:
            pass
        c.sendall(b'{"event":"preview_buffer","slot":0,"frame_id":0,"timestamp_us":1}\n')
        c.sendall(b'{"ok":true,"id":"x"}\n')
        for i, t in enumerate(ts):
            msg = '{"event":"preview_frame","slot":%d,"frame_id":%d,"timestamp_us":%d}\n' % (i % 4, 100 + i, t)
            c.sendall(msg.encode())
            if i == 3:
                c.sendall(b'{"event":"recording","active":false}\n')
        time.sleep(0.2)
        c.close()

    th = threading.Thread(target=serve)
    th.start()
    cl = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    cl.connect(path)
    frames = read_frames(cl, 5, {"stop": False})
    th.join()
    cl.close()
    srv.close()
    assert received == [] or received == [b""], "tool must send nothing, got %r" % received
    assert len(frames) == 11, len(frames)
    assert frames[0] == (100, 0, 1000000)
    lines, st = summarize(frames, 1000)
    print("\n".join(lines))
    assert st["n"] == 11 and st["min"] == 38500 and st["max"] == 41500
    assert abs(st["mean"] - 40000.0) < 1e-9
    assert st["outliers"] == [6, 7], st["outliers"]
    outp = os.path.join(d, "o.csv")
    write_csv(outp, frames)
    rows = list(csv.reader(open(outp)))
    assert rows[0] == ["index", "frame_id", "slot", "timestamp_us", "interval_us"]
    assert len(rows) == 12 and rows[1][4] == "" and rows[2][4] == "40000"
    print("self-test OK")


def main():
    ap = argparse.ArgumentParser(description="Log Core preview_frame timestamp_us (read-only, sends nothing).")
    ap.add_argument("--socket", default=DEFAULT_SOCKET, help="Core control socket (default %(default)s)")
    ap.add_argument("--seconds", type=float, default=None, help="run this long (default: until Ctrl-C)")
    ap.add_argument("--out", default="frame_intervals.csv", help="CSV output (default %(default)s)")
    ap.add_argument("--outlier-us", type=float, default=1000.0,
                    help="report intervals this far from the mean (default %(default)s us)")
    ap.add_argument("--self-test", action="store_true", help="run on built-in synthetic events and exit")
    a = ap.parse_args()
    if a.self_test:
        self_test()
        return 0
    stop = {"stop": False}
    signal.signal(signal.SIGINT, lambda *_: stop.__setitem__("stop", True))
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect(a.socket)
    frames = read_frames(s, a.seconds, stop)
    s.close()
    write_csv(a.out, frames)
    print("wrote %s" % a.out)
    lines, _ = summarize(frames, a.outlier_us)
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    sys.exit(main())
