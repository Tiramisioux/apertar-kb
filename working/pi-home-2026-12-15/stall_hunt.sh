#!/bin/bash
# Stall hunt: the A2 environment (no in-take sync, no per-frame writeback, queue 12, 8 buffers) for up to
# SECS seconds, with stall_observer.py recording what the D-state threads wait on when the NVMe goes quiet.
# Run on the Pi as root:  sudo bash ~/stall_hunt.sh        (nothing else on the Pi, UI closed)
set -u
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
DROPIN=/etc/systemd/system/apertar-core.service.d/zzz-ab-test.conf
TOOLS=/home/pi/apertar-kb/working/tools
OUT=/home/pi/ab-results/hunt-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"; chown pi:pi "$OUT"
SECS=${SECS:-240}
trap 'rm -f "$DROPIN"; systemctl daemon-reload; echo "(trap) drop-in removed"' EXIT
printf '[Service]\nEnvironment=APERTAR_MEDIA_SYNC_MS=0 APERTAR_DNG_WRITEBACK=0 APERTAR_CDNG_QUEUE_FRAMES=12 APERTAR_RAW_CAMERA_BUFFERS=8\n' > "$DROPIN"
systemctl daemon-reload && systemctl restart apertar-core; sleep 25
systemctl show apertar-core -p Environment | tr ' ' '\n' | grep -E 'APERTAR_(MEDIA_SYNC|DNG_WRITE|CDNG_QUEUE|RAW_CAMERA)' | tr '\n' ' '; echo
if ps -eo stat=,comm= | grep -E '^D' | grep -vE 'kworker|jbd2|flush|kswapd' | grep -q .; then echo "PREFLIGHT FAIL: process in D state"; exit 2; fi
PID=$(systemctl show apertar-core -p MainPID --value); echo "core pid $PID"
T0=$(date '+%F %T')
python3 -I /home/pi/stall_observer.py "$PID" $((SECS + 40)) > "$OUT/observer.txt" 2>&1 &
OB=$!
timeout $((SECS + 120)) sudo -u pi bash $TOOLS/takes.sh 1 "$SECS" 2>&1 | sed -E 's/ max_fps=[0-9.]+//g' | tee "$OUT/takes.txt"
kill $OB 2>/dev/null; wait $OB 2>/dev/null
journalctl -u apertar-core --since "$T0" --no-pager | grep -E 'drop\[|recording stats|recording:|recording failure|synced to the medium|blocked' > "$OUT/journal.txt"
journalctl -k --since "$T0" --no-pager > "$OUT/kernel.txt"
CLIP=$(journalctl -u apertar-core --since "$T0" --no-pager | grep -oE 'recording clip: [^ ]+' | tail -1 | cut -d' ' -f3)
case "$CLIP" in /media/RAW/*) rm -rf -- "$CLIP"; sync; echo "deleted $CLIP";; esac
echo "stall dumps: $(grep -c 'STALL DUMP' "$OUT/observer.txt")"
echo "done. $OUT   (observer.txt, journal.txt, kernel.txt, takes.txt)"
