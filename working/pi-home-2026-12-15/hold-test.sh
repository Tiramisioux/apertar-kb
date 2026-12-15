#!/bin/bash
C="python3 -I $HOME/apertar-kb/working/tools/core.py"
nap() { python3 -c "import time; time.sleep($1)"; }
hold() { curl -s localhost:8000/api/state | grep -o "\"playback_hold\":\"[a-z_]*\"" ; }
T1=$(date "+%F %T")
echo "before: $(hold)"
$C record_start >/dev/null
echo "just after record_start: $(hold)"
nap 1.5
echo "in the take: $(hold)"
curl -s -o /tmp/m.json -w "list in take: %{time_total}s " localhost:8000/api/media; python3 -c "import json; d=json.load(open(\"/tmp/m.json\")); print(\"held=\",d.get(\"held\"),\"items=\",len(d[\"items\"]))"
curl -s -w " clip C0016 (cached) in take: HTTP %{http_code}\n" -o /tmp/c.json "localhost:8000/api/media/clip?kind=folder&id=cDNG_26-10-28_C0016"; python3 -c "import json; d=json.load(open(\"/tmp/c.json\")); print(\"   held=\",d.get(\"held\"),\"frames=\",d.get(\"frame_count\"))"
clip=$(journalctl -u apertar-core --since "$T1" --no-pager | grep -oE "recording clip: [^ ]+" | tail -1 | cut -d" " -f3)
name=$(basename "$clip"); echo "new take: $name"
curl -s -w "  clip of the take being written: HTTP %{http_code}\n" "localhost:8000/api/media/clip?kind=folder&id=$name"
$C record_stop >/dev/null
for i in 1 2 3 4 5 6; do echo "after stop +$i s: $(hold)"; nap 1; done
echo "final: $(hold)"
curl -s -o /dev/null -w "list after: %{time_total}s\n" localhost:8000/api/media
journalctl -u apertar-core --since "$T1" --no-pager | grep -E "recording (stats|stop|fault)|drop" | sed -E "s/^.{0,60}\]: //" | cut -c1-150 | head -4
echo "DELETE_TARGET=$clip"
