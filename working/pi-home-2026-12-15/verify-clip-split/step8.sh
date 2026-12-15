K=~/apertar-kb/working/tools; C="python3 -I $K/core.py"
D(){ $C get_state | python3 -c "import sys,json; print(json.load(sys.stdin).get('recording_dropped_frames'))"; }
$C set_clip_merge enabled=false >/dev/null
T=$(date "+%F %T")
$C record_start >/dev/null; sleep 180; echo "dropped=$(D)"; $C record_stop >/dev/null; sleep 4
c=$(ls -td /media/RAW/cDNG_26-11-08_C00* | head -1); id=$(basename $c)
echo "$id parts=$(ls -d $c/part_* | wc -l) dng=$(find $c -name '*.dng' | wc -l) marker=$([ -e $c/.parts ] && echo yes)"
T2=$(date "+%F %T"); $C set_clip_merge enabled=true >/dev/null
for i in $(seq 1 100); do journalctl -u apertar-core --since "$T2" --no-pager | grep -q "clip merge: start $id" && break; sleep 0.05; done
sleep 0.5; echo "delete at $(date +%T.%N | cut -c1-12)"
curl -s -m 600 -X POST "http://127.0.0.1:8000/api/media/delete?kind=folder&id=$id" | cut -c1-300; echo
echo "delete returned $(date +%T.%N | cut -c1-12)"; sleep 3
journalctl -u apertar-core --since "$T" --no-pager -o short-precise | grep -iE "clip merge|recording clip|recording stats|recording failure|delete|terminate|abort|segfault" | sed 's/apertar start-apertar-core.sh\[[0-9]*\]: //' | cut -c1-260
echo "folder exists: $([ -e $c ] && echo yes || echo no); core: $(systemctl is-active apertar-core) since $(systemctl show apertar-core -p ActiveEnterTimestamp --value)"
$C get_state | python3 -c "import sys,json;d=json.load(sys.stdin);print({k:d.get(k) for k in ['clip_merge_enabled','clip_merge_pending','clip_merge_active','clip_merge_last']})"
