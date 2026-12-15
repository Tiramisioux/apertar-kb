import os, sys, time, threading, queue, shutil
MODE=sys.argv[1]; SECS=int(sys.argv[2]); W=int(sys.argv[4]) if len(sys.argv)>4 else 4; FPS=25; CH=491520; SIZE=16896000; LEAD=100; PER_DIR=int(sys.argv[3]) if len(sys.argv)>3 else 500
R="/media/RAW/variant_test"; shutil.rmtree(R,ignore_errors=True); os.makedirs(R)
def path(i):
    if MODE=="subdirs":
        d=f"{R}/d{i//PER_DIR:04d}"
        return f"{d}/f{i:06d}.dng"
    return f"{R}/f{i:06d}.dng"
buf=os.urandom(CH); q=queue.Queue(); stats={"done":0,"drop":0}; lat=[]; lock=threading.Lock(); stop=False; per_sec={}
ready=set(); rl=threading.Lock(); next_pre=[0]; offered=[0]; pre_lat=[]
def prealloc():
    while not stop:
        if next_pre[0] < offered[0]+LEAD:
            i=next_pre[0]; t=time.time()
            fd=os.open(path(i),os.O_CREAT|os.O_WRONLY,0o644); (os.posix_fallocate(fd,0,SIZE) if MODE=="prealloc" else None); os.close(fd)
            pre_lat.append(time.time()-t)
            with rl: ready.add(i)
            next_pre[0]+=1
        else: time.sleep(0.02)
def worker():
    while not stop:
        try: i=q.get(timeout=0.2)
        except queue.Empty: continue
        t=time.time()
        if MODE in ("prealloc","createahead"):
            while i not in ready and not stop: time.sleep(0.005)   # wait for the pool; counted in the latency
            if i not in ready: continue
            fd=os.open(path(i),os.O_WRONLY)
        else:
            fd=os.open(path(i),os.O_CREAT|os.O_WRONLY|os.O_TRUNC,0o644)
        left=SIZE
        while left>0:
            n=min(CH,left); os.write(fd,buf[:n]); left-=n
        os.close(fd); te=time.time()
        with lock:
            stats["done"]+=1; lat.append(te-t); s=int(te-t0); per_sec.setdefault(s,[0,0.0]); per_sec[s][0]+=1; per_sec[s][1]=max(per_sec[s][1],te-t)
ths=[threading.Thread(target=worker) for _ in range(W)]
if MODE in ("prealloc","createahead"): ths.append(threading.Thread(target=prealloc))
t0=time.time()
for t in ths: t.start()
i=0; nxt=t0
while time.time()-t0<SECS:
    nxt+=1.0/FPS; d=nxt-time.time()
    if d>0: time.sleep(d)
    if MODE=="subdirs" and i%PER_DIR==0: os.makedirs(f"{R}/d{i//PER_DIR:04d}",exist_ok=True)   # before any worker can need it
    if q.qsize()>=12: stats["drop"]+=1
    else: q.put(i)
    i+=1; offered[0]=i
stop=True
for t in ths: t.join()
tot=time.time()-t0
print(f"VARIANT {MODE} writers={W} per_dir={PER_DIR if MODE == 'subdirs' else '-'}: workers={W} secs={tot:.0f} offered={i} written={stats['done']} dropped={stats['drop']} ({100*stats['drop']/i:.1f}%)")
lat.sort(); print(f"  per-file latency: median {lat[len(lat)//2]*1000:.0f} ms  p99 {lat[int(len(lat)*.99)]*1000:.0f} ms  max {lat[-1]*1000:.0f} ms")
if pre_lat: pre_lat.sort(); print(f"  prealloc thread per-file: median {pre_lat[len(pre_lat)//2]*1000:.0f} ms  p99 {pre_lat[int(len(pre_lat)*.99)]*1000:.0f} ms  max {pre_lat[-1]*1000:.0f} ms")
slow=[s for s in sorted(per_sec) if per_sec[s][0] < 15]
print(f"  seconds with <15 files done: {len(slow)} of {len(per_sec)}; worst file >1s in {sum(1 for s in per_sec if per_sec[s][1]>1.0)} seconds; first slow: {[(s,per_sec[s][0],round(per_sec[s][1],2)) for s in slow[:8]]}")
shutil.rmtree(R,ignore_errors=True)
