"""Разговор со службой блокировки приложений (hyper-applockd). Служба не отвечает - возвращаем None, и замок проверяет пароль сам."""
import json, socket
SOCK = "/run/hyperos-applock.sock"
def connect(timeout=3):
    s = socket.socket(socket.AF_UNIX); s.settimeout(timeout)
    try: s.connect(SOCK)
    except OSError: s.close(); return None
    return s
def call(timeout=3, **q):
    s = connect(timeout)
    if s is None: return None
    try:
        with s, s.makefile("rw") as f: f.write(json.dumps(q) + "\n"); f.flush(); return json.loads(f.readline() or "null")
    except (OSError, ValueError): return None
