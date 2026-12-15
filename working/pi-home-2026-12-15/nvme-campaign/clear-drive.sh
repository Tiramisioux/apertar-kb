#!/bin/bash
# delete the runner's own clip folders via Core's media route; keep the preserved one
KEEP=cDNG_26-11-21_23371407_C0005_cam0
for d in $(ls /media/RAW); do
  [ "$d" = "$KEEP" ] && continue
  t0=$(date +%s); r=$(curl -s -m 900 -X POST "http://127.0.0.1:8000/api/media/delete?kind=folder&id=$d")
  echo "$(date +%T) $d $(( $(date +%s)-t0 ))s $r" | cut -c1-200
done
echo "$(date +%T) DONE"; df -h /media/RAW | tail -1; ls /media/RAW
