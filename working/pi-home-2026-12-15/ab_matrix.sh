#!/bin/bash
# Step 0 of the drop-frames project, v2: every run starts on a freshly trimmed drive (fstrim) at <= 55 C. Runs A0..A4 (A5 needs the media-tune install, not included).
# Run on the Pi as root:  sudo bash ~/ab_matrix.sh
# Per run: write the drop-in, restart Core, check the env Core actually holds, one 10-minute take
# (takes.sh 1 600) with writeback_watch sampling, then the drop counters. The clip folder of a run is
# deleted after its frames are counted (a 10-minute take is ~250 GB; five would fill the card).
# At the end the drop-in is removed and Core restarted, so the unit goes back to its normal environment.
set -u
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
DROPIN=/etc/systemd/system/apertar-core.service.d/zzz-ab-test.conf   # zzz: sorts after zz-ladder-buffers.conf, so it wins
TOOLS=/home/pi/apertar-kb/working/tools
OUT=/home/pi/ab-results/$(date +%Y%m%d-%H%M%S)
mkdir -p "$OUT" && chown pi:pi /home/pi/ab-results "$OUT"
SECS=${SECS:-600}
temp() { echo $(( $(cat /sys/class/nvme/nvme0/hwmon*/temp1_input 2>/dev/null | head -1) / 1000 )); }
# whatever happens, leave the unit with its normal environment
trap 'rm -f "$DROPIN"; systemctl daemon-reload; echo "(trap) drop-in removed"' EXIT
trap 'echo "interrupted"; exit 130' INT TERM

# a run only starts on a healthy card: no Core/take process stuck in D state (kernel workers pass through D
# all the time and are ignored), and a 64 MB write+fsync completes in 20 s
preflight() {
  if ps -eo stat=,comm= | grep -E '^D' | grep -vE 'kworker|jbd2|flush|kswapd' | grep -q .; then echo "PREFLIGHT FAIL: process(es) in D state:" | tee -a "$OUT/summary.txt"; ps -eo stat,pid,comm | awk '$1 ~ /^D/' | grep -vE 'kworker|jbd2|flush|kswapd' | tee -a "$OUT/summary.txt"; return 1; fi
  timeout 20 sudo -u pi bash -c 'dd if=/dev/zero of=/media/RAW/.preflight bs=1M count=64 conv=fsync 2>&1 | tail -1; rm -f /media/RAW/.preflight' | tee -a "$OUT/summary.txt"
  [ "${PIPESTATUS[0]}" = 0 ] || { echo "PREFLIGHT FAIL: 64 MB fsync write did not finish in 20 s" | tee -a "$OUT/summary.txt"; return 1; }
}
declare -A ENVLINE=(
  [A0]="APERTAR_MEDIA_SYNC_MS=1000 APERTAR_DNG_WRITEBACK=1 APERTAR_CDNG_QUEUE_FRAMES=12 APERTAR_RAW_CAMERA_BUFFERS=8"
  [A1]="APERTAR_MEDIA_SYNC_MS=0 APERTAR_DNG_WRITEBACK=1 APERTAR_CDNG_QUEUE_FRAMES=12 APERTAR_RAW_CAMERA_BUFFERS=8"
  [A2]="APERTAR_MEDIA_SYNC_MS=0 APERTAR_DNG_WRITEBACK=0 APERTAR_CDNG_QUEUE_FRAMES=12 APERTAR_RAW_CAMERA_BUFFERS=8"
  [A3]="APERTAR_MEDIA_SYNC_MS=0 APERTAR_DNG_WRITEBACK=0 APERTAR_CDNG_QUEUE_FRAMES=64 APERTAR_RAW_CAMERA_BUFFERS=8"
  [A4]="APERTAR_MEDIA_SYNC_MS=0 APERTAR_DNG_WRITEBACK=0 APERTAR_CDNG_QUEUE_FRAMES=64 APERTAR_RAW_CAMERA_BUFFERS=10"
)

echo "commit on the Pi: $(git -C /home/pi/ApertarCore log --oneline -1)" | tee "$OUT/summary.txt"
echo "binary: $(ls -l --time-style=+%F_%T /home/pi/ApertarCore-build/apertar-core | awk '{print $6}')" | tee -a "$OUT/summary.txt"
df -h /media/RAW | tail -1 | tee -a "$OUT/summary.txt"

for R in A0 A1 A2 A3 A4; do
  echo; echo "=== $R: ${ENVLINE[$R]}" | tee -a "$OUT/summary.txt"
  [ "$(cat /sys/class/nvme/nvme0/state)" = live ] || { echo "ABORT: nvme not live" | tee -a "$OUT/summary.txt"; exit 4; }
  fstrim -v /media/RAW 2>&1 | tee -a "$OUT/summary.txt"
  printf '[Service]\nEnvironment=%s\n' "${ENVLINE[$R]}" > "$DROPIN"
  systemctl daemon-reload && systemctl restart apertar-core
  sleep 25
  preflight || { echo "stopping the matrix at $R: the card is not healthy (see summary.txt)"; exit 2; }
  # a default is a claim: read back what the unit really holds
  systemctl show apertar-core -p Environment | tr ' ' '\n' | grep -E 'APERTAR_(MEDIA_SYNC|DNG_WRITE|CDNG_QUEUE|RAW_CAMERA)' | tr '\n' ' ' | tee -a "$OUT/summary.txt"; echo | tee -a "$OUT/summary.txt"
  w=0; while [ "$(temp)" -gt 55 ] && [ $w -lt 600 ]; do sleep 15; w=$((w+15)); done
  echo "start temp $(temp) C (waited ${w}s)" | tee -a "$OUT/summary.txt"
  T0=$(date '+%F %T')
  python3 -I $TOOLS/writeback_watch.py $((SECS + 40)) 1 > "$OUT/$R.writeback.txt" &
  WB=$!
  timeout $((SECS + 120)) sudo -u pi bash $TOOLS/takes.sh 1 "$SECS" 2>&1 | tee "$OUT/$R.takes.txt" | tee -a "$OUT/summary.txt"
  wait $WB
  echo "end temp $(temp) C, nvme $(cat /sys/class/nvme/nvme0/state)" | tee -a "$OUT/summary.txt"
  journalctl -u apertar-core --since "$T0" --no-pager | grep -E 'drop\[|recording stats|synced to the medium' > "$OUT/$R.journal.txt"
  echo "journal counters:" | tee -a "$OUT/summary.txt"; sed 's/^.*apertar[^ ]*\[[0-9]*\]: //' "$OUT/$R.journal.txt" | tail -12 | tee -a "$OUT/summary.txt"
  awk 'NR>1{ if($2>d)d=$2; if($3>w)w=$3 } END{printf "writeback_watch: peak dirty %d MB, peak writeback %d MB\n", d, w}' "$OUT/$R.writeback.txt" | tee -a "$OUT/summary.txt"
  # frames are counted by takes.sh; now free the card for the next run
  CLIP=$(journalctl -u apertar-core --since "$T0" --no-pager | grep -oE 'recording clip: [^ ]+' | tail -1 | cut -d' ' -f3)
  case "$CLIP" in /media/RAW/*) rm -rf -- "$CLIP"; sync; echo "deleted $CLIP" | tee -a "$OUT/summary.txt";; *) echo "clip path '$CLIP' not under /media/RAW: NOT deleted" | tee -a "$OUT/summary.txt";; esac
  df -h /media/RAW | tail -1 | tee -a "$OUT/summary.txt"
  sleep 20
done

rm -f "$DROPIN"; systemctl daemon-reload; systemctl restart apertar-core
echo; echo "done. drop-in removed, Core restarted with its normal environment. Results: $OUT/summary.txt"
