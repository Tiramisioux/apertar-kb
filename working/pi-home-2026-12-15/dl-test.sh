#!/bin/bash
C="python3 -I $HOME/apertar-kb/working/tools/core.py"
nap() { python3 -c "import time; time.sleep($1)"; }
T1=$(date "+%F %T")
# 1. a ZIP download of a big old take, throttled, running in the background
curl -s -o /tmp/dl.out --limit-rate 30M -w "%{http_code} %{size_download} bytes in %{time_total}s (curl exit %{exitcode})\n" "localhost:8000/api/media/download?kind=folder&id=cDNG_26-10-28_C0016" > /tmp/dl.result 2>&1 &
DL=$!
nap 2
echo "download after 2 s: $(stat -c %s /tmp/dl.out) bytes and growing, running=$(kill -0 $DL 2>/dev/null && echo yes || echo no)"
# 2. the take starts
$C record_start >/dev/null
nap 0.4
echo "0.4 s after record_start: download running=$(kill -0 $DL 2>/dev/null && echo yes || echo no) size=$(stat -c %s /tmp/dl.out)"
nap 0.8
echo "1.2 s after record_start: download running=$(kill -0 $DL 2>/dev/null && echo yes || echo no) size=$(stat -c %s /tmp/dl.out)"; cat /tmp/dl.result
rm -f /tmp/dl.out
# 3. in the take
nap 1.0
curl -s -w "  new download in the take: HTTP %{http_code}\n" "localhost:8000/api/media/download?kind=folder&id=cDNG_26-10-28_C0025"
curl -s -w "  download-selected in the take: HTTP %{http_code}\n" "localhost:8000/api/media/download-selected?item=folder%3AcDNG_26-10-28_C0025"
curl -s -X POST -w "  delete in the take: HTTP %{http_code}\n" "localhost:8000/api/media/delete?kind=folder&id=cDNG_26-10-28_C0025"
curl -s -X POST -w "  delete-selected in the take: HTTP %{http_code}\n" "localhost:8000/api/media/delete-selected?item=folder%3AcDNG_26-10-28_C0025"
curl -s localhost:8000/api/state | grep -o "\"playback_hold\":\"[a-z_]*\"" | sed "s/^/  state: /"
nap 1.5
$C record_stop >/dev/null
nap 5
clip=$(journalctl -u apertar-core --since "$T1" --no-pager | grep -oE "recording clip: [^ ]+" | tail -1 | cut -d" " -f3)
echo "new take: $(basename $clip), $(ls $clip | grep -c "\.dng$") frames"
journalctl -u apertar-core --since "$T1" --no-pager | grep -E "recording stats" | sed -E "s/^.{0,60}\]: //" | cut -c1-110
# 4. after the take: a download works again, and a delete of the NEW take works
curl -s -o /dev/null -m 2 -w "  download after the take: HTTP %{http_code}\n" "localhost:8000/api/media/download?kind=folder&id=cDNG_26-10-28_C0025"
n=$(basename $clip)
curl -s -X POST -w "  delete of the new take: %{http_code}\n" "localhost:8000/api/media/delete?kind=folder&id=$n"
ls /media/RAW | grep -c "26-10-29"
