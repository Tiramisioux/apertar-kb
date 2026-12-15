#!/usr/bin/env python3
# Send one command to cam1's socket and print its reply (event lines skipped). Usage: cam1sock.py '{"cmd":"get_state"}'
import json, socket, sys
s = socket.socket(socket.AF_UNIX)
s.settimeout(10)
s.connect("/tmp/apertar-core-cam1.sock")
s.sendall(sys.argv[1].encode() + b"\n")
buf = b""
while True:
    chunk = s.recv(65536)
    if not chunk:
        break
    buf += chunk
    while b"\n" in buf:
        line, buf = buf.split(b"\n", 1)
        try:
            msg = json.loads(line)
        except ValueError:
            continue
        if "event" in msg:
            continue
        print(json.dumps(msg) if len(sys.argv) < 3 else json.dumps({k: msg.get(k) for k in sys.argv[2].split(",")}))
        sys.exit(0)
