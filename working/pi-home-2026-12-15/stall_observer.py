#!/usr/bin/env python3
"""stall_observer.py PID SECONDS: once a second, one line of block-device and thread state; when the NVMe
wrote < 150 MB in that second and >= 3 Core threads are in D state, dump what every D-state task waits on
(wchan + kernel stack). Reads only /proc and /sys: never touches the media's filesystem. Run as root."""
import os, sys, time

pid, secs = sys.argv[1], float(sys.argv[2])
DEV = "nvme0n1"

def rd(p):
    try:
        return open(p).read().strip()
    except Exception as e:
        return f"<{type(e).__name__}>"

def written_sectors_inflight():
    for l in open("/proc/diskstats"):
        t = l.split()
        if t[2] == DEV:
            return int(t[9]), int(t[11])
    return 0, 0

def state(p):
    s = rd(p)
    return s[s.rfind(")") + 2] if ")" in s else "?"

def vm():
    o = {}
    for l in open("/proc/vmstat"):
        k, v = l.split()
        if k in ("nr_dirty", "nr_writeback"):
            o[k] = int(v) * 4 // 1024
    return o

def d_tasks():
    out = []
    for p in os.listdir("/proc"):
        if not p.isdigit():
            continue
        try:
            for t in os.listdir(f"/proc/{p}/task"):
                if state(f"/proc/{p}/task/{t}/stat") == "D":
                    out.append((p, t))
        except OSError:
            pass
    return out

print(f"scheduler={rd(f'/sys/block/{DEV}/queue/scheduler')} nr_requests={rd(f'/sys/block/{DEV}/queue/nr_requests')} "
      f"dirty_bytes={rd('/proc/sys/vm/dirty_bytes')} dirty_ratio={rd('/proc/sys/vm/dirty_ratio')} "
      f"dirty_background_ratio={rd('/proc/sys/vm/dirty_background_ratio')}", flush=True)
print("t_s MB_written inflight core_threads(R/S/D) dirty_MB writeback_MB io_psi_some_avg10", flush=True)
t0 = time.time(); last_sec, _ = written_sectors_inflight(); dumps = 0
while time.time() - t0 < secs:
    time.sleep(1)
    sec, infl = written_sectors_inflight()
    mb = (sec - last_sec) * 512 / 1e6; last_sec = sec
    cnt = {"R": 0, "S": 0, "D": 0}
    try:
        for t in os.listdir(f"/proc/{pid}/task"):
            cnt[state(f"/proc/{pid}/task/{t}/stat")] = cnt.get(state(f"/proc/{pid}/task/{t}/stat"), 0) + 1
    except OSError:
        pass
    v = vm(); psi = rd("/proc/pressure/io").split("\n")[0]
    print(f"{time.time()-t0:5.0f} {mb:7.0f} {infl:3d} {cnt.get('R',0)}/{cnt.get('S',0)}/{cnt.get('D',0)} {v['nr_dirty']:4d} {v['nr_writeback']:4d} {psi.split('avg10=')[1].split()[0] if 'avg10=' in psi else psi}", flush=True)
    if mb < 150 and cnt.get("D", 0) >= 3 and dumps < 30:
        dumps += 1
        print(f"--- STALL DUMP #{dumps} at t={time.time()-t0:.0f}s: D-state tasks (pid tid comm wchan)", flush=True)
        for p, t in d_tasks()[:14]:
            base = f"/proc/{p}/task/{t}"
            print(f"  {p} {t} {rd(base+'/comm')} wchan={rd(base+'/wchan')}", flush=True)
            for ln in rd(base + "/stack").splitlines()[:10]:
                print(f"      {ln}", flush=True)
        print("---", flush=True)
