#!/usr/bin/env python3
"""ds_latency.py - T56 test 0.7: record_start / record_stop latency from the journal.

Input: journal text (file or stdin) as from `journalctl -u apertar-core -o short-precise`,
plus an optional marks file with the client-side press and reply times.

WHAT THE JOURNAL CONTAINS (Core at pi/cinemate-port 01f170c): it logs NO command press,
NO reply, NO first-frame and NO last-frame line. So "press to first frame" and
"stop press to last frame" cannot be read from the journal. The lines this tool keys on:
  clip open  : "ApertarCore recording clip: <path> format=..."   CameraController.cpp:4392
  stop done  : "ApertarCore recording stats: enqueued=..."       CameraController.cpp:4518
               (printed only if any frame counter is non-zero), else
               "ApertarCore recording stop: synced to the medium in N ms"  CameraController.cpp:4806
  first frame (boot clock, info only): "ApertarCore audio sync: video_boot_us=N audio_boot_us=N ..."
               AudioRecordingSession.cpp:636 (only with audio on; not a wall-clock time)
Press and reply come from --marks, one line per event, times as HH:MM:SS.ffffff in the same
clock as the journal (take n = n-th "recording clip" line):
  1 start_press 12:00:00.100000
  1 start_reply 12:00:00.420000
  1 stop_press  12:00:30.000000
  1 stop_reply  12:00:30.350000
Table columns (seconds): start_press->clip_open, start_press->start_reply,
stop_press->stop_done, stop_press->stop_reply. Missing values print "-".
Standard library only.
"""
import argparse
import re
import statistics
import sys

LINE = re.compile(r"^(?P<mon>[A-Z][a-z]{2})\s+(?P<day>\d+)\s+(?P<h>\d\d):(?P<m>\d\d):(?P<s>\d\d(?:\.\d+)?)\s+\S+\s+[^:\s]*:\s(?P<msg>.*)$")
CLIP = "ApertarCore recording clip: "
STATS = "ApertarCore recording stats: "
SYNCED = "ApertarCore recording stop: synced to the medium"
AUDIO = re.compile(r"ApertarCore audio sync: video_boot_us=(\d+)")
EVENTS = ("start_press", "start_reply", "stop_press", "stop_reply")


def tod(h, m, s):
    return int(h) * 3600 + int(m) * 60 + float(s)


def parse_time(text):
    m = re.search(r"(\d\d):(\d\d):(\d\d(?:\.\d+)?)\s*$", text.strip())
    if not m:
        raise ValueError("bad time %r" % text)
    return tod(*m.groups())


def parse_journal(lines):
    """Return list of takes: dict(clip=tod, stop=tod|None, video_boot_us=int|None)."""
    takes = []
    cur = None
    for raw in lines:
        m = LINE.match(raw.rstrip("\n"))
        if not m:
            continue
        t = tod(m["h"], m["m"], m["s"])
        msg = m["msg"]
        if msg.startswith(CLIP):
            cur = {"clip": t, "stop": None, "video_boot_us": None}
            takes.append(cur)
        elif cur is not None and msg.startswith(STATS):
            cur["stop"] = t
        elif cur is not None and msg.startswith(SYNCED):
            if cur["stop"] is None:
                cur["stop"] = t
        elif cur is not None:
            a = AUDIO.search(msg)
            if a:
                cur["video_boot_us"] = int(a.group(1))
    return takes


def parse_marks(lines):
    marks = {}
    for raw in lines:
        raw = raw.strip()
        if not raw or raw.startswith("#"):
            continue
        parts = raw.split(None, 2)
        if len(parts) != 3 or parts[1] not in EVENTS:
            raise ValueError("bad marks line %r" % raw)
        marks.setdefault(int(parts[0]), {})[parts[1]] = parse_time(parts[2])
    return marks


def delta(a, b):
    if a is None or b is None:
        return None
    d = b - a
    if d < -43200:  # midnight wrap
        d += 86400
    return d


def build_rows(takes, marks):
    rows = []
    for i, t in enumerate(takes, 1):
        mk = marks.get(i, {})
        rows.append({
            "take": i,
            "start_clip": delta(mk.get("start_press"), t["clip"]),
            "start_reply": delta(mk.get("start_press"), mk.get("start_reply")),
            "stop_done": delta(mk.get("stop_press"), t["stop"]),
            "stop_reply": delta(mk.get("stop_press"), mk.get("stop_reply")),
            "video_boot_us": t["video_boot_us"],
        })
    return rows


COLS = [("start_clip", "start->clip"), ("start_reply", "start->reply"),
        ("stop_done", "stop->done"), ("stop_reply", "stop->reply")]


def fmt(v):
    return "-" if v is None else "%.3f" % v


def table(rows):
    out = ["take  " + "  ".join("%12s" % h for _, h in COLS) + "  video_boot_us"]
    for r in rows:
        out.append("%4d  " % r["take"] + "  ".join("%12s" % fmt(r[k]) for k, _ in COLS)
                   + "  %s" % ("-" if r["video_boot_us"] is None else r["video_boot_us"]))
    for name, fn in (("mean", statistics.fmean), ("min", min), ("max", max)):
        cells = []
        for k, _ in COLS:
            vals = [r[k] for r in rows if r[k] is not None]
            cells.append("%12s" % (fmt(fn(vals)) if vals else "-"))
        out.append("%4s  " % name + "  ".join(cells))
    out.append("(seconds; press->first frame and stop press->last frame are not in the journal)")
    return out


SAMPLE_JOURNAL = """\
Nov 10 12:00:00.200000 apertar apertar-core[812]: Registered camera imx585
Nov 10 12:00:00.640000 apertar apertar-core[812]: ApertarCore recording clip: /media/RAW/C0001 format=cdng compression=none
Nov 10 12:00:30.700000 apertar apertar-core[812]: ApertarCore audio sync: video_boot_us=123456789 audio_boot_us=123400000 trim_samples=0 pad_samples=0 output_samples=1 sample_rate=48000
Nov 10 12:00:30.900000 apertar apertar-core[812]: ApertarCore recording stats: enqueued=750 written=750 dropped_queue_full=0
Nov 10 12:01:00.100000 apertar apertar-core[812]: ApertarCore recording clip: /media/RAW/C0002 format=cdng compression=none
Nov 10 12:01:20.600000 apertar apertar-core[812]: ApertarCore recording stop: synced to the medium in 120 ms
"""
SAMPLE_MARKS = """\
1 start_press 12:00:00.100000
1 start_reply 12:00:00.420000
1 stop_press  12:00:30.000000
1 stop_reply  12:00:31.000000
2 start_press 12:01:00.000000
2 start_reply 12:01:00.300000
2 stop_press  12:01:20.000000
2 stop_reply  12:01:20.700000
"""


def self_test():
    takes = parse_journal(SAMPLE_JOURNAL.splitlines())
    assert len(takes) == 2
    assert takes[0]["video_boot_us"] == 123456789 and takes[1]["video_boot_us"] is None
    assert abs(takes[0]["stop"] - (12 * 3600 + 30.9)) < 1e-6
    assert abs(takes[1]["stop"] - (12 * 3600 + 60 + 20.6)) < 1e-6
    rows = build_rows(takes, parse_marks(SAMPLE_MARKS.splitlines()))
    print("\n".join(table(rows)))
    r1, r2 = rows
    assert abs(r1["start_clip"] - 0.54) < 1e-6 and abs(r1["start_reply"] - 0.32) < 1e-6
    assert abs(r1["stop_done"] - 0.9) < 1e-6 and abs(r1["stop_reply"] - 1.0) < 1e-6
    assert abs(r2["start_clip"] - 0.1) < 1e-6 and abs(r2["stop_done"] - 0.6) < 1e-6
    # no marks -> dashes, no crash
    assert build_rows(takes, {})[0]["start_clip"] is None
    # midnight wrap
    assert abs(delta(23 * 3600 + 3599.9, 0.1) - 0.2) < 1e-6
    print("self-test OK")


def main():
    ap = argparse.ArgumentParser(description="record_start/record_stop latency table from journal text + client marks.")
    ap.add_argument("journal", nargs="?", default="-", help="journal text file, or - for stdin (default)")
    ap.add_argument("--marks", help="file with 'take event HH:MM:SS.ffffff' lines (start_press, start_reply, stop_press, stop_reply)")
    ap.add_argument("--self-test", action="store_true", help="run on a built-in sample and exit")
    a = ap.parse_args()
    if a.self_test:
        self_test()
        return 0
    src = sys.stdin if a.journal == "-" else open(a.journal)
    takes = parse_journal(src.read().splitlines())
    marks = {}
    if a.marks:
        with open(a.marks) as fh:
            marks = parse_marks(fh.read().splitlines())
    print("\n".join(table(build_rows(takes, marks))))
    return 0


if __name__ == "__main__":
    sys.exit(main())
