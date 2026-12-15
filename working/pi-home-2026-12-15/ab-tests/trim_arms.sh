#!/bin/bash
# Two arms, single folder, 4 writers, 25 files/s (variant2.py single):
#   B "notrim": one trim at the start, then runs back to back; stops after BAD_STOP consecutive bad runs (> BAD_PCT % dropped) or B_MAX runs.
#   A "trimeach": 12 runs, each preceded by a trim.
# Before each run: wait for the NVMe to cool to <= COOL_C (max COOL_MAX_S). Core must stay stopped.
SECS=${SECS:-240}; B_MAX=${B_MAX:-14}; A_N=${A_N:-12}; BAD_PCT=${BAD_PCT:-2.0}; BAD_STOP=${BAD_STOP:-2}; COOL_C=${COOL_C:-55}; COOL_MAX_S=${COOL_MAX_S:-600}
OUT=${OUT:-/home/pi/ab-results/trim-arms-$(date +%Y%m%d-%H%M%S)}; mkdir -p "$OUT"; echo "$OUT" > /home/pi/ab-results/trim-arms-latest.txt
S="$OUT/summary.csv"; LOG="$OUT/log.txt"; T0=$(date +%s); FSTRIM=/usr/sbin/fstrim   # the exact path the sudoers rule allows
echo "arm,idx,start_c,max_c,end_c,cooled,offered,written,dropped,drop_pct,max_ms,slow_secs,trim_s,gb_since_trim,elapsed_s" > "$S"
echo "start $(date '+%F %T') SECS=$SECS B_MAX=$B_MAX A_N=$A_N BAD_PCT=$BAD_PCT BAD_STOP=$BAD_STOP COOL_C=$COOL_C" > "$LOG"
temp() { echo $(( $(cat /sys/class/nvme/nvme0/hwmon*/temp1_input 2>/dev/null | head -1) / 1000 )); }
healthy() {
  [ "$(cat /sys/class/nvme/nvme0/state 2>/dev/null)" = live ] || { echo "ABORT: nvme not live" >> "$LOG"; return 1; }
  mount | grep -q 'RAW.*(rw' || { echo "ABORT: /media/RAW not rw" >> "$LOG"; return 1; }
  local g; g=$(df -BG --output=avail /media/RAW | tail -1 | tr -dc 0-9); [ "${g:-0}" -gt 150 ] || { echo "ABORT: ${g} GB free" >> "$LOG"; return 1; }
  for _ in 1 2 3 4 5 6; do ps -eo stat=,comm= | grep -E '^D' | grep -vE 'kworker|jbd2|flush|kswapd' | grep -q . || return 0; sleep 10; done
  echo "ABORT: process in D state for 60 s" >> "$LOG"; return 1
}
GB=0; BAD_RUN=0
trim() { local s rc; s=$(date +%s); sudo -n "$FSTRIM" -v /media/RAW >> "$LOG" 2>&1; rc=$?; TRIM_S=$(( $(date +%s) - s )); GB=0; [ $rc -eq 0 ] || { echo "TRIM FAILED rc=$rc: stopping" >> "$LOG"; return 1; }; }
one_run() {  # $1 arm $2 idx
  healthy || return 9
  local cooled=1 w=0
  while [ "$(temp)" -gt "$COOL_C" ]; do sleep 15; w=$((w+15)); [ $w -ge $COOL_MAX_S ] && { cooled=0; break; }; done
  local st; st=$(temp); local TF="$OUT/temps-$1-$2.txt"; : > "$TF"; rm -rf /media/RAW/variant_test
  ( while true; do echo "$(date +%s) $(temp)" >> "$TF"; sleep 5; done ) & local SP=$!
  local R; R=$(python3 -I /home/pi/ab-tests/variant2.py single $SECS 500 4 2>&1 | grep -E 'VARIANT|per-file latency|seconds with')
  kill $SP 2>/dev/null; wait $SP 2>/dev/null
  local mx en off wr dr pc ms sl; mx=$(awk '{if($2>m)m=$2} END{print m+0}' "$TF"); en=$(temp)
  off=$(echo "$R" | grep -oE 'offered=[0-9]+' | cut -d= -f2); wr=$(echo "$R" | grep -oE 'written=[0-9]+' | cut -d= -f2)
  dr=$(echo "$R" | grep -oE 'dropped=[0-9]+' | cut -d= -f2); pc=$(echo "$R" | grep -oE '\([0-9.]+%\)' | tr -d '()%'); ms=$(echo "$R" | grep -oE 'max [0-9]+ ms' | grep -oE '[0-9]+')
  sl=$(echo "$R" | grep -oE 'done: [0-9]+ of' | grep -oE '[0-9]+')
  GB=$(awk -v g="$GB" -v w="${wr:-0}" 'BEGIN{printf "%d", g + w*16.896/1000}')
  echo "$1,$2,$st,$mx,$en,$cooled,$off,$wr,$dr,$pc,$ms,$sl,${TRIM_S:-},$GB,$(( $(date +%s) - T0 ))" >> "$S"
  echo "$1 $2: $R" >> "$LOG"
  rm -rf /media/RAW/variant_test; sync; sleep 10
  LASTPC=${pc:-100}
}
# ---- arm B
TRIM_S=; trim || exit 3; echo "arm B: trimmed once, ${TRIM_S}s" >> "$LOG"
for i in $(seq 1 $B_MAX); do
  [ -e /tmp/variants_stop ] && { echo "stop file" >> "$LOG"; break; }
  TRIM_S=; one_run notrim $i || { echo "arm B stopped (healthy check)" >> "$LOG"; break; }
  if awk -v p="$LASTPC" -v t="$BAD_PCT" 'BEGIN{exit !(p>t)}'; then BAD_RUN=$((BAD_RUN+1)); else BAD_RUN=0; fi
  [ $BAD_RUN -ge $BAD_STOP ] && { echo "arm B stopped: $BAD_STOP consecutive bad runs after $i runs" >> "$LOG"; break; }
done
# ---- arm A
for i in $(seq 1 $A_N); do
  [ -e /tmp/variants_stop ] && { echo "stop file" >> "$LOG"; break; }
  healthy || { echo "arm A stopped (healthy check)" >> "$LOG"; break; }
  trim || break; one_run trimeach $i || { echo "arm A stopped (healthy check)" >> "$LOG"; break; }
done
echo "trim-arms done $(date '+%F %T')" >> "$LOG"
