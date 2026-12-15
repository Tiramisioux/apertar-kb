#!/bin/bash
# usage: restart_after_exit.sh PID RUNDIR : wait for PID to exit, then start the runner again in RUNDIR (resume)
while kill -0 "$1" 2>/dev/null; do sleep 5; done
cd ~/longtakes && exec python3 -I bin/longtakes.py --web-remote --out "$2" >> "$2/stdout.txt" 2>&1 < /dev/null
