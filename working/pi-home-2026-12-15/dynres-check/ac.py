import socket, json, sys
def call(obj):
    s = socket.socket(socket.AF_UNIX); s.connect("/tmp/apertar-core.sock")
    s.sendall((json.dumps(obj) + "\n").encode())
    f = s.makefile("rb")
    try:
        for line in f:
            m = json.loads(line)
            if "ok" in m:
                return m
    finally:
        s.close()
    return {}
if __name__ == "__main__":
    print(json.dumps(call(json.loads(sys.argv[1])), indent=1)[:int(sys.argv[2]) if len(sys.argv) > 2 else 4000])
