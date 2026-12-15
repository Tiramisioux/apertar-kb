#!/usr/bin/env python3
"""ds_step_frames.py - T56 test 0.4: frames until the interval moves after a set_fps step.

Offline analysis only; sends nothing. Reads the CSV from ds_frame_intervals.py
(columns index,frame_id,slot,timestamp_us,interval_us) and the time of the step:
  --step-at-us   the kernel-clock timestamp_us right after set_fps was sent, or
  --step-index   the CSV index of the first frame counted as "after the step".

Frame #1 after the step is the first frame at/after the step. Pre-step intervals are
those ending on frames before it (optionally only the last --window of them): mean m0, sigma s0.
Threshold = max(k * s0, --threshold-us). The first post-step interval whose distance from m0
exceeds the threshold (in the direction of --new-period-us if given, else either) gives
"moved at frame #N": N frames after the step counting that frame.
New mean = mean of the intervals from that frame to the end of the log.
Standard library only.
"""
import argparse
import csv
import statistics
import sys


def load(path):
    ts = []
    with open(path, newline="") as fh:
        for r in csv.DictReader(fh):
            ts.append(int(r["timestamp_us"]))
    return ts


def analyse(ts, step_at_us=None, step_index=None, k=4.0, threshold_us=0.5, window=None, new_period_us=None):
    if (step_at_us is None) == (step_index is None):
        raise ValueError("give exactly one of step_at_us / step_index")
    if step_index is None:
        step_index = next((i for i, t in enumerate(ts) if t >= step_at_us), None)
        if step_index is None:
            raise ValueError("no frame at or after step_at_us")
    if step_index < 3:
        raise ValueError("need at least 3 pre-step intervals")
    pre = [ts[i] - ts[i - 1] for i in range(1, step_index)]
    if window:
        pre = pre[-window:]
    m0 = statistics.fmean(pre)
    s0 = statistics.pstdev(pre)
    thr = max(k * s0, threshold_us)
    post = [(i, ts[i] - ts[i - 1]) for i in range(step_index, len(ts))]
    res = {"pre_n": len(pre), "pre_mean": m0, "pre_sigma": s0, "threshold": thr,
           "step_index": step_index, "post_n": len(post), "moved_at": None}
    sign = None
    if new_period_us is not None and new_period_us != m0:
        sign = 1 if new_period_us > m0 else -1
    for n, (i, v) in enumerate(post, 1):
        d = v - m0
        ok = (d * sign > thr) if sign else (abs(d) > thr)
        if ok:
            res.update(moved_at=n, moved_index=i, moved_interval=v,
                       new_mean=statistics.fmean([x for _, x in post[n - 1:]]),
                       new_n=len(post) - n + 1)
            break
    return res


def report(r):
    out = ["pre-step: %d intervals, mean %.3f us, sigma %.3f us" % (r["pre_n"], r["pre_mean"], r["pre_sigma"]),
           "threshold: %.3f us from the old mean" % r["threshold"],
           "step at CSV index %d (frame #1 after the step); %d post-step intervals" % (r["step_index"], r["post_n"])]
    if r["moved_at"] is None:
        out.append("interval did NOT move past the threshold in the log")
    else:
        out.append("first moved at frame #%d after the step (CSV index %d, interval %d us)"
                   % (r["moved_at"], r["moved_index"], r["moved_interval"]))
        out.append("new mean (from that frame on, %d intervals): %.3f us" % (r["new_n"], r["new_mean"]))
    return out


def self_test():
    import os, tempfile
    ts = [0]
    for i in range(40):  # 40 intervals of 40000 +-1
        ts.append(ts[-1] + 40000 + (1 if i % 2 else -1))
    step_idx = len(ts)  # first frame after the step is the next one
    # 12 more frames at the old period, then a new period of 40016
    for i in range(12):
        ts.append(ts[-1] + 40000 + (1 if i % 2 else -1))
    for i in range(30):
        ts.append(ts[-1] + 40016)
    r = analyse(ts, step_index=step_idx, new_period_us=40016)
    print("\n".join(report(r)))
    assert abs(r["pre_mean"] - 40000.0) < 0.1 and abs(r["pre_sigma"] - 1.0) < 0.05
    assert r["threshold"] == max(4 * r["pre_sigma"], 0.5)
    assert r["moved_at"] == 13, r["moved_at"]
    assert abs(r["new_mean"] - 40016.0) < 1e-9 and r["new_n"] == 30
    r2 = analyse(ts, step_at_us=ts[step_idx], new_period_us=40016)
    assert r2["step_index"] == step_idx and r2["moved_at"] == 13
    # wrong direction is not a move
    r3 = analyse(ts, step_index=step_idx, new_period_us=39000)
    assert r3["moved_at"] is None
    # via CSV
    p = os.path.join(tempfile.mkdtemp(prefix="dssf"), "a.csv")
    with open(p, "w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["index", "frame_id", "slot", "timestamp_us", "interval_us"])
        for i, t in enumerate(ts):
            w.writerow([i, i, 0, t, ""])
    assert load(p) == ts
    print("self-test OK")


def main():
    ap = argparse.ArgumentParser(description="Offline: frames after a set_fps step until the interval moves. Sends nothing.")
    ap.add_argument("csv", nargs="?", help="CSV from ds_frame_intervals.py")
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--step-at-us", type=int, help="timestamp_us right after set_fps was sent")
    g.add_argument("--step-index", type=int, help="CSV index of the first frame after the step")
    ap.add_argument("--k", type=float, default=4.0, help="threshold = k * sigma of pre-step intervals (default %(default)s)")
    ap.add_argument("--threshold-us", type=float, default=0.5,
                    help="floor for the threshold in us (default %(default)s); threshold = max(k*sigma, this)")
    ap.add_argument("--window", type=int, default=None, help="use only the last N pre-step intervals")
    ap.add_argument("--new-period-us", type=float, default=None,
                    help="expected new period; only a move toward it counts (default: either direction)")
    ap.add_argument("--self-test", action="store_true")
    a = ap.parse_args()
    if a.self_test:
        self_test()
        return 0
    if not a.csv or (a.step_at_us is None and a.step_index is None):
        ap.error("need a CSV and --step-at-us or --step-index")
    r = analyse(load(a.csv), a.step_at_us, a.step_index, a.k, a.threshold_us, a.window, a.new_period_us)
    print("\n".join(report(r)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
