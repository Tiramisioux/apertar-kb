K=~/apertar-kb/working/tools; C="python3 -I $K/core.py"
D(){ $C get_state | python3 -c "import sys,json; print(json.load(sys.stdin).get('recording_dropped_frames'))"; }
T=$(date "+%F %T")
echo "A start $(date +%T.%N | cut -c1-12)"; $C record_start >/dev/null; sleep 180; echo "A dropped=$(D)"; $C record_stop >/dev/null; echo "A stop $(date +%T.%N | cut -c1-12)"
for i in $(seq 1 200); do journalctl -u apertar-core --since "$T" --no-pager | grep -q "clip merge: start" && break; sleep 0.1; done
echo "merge start seen $(date +%T.%N | cut -c1-12)"; sleep 2
echo "B start $(date +%T.%N | cut -c1-12)"; $C record_start >/dev/null; sleep 60; echo "B dropped=$(D)"; $C record_stop >/dev/null; echo "B stop $(date +%T.%N | cut -c1-12)"
for i in $(seq 1 60); do sleep 1; [ "$(journalctl -u apertar-core --since "$T" --no-pager | grep -c 'clip merge: done')" -ge 2 ] && break; done
sleep 2
journalctl -u apertar-core --since "$T" --no-pager -o short-precise | grep -E "clip merge|recording clip|recording stats|recording failure" | sed 's/apertar start-apertar-core.sh\[[0-9]*\]: //' | cut -c1-260
for c in $(ls -td /media/RAW/cDNG_26-11-08_C00* | head -2); do echo "$c dirs=$(find $c -mindepth 1 -type d | wc -l) dng=$(find $c -name '*.dng' | wc -l) marker=$([ -e $c/.parts ] && echo yes || echo no)"; done
