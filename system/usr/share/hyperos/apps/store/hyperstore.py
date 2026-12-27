#!/usr/bin/env python3
"""Магазин HyperOS: каталог программ Ubuntu, установка и удаление через apt (hyper-store), обновления."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T
import json, os, re, subprocess, sys, threading
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from glassapp import Base, start
from PyQt6.QtCore import QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot

DB = Path("/var/cache/hyperos/store.json"); MINE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "hyperos/store.json"; TOOL = "/usr/local/sbin/hyper-store"
ENV = {**os.environ, "LC_ALL": "C.UTF-8"}
STARS = ["krita", "blender", "gimp", "inkscape", "kdenlive", "obs-studio", "audacity", "vlc", "telegram-desktop", "godot3", "supertuxkart", "0ad", "steam-installer", "libreoffice", "thunderbird", "darktable", "minetest", "luanti", "scratch", "tuxpaint", "musescore3", "musescore", "lmms", "ardour", "freecad", "qbittorrent", "gparted", "geany", "stellarium", "wesnoth", "supertux", "handbrake", "shotcut", "openttd", "kicad", "transmission-gtk", "discord", "gnome-boxes", "remmina", "keepassxc", "filezilla", "okteta", "foliate", "marble-qt"]
HERO = ["krita", "blender", "obs-studio", "kdenlive", "supertuxkart", "gimp", "inkscape", "telegram-desktop"]

def run(*a, t=20):
    try: return subprocess.run(a, capture_output=True, text=True, timeout=t, env=ENV).stdout
    except Exception: return ""

class App(Base):
    changed = pyqtSignal(); jobChanged = pyqtSignal(); toast = pyqtSignal(str); infoReady = pyqtSignal(str, "QVariantMap"); _load = pyqtSignal(object); _inst = pyqtSignal(object); _upd = pyqtSignal(object); _prog = pyqtSignal(str, float); _done = pyqtSignal(str, str, str); show = pyqtSignal("QVariantMap")
    def __init__(self):
        super().__init__(); self._apps = []; self._by = {}; self._have = set(); self._ups = []; self._jobs = {}; self._busy = True; self._checking = False; self._queue = []; self._lock = False
        self._load.connect(self._on_load); self._inst.connect(self._on_inst); self._upd.connect(self._on_upd); self._prog.connect(self._on_prog); self._done.connect(self._on_done); threading.Thread(target=self._work, daemon=True).start()
    def _work(self):
        db = DB if DB.exists() else MINE
        if not db.exists(): subprocess.run(["nice", "/usr/local/bin/hyper-store-index", str(MINE)], capture_output=True); db = MINE
        try: l = json.loads(db.read_text("utf-8"))
        except Exception: l = []
        self._inst.emit(self._installed()); self._load.emit(l); self._upd.emit(self._upgradable())
    @staticmethod
    def _installed(): return {p[0].split(":")[0] for p in (l.split("|") for l in run("dpkg-query", "-W", "-f=${binary:Package}|${db:Status-Status}\n").splitlines()) if len(p) == 2 and p[1] == "installed"}
    @staticmethod
    def _upgradable():
        out = []
        for l in run("apt", "list", "--upgradable", t=60).splitlines():
            m = re.match(r"([^/]+)/\S+ (\S+) \S+ \[upgradable from: (\S+)\]", l)
            if m: out.append({"pkg": m[1], "new": m[2], "old": m[3]})
        return out
    def _on_load(self, l):
        for a in l: a["iconUrl"] = QUrl.fromLocalFile(a["icon"]).toString(); self._by.setdefault(a["pkg"], a)
        self._apps = l; self._busy = False; self.changed.emit(); q = next((x for x in sys.argv[1:] if x.startswith("appstream:")), "")
        if q:
            i = q.split(":", 1)[1].strip("/").removesuffix(".desktop"); a = next((x for x in l if x["id"].removesuffix(".desktop") == i), None)
            if a: self.show.emit(self._out(a))
    def _on_inst(self, s): self._have = s; self.changed.emit()
    def _on_upd(self, l):
        for u in l: a = self._by.get(u["pkg"]); u["name"] = a["name"] if a else u["pkg"]; u["iconUrl"] = a["iconUrl"] if a else ""
        self._ups = sorted(l, key=lambda u: (not u["iconUrl"], u["name"].lower())); self._checking = False; self.changed.emit()
    def _out(self, a): return {**a, "have": a["pkg"] in self._have}
    @pyqtProperty(bool, notify=changed)
    def busy(self): return self._busy
    @pyqtProperty(bool, notify=changed)
    def checking(self): return self._checking
    @pyqtProperty("QVariantList", notify=changed)
    def updates(self): return self._ups
    @pyqtProperty("QVariantList", notify=changed)
    def hero(self): return [self._out(self._by[p]) for p in HERO if p in self._by][:6]
    @pyqtSlot(str, str, result="QVariantList")
    def find(self, cat, q):
        """Раздел или поиск. Известные программы первыми."""
        rank = {p: i for i, p in enumerate(STARS)}
        if q:
            r = []
            for a in self._apps:
                n = a["name"].lower(); s = 0 if n == q or a["pkg"] == q else 1 if n.startswith(q) else 2 if q in n else 3 if q in a["pkg"] else 4 if q in a["sum"].lower() else 9
                if s < 9: r.append((s, rank.get(a["pkg"], 99), n, a))
            r.sort(key=lambda x: x[:3]); return [self._out(x[3]) for x in r[:90]]
        if cat == "mine": return [self._out(a) for a in self._apps if a["pkg"] in self._have]
        l = [a for a in self._apps if a["cat"] == cat] if cat != "stars" else [a for a in self._apps if a["pkg"] in rank]
        return [self._out(a) for a in sorted(l, key=lambda a: (rank.get(a["pkg"], 99), a["name"].lower()))[:240]]
    @pyqtSlot(str, result=bool)
    def have(self, pkg): return pkg in self._have
    @pyqtSlot(str)
    def info(self, pkg):
        def work():
            t = run("apt-cache", "show", "--no-all-versions", pkg); g = lambda k: (re.search(rf"^{k}: (.+)$", t, re.M) or [0, ""])[1]; r = {_T("Версия"): g("Version")}
            for k, n, d in (("Size", _T("Загрузка"), 1e6), ("Installed-Size", _T("На диске"), 1e3)):
                if g(k).isdigit(): r[n] = _T("{0:.0f} МБ").format(int(g(k)) / d) if int(g(k)) / d >= 1 else _T("меньше 1 МБ")
            self.infoReady.emit(pkg, r)
        threading.Thread(target=work, daemon=True).start()
    @pyqtProperty("QVariantMap", notify=jobChanged)
    def jobs(self): return self._jobs
    @pyqtSlot(str, str)
    def act(self, what, pkg):
        if pkg in self._jobs: return
        self._jobs[pkg] = -1.0; self._queue.append((what, pkg)); self.jobChanged.emit(); self._next()
    def _next(self):
        if self._lock or not self._queue: return
        self._lock = True; what, pkg = self._queue.pop(0)
        def work():
            free = subprocess.run(["sudo", "-n", "true"], capture_output=True).returncode == 0
            a = (["sudo", "-n"] if free else ["pkexec"]) + [TOOL, what] + ([] if pkg == "*" else [pkg]); err = ""
            try:
                p = subprocess.Popen(a, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, errors="replace", env=ENV); tail = []; th = threading.Thread(target=lambda: tail.extend(p.stderr.read().splitlines()[-15:]), daemon=True); th.start(); dl = False
                for l in p.stdout:
                    m = re.match(r"(dlstatus|pmstatus):[^:]*:([\d.]+):", l)
                    if m: dl = dl or m[1] == "dlstatus"; v = float(m[2]) / 100; self._prog.emit(pkg, v * 0.6 if m[1] == "dlstatus" else (0.6 + v * 0.4 if dl else v))
                p.wait(); th.join(2); t = "\n".join(tail)
                if p.returncode in (126, 127) and not free: err = _T("отмена")
                elif p.returncode == 7: err = _T("Эта программа нужна системе")
                elif p.returncode: err = _T("Нет связи с интернетом") if "Could not resolve" in t or "Failed to fetch" in t else _T("Нет места на диске") if "enough free space" in t or "No space left" in t else _T("Пакет не найден: обновите каталог") if "Unable to locate" in t or "no installation candidate" in t else _T("Не получилось"); print(t, file=sys.stderr)
            except OSError as e: err = str(e)
            self._inst.emit(self._installed())
            if what == "update": self._upd.emit(self._upgradable())
            self._done.emit(what, pkg, err)
        threading.Thread(target=work, daemon=True).start()
    def _on_prog(self, pkg, v):
        if pkg in self._jobs: self._jobs[pkg] = max(self._jobs[pkg], min(1.0, v)); self.jobChanged.emit()
    def _on_done(self, what, pkg, err):
        self._jobs.pop(pkg, None); self._lock = False; self.jobChanged.emit(); n = self._by.get(pkg, {}).get("name", "")
        if err != _T("отмена"): self.toast.emit(err or {"install": _T("{0}: установлено").format(n), "remove": _T("{0}: удалено").format(n), "refresh": _T("Каталог обновлён")}.get(what, _T("Всё обновлено")))
        if what == "refresh": self._busy = True; self.changed.emit(); self._by = {}; threading.Thread(target=self._work, daemon=True).start()
        self._next()
    @pyqtSlot()
    def refresh(self): self._checking = True; self.changed.emit(); self.act("refresh", "*")
    @pyqtSlot()
    def updateAll(self): self.act("update", "*")
    @pyqtSlot(str)
    def launch(self, desk): subprocess.Popen(["gtk-launch", desk], start_new_session=True, stderr=subprocess.DEVNULL)
    @pyqtSlot(str)
    def web(self, u):
        if u.startswith(("https://", "http://")): subprocess.Popen(["xdg-open", u], start_new_session=True)

if __name__ == "__main__": start("hyperstore", Path(__file__).with_name("Store.qml"), App)
