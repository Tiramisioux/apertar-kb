#!/bin/bash
# Overnight: single vs subdirs500 vs createahead (4 writers, 25 files/s, one 16.9 MB file per frame), rotated order per round.
# Before each run: wait for the NVMe to cool to <= COOL_C (max COOL_MAX_S), then record start temp; sample temp every 5 s during the run.
# Stops launching runs after MAX_RUNS runs, DEADLINE_S seconds, or when /tmp/variants_stop exists.
SECS=${SECS:-240}; MAX_RUNS=${MAX_RUNS:-40}; DEADLINE_S=${DEADLINE_S:-23400}; COOL_C=${COOL_C:-52}; COOL_MAX_S=${COOL_MAX_S:-900}; ROUNDS=${ROUNDS:-100}
OUT=${OUT:-/home/pi/ab-results/overnight-$(date +%Y%m%d-%H%M%S)}; mkdir -p "$OUT"; echo "$OUT" > /home/pi/ab-results/overnight-latest.txt
S="$OUT/summary.csv"; LOG="$OUT/log.txt"; T0=$(date +%s); [ -f /home/pi/ab-tests/variant2.py ] || { echo "variant2.py missing" >&2; exit 3; }
CONDS=("single $SECS 500 4" "subdirs $SECS 500 4" "createahead $SECS 500 4"); NAMES=(single subdirs500 createahead)
temp() { echo $(( $(cat /sys/class/nvme/nvme0/hwmon*/temp1_input 2>/dev/null | head -1) / 1000 )); }
echo "driver start $(date '+%F %T') SECS=$SECS MAX_RUNS=$MAX_RUNS DEADLINE_S=$DEADLINE_S COOL_C=$COOL_C" > "$LOG"
echo "run,round,cond,start_c,max_c,end_c,cooled,offered,written,dropped,drop_pct,max_ms,slow_secs,clock,elapsed_s" > "$S"
healthy() {
  local g; g=$(df -BG --output=avail /media/RAW | tail -1 | tr -dc 0-9)
  [ "${g:-0}" -gt 150 ] || { echo "ABORT: ${g} GB free" >> "$LOG"; return 1; }
  for _ in 1 2 3 4 5 6; do ps -eo stat=,comm= | grep -E '^D' | grep -vE 'kworker|jbd2|flush|kswapd' | grep -q . || return 0; sleep 10; done
  echo "ABORT: process in D state for 60 s" >> "$LOG"; return 1
}
n=0
for round in $(seq 1 $ROUNDS); do
  for k in 0 1 2; do
    idx=$(( (k + round - 1) % 3 ))
    [ -e /tmp/variants_stop ] && { echo "stop file seen" >> "$LOG"; break 2; }
    [ $n -ge $MAX_RUNS ] && { echo "MAX_RUNS reached" >> "$LOG"; break 2; }
    [ $(( $(date +%s) - T0 )) -ge $DEADLINE_S ] && { echo "deadline reached" >> "$LOG"; break 2; }
    healthy || break 2
    cooled=1; w=0
    while [ "$(temp)" -gt "$COOL_C" ]; do sleep 15; w=$((w+15)); [ $w -ge $COOL_MAX_S ] && { cooled=0; break; }; done
    n=$((n+1)); st=$(temp); rm -rf /media/RAW/variant_test
    TF="$OUT/temps-$n.txt"; ( while true; do echo "$(date +%s) $(temp)" >> "$TF"; sleep 5; done ) & SP=$!
    R=$(python3 -I /home/pi/ab-tests/variant2.py ${CONDS[$idx]} 2>&1 | grep -E 'VARIANT|per-file latency|seconds with')
    kill $SP 2>/dev/null; wait $SP 2>/dev/null
    mx=$(awk '{if($2>m)m=$2} END{print m+0}' "$TF"); en=$(temp)
    off=$(echo "$R" | grep -oE 'offered=[0-9]+' | cut -d= -f2); wr=$(echo "$R" | grep -oE 'written=[0-9]+' | cut -d= -f2)
    dr=$(echo "$R" | grep -oE 'dropped=[0-9]+' | cut -d= -f2); pc=$(echo "$R" | grep -oE '\([0-9.]+%\)' | tr -d '()%'); ms=$(echo "$R" | grep -oE 'max [0-9]+ ms' | grep -oE '[0-9]+')
    sl=$(echo "$R" | grep -oE 'done: [0-9]+ of' | grep -oE '[0-9]+')
    echo "$n,$round,${NAMES[$idx]},$st,$mx,$en,$cooled,$off,$wr,$dr,$pc,$ms,$sl,$(date +%T),$(( $(date +%s) - T0 ))" >> "$S"
    echo "$n ${NAMES[$idx]} r$round: $R" >> "$LOG"
    rm -rf /media/RAW/variant_test; sync; sleep 10
  done
done
echo "overnight done $(date '+%F %T') runs=$n" >> "$LOG"
