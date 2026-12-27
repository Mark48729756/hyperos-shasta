#!/usr/bin/env python3
"""Диспетчер задач: что запущено, сколько берёт процессора и памяти, и кнопка «Завершить». Все числа из /proc, без сторонних программ."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T
import os, pwd, shlex, signal, sys, threading, time
from collections import deque
from pathlib import Path
B = Path(__file__).resolve().parent; sys.path[:0] = [str(B.parent), str(B.parent.parent)]
from PyQt6.QtCore import QTimer, pyqtProperty, pyqtSignal, pyqtSlot
from glassapp import Base, start
from common import list_apps

PAGE = os.sysconf("SC_PAGE_SIZE"); CPUS = os.cpu_count() or 1; ME = os.getuid()
def base(p): b = os.path.basename(p); return b.rsplit(".", 1)[0] if b.endswith((".py", ".sh")) else b
def human(n):
    for u, d in ((_T("ГБ"), 1e9), (_T("МБ"), 1e6), (_T("КБ"), 1e3)):
        if n >= d: v = n / d; return f"{v:.1f} {u}" if v < 10 and d > 1e6 else f"{v:.0f} {u}"
    return f"{n:.0f} " + _T("Б")

class App(Base):
    changed = pyqtSignal(); toast = pyqtSignal(str); _got = pyqtSignal(object)
    def __init__(self):
        super().__init__(); self._rows = []; self._sum = {"cpu": 0, "mem": 0, "used": "", "total": "", "disk": "", "net": "", "n": 0}; self._h = {k: deque([0.0] * 60, 60) for k in ("cpu", "mem", "disk", "net")}
        self._sec = "apps"; self._sort = "cpu"; self._prev = None; self._busy = False; self._users = {}; self._ask = {}; self._got.connect(self._apply); self._index()
        self.t = QTimer(self); self.t.timeout.connect(self.poll); self.t.start(1500); self.poll(); QTimer.singleShot(500, self.poll)
    def _index(self):
        self._apps = {}
        for a in list_apps():
            try: c = [x for x in shlex.split(a["exec"].split("%")[0]) if x]
            except ValueError: continue
            if "--" in c: c = c[c.index("--") + 1:]
            for x in reversed(c):
                b = base(x).lower()
                if b and not b.startswith("-") and b not in ("python3", "env", "sh", "bash", "true"): self._apps.setdefault(b, a); break
    rows = pyqtProperty(list, lambda s: s._rows, notify=changed); sum = pyqtProperty("QVariantMap", lambda s: s._sum, notify=changed); sort = pyqtProperty(str, lambda s: s._sort, notify=changed)
    @pyqtSlot(str, result=list)
    def history(self, k): return list(self._h[k])
    @pyqtSlot(str)
    def section(self, s): self._sec = s; self._make()
    @pyqtSlot(str)
    def setSort(self, s): self._sort = s; self._make()
    def poll(self):
        if self._busy: return
        self._busy = True; threading.Thread(target=lambda: self._got.emit(self._read()), daemon=True).start()
    def _read(self):
        t = time.monotonic(); P = {}
        for d in os.listdir("/proc"):
            if not d.isdigit(): continue
            try:
                s = open(f"/proc/{d}/stat").read(); r = s.rindex(")"); f = s[r + 2:].split(); m = open(f"/proc/{d}/statm").read().split(); cmd = open(f"/proc/{d}/cmdline", "rb").read().split(b"\0")[:-1]
                if not cmd: continue
                cmd = [c.decode(errors="replace") for c in cmd]; b = base(cmd[0])
                if b.startswith("python3") or b in ("bash", "sh", "env"): b = next((base(c) for c in cmd[1:] if "/" in c and not c.startswith("-")), b)
                P[int(d)] = {"pid": int(d), "name": b.split(" ")[0], "ppid": int(f[1]), "sid": int(f[3]), "ticks": int(f[11]) + int(f[12]), "mem": max(0, int(m[1]) - int(m[2])) * PAGE, "uid": os.stat(f"/proc/{d}").st_uid}
            except (OSError, ValueError, IndexError): continue
        c = [int(x) for x in open("/proc/stat").readline().split()[1:9]]; mi = {l.split(":")[0]: int(l.split()[1]) * 1024 for l in open("/proc/meminfo") if ":" in l}
        dk = sum((int(l.split()[5]) + int(l.split()[9])) * 512 for l in open("/proc/diskstats") if l.split()[2].startswith(("sd", "nvme", "vd", "mmc")) and Path("/sys/block/" + l.split()[2]).exists())
        nt = sum(int(l.split(":")[1].split()[0]) + int(l.split(":")[1].split()[8]) for l in open("/proc/net/dev").readlines()[2:] if not l.strip().startswith("lo:"))
        return {"t": t, "P": P, "busy": sum(c) - c[3] - c[4], "all": sum(c), "mi": mi, "disk": dk, "net": nt}
    def _apply(self, d):
        self._busy = False; p = self._prev; self._prev = d
        if p is None: return
        dt = max(.2, d["t"] - p["t"]); da = max(1, d["all"] - p["all"]); total = d["mi"]["MemTotal"]; used = total - d["mi"].get("MemAvailable", 0)
        for k, x in d["P"].items(): o = p["P"].get(k); x["cpu"] = max(0.0, (x["ticks"] - o["ticks"]) * 100 / da) if o else 0.0
        cpu = (d["busy"] - p["busy"]) * 100 / da; dk = max(0, d["disk"] - p["disk"]) / dt; nt = max(0, d["net"] - p["net"]) / dt; s = _T("/с")
        for k, v in (("cpu", cpu / 100), ("mem", used / total), ("disk", dk), ("net", nt)): self._h[k].append(v)
        self._sum = {"cpu": round(cpu), "mem": round(used * 100 / total), "used": human(used), "total": human(total), "disk": human(dk) + s, "net": human(nt) + s, "n": len(d["P"])}; self._make()
    def _make(self):
        if not self._prev or "cpu" not in next(iter(self._prev["P"].values()), {}): return
        P = self._prev["P"]; out = []
        if self._sec == "apps":
            G = {}; top = {}
            def owner(pid):
                if pid in top: return top[pid]
                top[pid] = None; x = P.get(pid)
                if x is None or x["uid"] != ME: return None
                up = owner(x["ppid"]); a = self._apps.get(x["name"].lower())
                top[pid] = up if up and (a is None or a["id"] == up[1]["id"]) else (pid, a) if a else None; return top[pid]
            for pid, x in P.items():
                o = owner(pid)
                if o: G.setdefault(o[0], (o[1], []))[1].append(x)
            for pid, (a, g) in G.items(): out.append({"id": f"g{pid}", "name": a["name"], "icon": a["icon"], "sub": _T("Процессов: {0}").format(len(g)) if len(g) > 1 else "", "cpu": sum(x["cpu"] for x in g), "mem": sum(x["mem"] for x in g), "pids": sorted((x["pid"] for x in g), key=lambda q: q != pid), "own": True})
        else:
            for x in P.values():
                if self._sec == "mine" and x["uid"] != ME: continue
                if x["uid"] not in self._users:
                    try: self._users[x["uid"]] = pwd.getpwuid(x["uid"]).pw_name
                    except KeyError: self._users[x["uid"]] = str(x["uid"])
                a = self._apps.get(x["name"].lower()); out.append({"id": f"p{x['pid']}", "name": x["name"], "icon": a["icon"] if a else "", "sub": f"{x['pid']}  ·  {self._users[x['uid']]}", "cpu": x["cpu"], "mem": x["mem"], "pids": [x["pid"]], "own": x["uid"] == ME})
        out.sort(key=lambda r: r["name"].lower() if self._sort == "name" else -r[self._sort])
        for r in out: r["cpuT"] = f"{r['cpu']:.1f} %"; r["memT"] = human(r["mem"]); r["again"] = time.monotonic() - self._ask.get(r["id"], -99) < 8
        self._rows = out[:400]; self.changed.emit()
    @pyqtSlot(str)
    def stop(self, rid):
        """Сначала вежливо просим закрыться. Если за несколько секунд не закрылась, вторая кнопка завершает принудительно."""
        r = next((x for x in self._rows if x["id"] == rid), None)
        if not r or os.getpid() in r["pids"]: return
        hard = r["again"]
        for p in r["pids"]:
            try: os.kill(p, signal.SIGKILL if hard else signal.SIGTERM)
            except OSError: pass
        if hard: self._ask.pop(rid, None)
        else: self._ask[rid] = time.monotonic()
        self.toast.emit((_T("{0}: завершена") if hard else _T("{0}: закрывается…")).format(r["name"])); QTimer.singleShot(400, self.poll)

if __name__ == "__main__": start("hypertasks", B / "Tasks.qml", App)
