#!/bin/bash
# T60 Pi check (design §9 T60 row): the real secondary on cam0's sensor, with the primary STOPPED.
set -u
T=~/ds-tools; LOG=$T/t60-run.log; Q="python3 $T/cam1sock.py"; UIC=/home/pi/.config-cam1/CinePi/UI.conf
if [ "$(systemctl is-active apertar-core)" = active ]; then echo "the primary is running: stop it first"; exit 1; fi
SD=$(for d in /sys/class/video4linux/v4l-subdev*; do grep -q imx585 $d/name && basename $d; done | head -1)
wdr() { v4l2-ctl -d /dev/$SD --get-ctrl wide_dynamic_range 2>&1; }
echo "== imx585 subdev $SD, WDR before: $(wdr)"
uic() { [ -e $UIC ] && md5sum $UIC | cut -c1-12 || echo none; }
echo "== cam1 UI.conf before: $(uic)"
date +%T.%N
XDG_CONFIG_HOME=/home/pi/.config-cam1 APERTAR_HARDWARE_CONFIG=/home/pi/apertar-hardware-cam1.conf \
APERTAR_STORAGE_PREROLL=0 APERTAR_MEDIA_TRIM=0 APERTAR_MEDIA_TUNE=0 APERTAR_CLIP_MERGE=0 LIBCAMERA_RPI_CONFIG_FILE=pisp-depth4.yaml \
nohup /home/pi/ApertarCore-ds-build/apertar-core --camera i2c@88000 \
  --socket /tmp/apertar-core-cam1.sock --web-port 8001 --media /media/RAW > $LOG 2>&1 &
PID=$!; echo $PID > $T/t60.pid; START=$(date +%s.%N)
READY=""
for i in $(seq 1 120); do
  sleep 0.5
  kill -0 $PID 2>/dev/null || { echo "secondary exited early"; cat $LOG; exit 1; }
  [ -S /tmp/apertar-core-cam1.sock ] && $Q '{"cmd":"get_state"}' state 2>/dev/null | grep -q '"ready"' && { READY=1; break; }
done
echo "== ready after $(awk -v s=$START -v e=$(date +%s.%N) 'BEGIN{printf "%.1f", e-s}') s (ready=$READY)"
echo "== log lines"; grep -E "role|secondary wait|controls:|trigger|GPIO|gpio|PCF|pcf8574|power button|Registered camera|no such|no sensor" $LOG | head -20
echo "== set_zebra_enabled"; $Q '{"cmd":"set_zebra_enabled","enabled":"true"}'
echo "== MJPEG :8001 bytes in 3 s: $(curl -s --max-time 3 http://localhost:8001/preview.mjpeg | wc -c)"
echo "== GET /api/state: $(curl -s -o /dev/null -w '%{http_code}' http://localhost:8001/api/state)"
echo "== POSTs"
p() { printf '%-32s ' "$1"; curl -s -o /tmp/t60-body -w '%{http_code} ' -X POST -H 'Content-Type: application/json' --data "$2" "http://localhost:8001$1"; cat /tmp/t60-body; echo; }
p /api/presets/save '{}'
p /api/presets/import ''
p /api/presets/delete '{"name":"no-such-preset-t60"}'
p /api/media/delete '{"path":"/media/RAW/no-such-clip-t60"}'
p /api/media/delete-selected '{"paths":["/media/RAW/no-such-clip-t60"]}'
p /api/config ''
p /api/boot-config/parse ''
p /api/boot-config '{"dry_run":true}'
p /api/command '{"cmd":"set_zebra_enabled","enabled":"true"}'
echo "== set_clear_hdr true"; $Q '{"cmd":"set_clear_hdr","enabled":"true"}' ok,error,clear_hdr
sleep 2; echo "== WDR after: $(wdr)"
echo "== apply_preset standbyTimeoutSeconds=60 photoModeEnabled=true"
$Q '{"cmd":"apply_preset","presetName":"t60","standbyTimeoutSeconds":"60","photoModeEnabled":"true"}' ok,error
echo "== waiting 130 s"; sleep 130
echo "== state after 2 min"; $Q '{"cmd":"get_state"}' state,standby,photo_mode_enabled,photo_long_exposure_enabled,photo_bracketing_enabled,clear_hdr,camera_id,camera_port
echo "== camera_settings.conf: $(grep '^photo_mode_enabled=' /home/pi/.config-cam1/apertar-core/camera_settings.conf 2>&1)"
echo "== cam1 UI.conf after: $(uic)"
echo "== set_clear_hdr false (leave cam1's file as it was)"; $Q '{"cmd":"set_clear_hdr","enabled":"false"}' ok,error
sleep 2; echo "== WDR end: $(wdr)"
kill -TERM $PID; for i in $(seq 1 20); do kill -0 $PID 2>/dev/null || break; sleep 0.5; done
wait $PID; echo "== secondary exit=$?"
ls -l /tmp/apertar-core-cam1.sock 2>&1 | head -1
