#!/bin/bash
# usage: followup_after_exit.sh PID RUNDIR : wait for PID to exit, then run the Log follow-up stage in RUNDIR
while kill -0 "$1" 2>/dev/null; do sleep 10; done
cd ~/longtakes && exec python3 -I bin/longtakes.py --web-remote --stages F --out "$2" >> "$2/stdout.txt" 2>&1 < /dev/null
