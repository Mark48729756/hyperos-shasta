#!/usr/bin/env python3
"""Spotlight HyperOS (Alt+Space / Meta+Space): приложения, файлы, калькулятор, настройки, веб.
`--apps` показывает сетку всех приложений (Launchpad). Команды запускаются списком аргументов, без shell.
Процесс один на сеанс и живёт в фоне: окна готовы заранее и показываются сразу. Повторный запуск только просит его открыть или закрыть окно."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T, install
import shutil, ast, json, operator, os, shlex, signal, subprocess, sys, time
from pathlib import Path
from PyQt6.QtCore import QFileSystemWatcher, QMetaObject, QObject, QTimer, QUrl, pyqtClassInfo, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtDBus import QDBus, QDBusAbstractAdaptor, QDBusConnection, QDBusMessage
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from common import APP_DIRS, Blur, SquircleIcons, get_scale, is_dark, list_apps, setup_icons, wallpaper_path

LP = Path.home() / ".config/hyperos/launchpad.json"
DOCK = Path.home() / ".config/hyperdock.json"
OFFICE = []
DOCK_DEFAULT_PINS = ["hyperfinder", "hyperlaunchpad", "firefox", "org.kde.kmail2", "hyperphotos", "hypernotes",
                     "hypermusic", "hyperstore", "hypersettings", "org.kde.konsole"]
SETTINGS = Path(__file__).resolve().parents[1] / "settings/hypersettings.py"
PANES = [("Wi-Fi", "wifi"), ("Bluetooth", "bluetooth"), (_T("Дисплеи"), "display"), (_T("Звук"), "sound"), (_T("Обои"), "wallpaper"),
         (_T("Внешний вид"), "appearance"), ("Dock", "dock"), (_T("Конфиденциальность и безопасность"), "security"),
         (_T("Обновление ПО"), "update"), (_T("Основные"), "about")]
OPS = {ast.Add: operator.add, ast.Sub: operator.sub, ast.Mult: operator.mul, ast.Div: operator.truediv,
       ast.Pow: operator.pow, ast.Mod: operator.mod, ast.USub: operator.neg, ast.UAdd: operator.pos}

def calc(expr):
    """Безопасный калькулятор: только числа и арифметика (никакого eval)."""
    def ev(n):
        if isinstance(n, ast.Expression): return ev(n.body)
        if isinstance(n, ast.Constant) and isinstance(n.value, (int, float)): return n.value
        if isinstance(n, ast.BinOp) and type(n.op) in OPS:
            if isinstance(n.op, ast.Pow) and abs(ev(n.right)) > 100: raise ValueError
            return OPS[type(n.op)](ev(n.left), ev(n.right))
        if isinstance(n, ast.UnaryOp) and type(n.op) in OPS: return OPS[type(n.op)](ev(n.operand))
        raise ValueError
    try:
        e = expr.replace(",", ".").replace("×", "*").replace("÷", "/").replace("^", "**")
        if not any(c in e for c in "+-*/%") : return None
        r = ev(ast.parse(e, mode="eval")); return f"{r:.10g}"
    except Exception: return None

class Backend(QObject):
    results = pyqtSignal()
    closeMe = pyqtSignal()
    shownChanged = pyqtSignal(bool)
    lpChanged = pyqtSignal()
    def __init__(self, grid):
        super().__init__(); self.grid = grid; self.apps = list_apps(); self._r = []; self._items = []; self._hid = []; self._lp = {}
        if grid: self._lp = self._load_lp(); self._build()
    def _load_lp(self):
        try: d = json.loads(LP.read_text(encoding="utf-8"))
        except Exception: d = {}
        if not isinstance(d, dict): d = {}
        if not isinstance(d.get("order"), list): d["order"] = []
        if not isinstance(d.get("folders"), dict): d["folders"] = {}
        if not isinstance(d.get("hidden"), list): d["hidden"] = []
        d["folders"] = {k: v for k, v in d["folders"].items() if isinstance(v, dict) and isinstance(v.get("apps"), list)}
        for f in d["folders"].values(): f.setdefault("name", _T("Папка"))
        if not isinstance(d.get("officeKnown"), list): d["officeKnown"] = []
        ids = {a["id"] for a in self.apps}
        fresh = [i for i, _ in OFFICE if i in ids and i not in d["officeKnown"] and i not in d["hidden"]]
        if fresh:
            have = {x for f in d["folders"].values() for x in f["apps"]}; f = d["folders"].get("office")
            if f is not None: f["apps"] += [i for i in fresh if i not in have]
            elif "office" not in d.get("seeded", []):
                d["folders"]["office"] = {"name": _T("Офис"), "apps": [i for i in fresh if i not in have]}
                d["order"] = [x for x in d["order"] if x[2:] not in fresh] + ["d:office"]; d["seeded"] = d.get("seeded", []) + ["office"]
            d["officeKnown"] += fresh
        return d
    def _save_lp(self):
        try:
            LP.parent.mkdir(parents=True, exist_ok=True)
            tmp = LP.with_suffix(".tmp"); tmp.write_text(json.dumps(self._lp, ensure_ascii=False), encoding="utf-8"); tmp.replace(LP)
        except OSError: pass
    def _build(self):
        by = {a["id"]: a for a in self.apps}; lp = self._lp; fs = lp["folders"]
        for fid in list(fs):
            fs[fid]["apps"] = [x for x in dict.fromkeys(fs[fid]["apps"]) if x in by]
            if not fs[fid]["apps"]: del fs[fid]
        hidden = [x for x in dict.fromkeys(lp["hidden"]) if x in by]; lp["hidden"] = hidden
        infold = {x for f in fs.values() for x in f["apps"]}; hs = set(hidden); order = []; seen = set()
        for t in lp["order"]:
            k, _, v = str(t).partition(":")
            if t in seen: continue
            if k == "a" and v in by and v not in infold and v not in hs: order.append(t); seen.add(t)
            elif k == "d" and v in fs: order.append(t); seen.add(t)
        for a in self.apps:
            t = "a:" + a["id"]
            if a["id"] not in infold and a["id"] not in hs and t not in seen: order.append(t)
        lp["order"] = order; items = []
        for t in order:
            k, _, v = t.partition(":")
            if k == "a": items.append({"kind": "app", "id": v, "tok": t, "title": by[v]["name"], "icon": by[v]["icon"], "apps": []})
            else: items.append({"kind": "folder", "id": v, "tok": t, "title": fs[v]["name"], "icon": "",
                                "apps": [{"id": x, "title": by[x]["name"], "icon": by[x]["icon"]} for x in fs[v]["apps"]]})
        self._items = items
        self._hid = [{"kind": "app", "id": x, "tok": "a:" + x, "title": by[x]["name"], "icon": by[x]["icon"], "apps": []} for x in hidden]
    def _commit(self): self._save_lp(); self._build(); self.lpChanged.emit()
    def _dissolve(self, fid):
        o = self._lp["order"]; f = self._lp["folders"].pop(fid, None)
        if f is None: return
        t = "d:" + fid
        if t in o: i = o.index(t); o[i:i + 1] = ["a:" + x for x in f["apps"]]
    @pyqtProperty(list, notify=lpChanged)
    def items(self): return self._items
    @pyqtProperty(list, notify=lpChanged)
    def hiddenApps(self): return self._hid
    @pyqtSlot(str, result="QVariantList")
    def flat(self, q):
        ql = q.strip().lower(); hs = set(self._lp.get("hidden", []))
        return [{"kind": "app", "id": a["id"], "tok": "a:" + a["id"], "title": a["name"], "icon": a["icon"], "apps": []}
                for a in self.apps if a["id"] not in hs and (ql in a["name"].lower() or ql in a["keywords"])]
    @pyqtSlot(str)
    def launchApp(self, aid): self._launch(aid); self.closeMe.emit()
    @pyqtSlot(str, int)
    def moveItem(self, tok, before):
        o = self._lp["order"]
        if tok not in o: return
        s0 = o.index(tok); o.pop(s0)
        if before > s0: before -= 1
        o.insert(max(0, min(before, len(o))), tok); self._commit()
    @pyqtSlot(str, str, result=str)
    def mergeInto(self, src, dst):
        """Перетащили приложение на другое приложение (-> новая папка) или на папку (-> добавить в неё)."""
        o = self._lp["order"]; fs = self._lp["folders"]
        if not src.startswith("a:") or src == dst or src not in o or dst not in o: return ""
        aid = src[2:]
        if dst.startswith("d:"):
            fid = dst[2:]
            if fid not in fs: return ""
            fs[fid]["apps"].append(aid); o.remove(src)
        else:
            fid = "f%d" % int(time.time() * 1000)
            fs[fid] = {"name": _T("Папка"), "apps": [dst[2:], aid]}
            o[o.index(dst)] = "d:" + fid; o.remove(src)
        self._commit(); return fid
    @pyqtSlot(str, str)
    def renameFolder(self, fid, name):
        f = self._lp["folders"].get(fid)
        if f is None: return
        n = name.strip()[:40] or _T("Папка")
        if n != f.get("name"): f["name"] = n; self._commit()
    @pyqtSlot(str)
    def dissolveFolder(self, fid): self._dissolve(fid); self._commit()
    @pyqtSlot(str, str)
    def removeFromFolder(self, fid, aid):
        f = self._lp["folders"].get(fid); o = self._lp["order"]
        if f is None or aid not in f["apps"]: return
        f["apps"].remove(aid); t = "d:" + fid
        o.insert((o.index(t) if t in o else len(o) - 1) + 1, "a:" + aid)
        if len(f["apps"]) < 2: self._dissolve(fid)
        self._commit()
    @pyqtSlot(str, str, int)
    def moveInFolder(self, fid, aid, before):
        f = self._lp["folders"].get(fid)
        if f is None or aid not in f["apps"]: return
        a = f["apps"]; s0 = a.index(aid); a.pop(s0)
        if before > s0: before -= 1
        a.insert(max(0, min(before, len(a))), aid); self._commit()
    @pyqtSlot(str)
    def hideApp(self, aid):
        """«Убрать из «Программ»»: само приложение не удаляется, вернуть можно через «Скрытые»."""
        fs = self._lp["folders"]
        for fid in list(fs):
            if aid in fs[fid]["apps"]:
                fs[fid]["apps"].remove(aid)
                if len(fs[fid]["apps"]) < 2: self._dissolve(fid)
        if "a:" + aid in self._lp["order"]: self._lp["order"].remove("a:" + aid)
        if aid not in self._lp["hidden"]: self._lp["hidden"].append(aid)
        self._commit()
    @pyqtSlot(str)
    def unhideApp(self, aid):
        if aid in self._lp["hidden"]: self._lp["hidden"].remove(aid)
        self._commit()
    @pyqtSlot(str)
    def addToDock(self, aid):
        try: cur = json.loads(DOCK.read_text(encoding="utf-8")); cur = {"pins": cur} if isinstance(cur, list) else cur
        except Exception: cur = {}
        if not isinstance(cur, dict): cur = {}
        pins = [p for p in cur.get("pins", DOCK_DEFAULT_PINS) if isinstance(p, str)]
        if aid in pins: return
        pins.append(aid); cur["pins"] = pins
        try:
            DOCK.parent.mkdir(parents=True, exist_ok=True)
            tmp = DOCK.with_suffix(".tmp"); tmp.write_text(json.dumps(cur), encoding="utf-8"); tmp.replace(DOCK)
        except OSError: pass
    @pyqtSlot(str, result=bool)
    def addToDesktop(self, aid):
        """Ярлык программы на рабочем столе. Копия, а не ссылка: её можно двигать и удалять."""
        src = next((Path(d) / f"{aid}.desktop" for d in APP_DIRS if (Path(d) / f"{aid}.desktop").is_file()), None)
        if src is None: return False
        try: d = Path(subprocess.run(["xdg-user-dir", "DESKTOP"], capture_output=True, text=True, timeout=3).stdout.strip() or Path.home() / "Desktop")
        except Exception: d = Path.home() / "Desktop"
        try: d.mkdir(parents=True, exist_ok=True); shutil.copyfile(src, d / src.name); (d / src.name).chmod(0o755); return True
        except OSError: return False
    def _launch(self, aid):
        x = next((x for x in self.apps if x["id"] == aid), None)
        if x is None: return
        try: subprocess.Popen(["gtk-launch", aid] if _has("gtk-launch") else shlex.split(x["exec"].split("%")[0]), start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except Exception: pass
    @pyqtSlot(bool)
    def setShown(self, on): self.shownChanged.emit(on)
    @staticmethod
    def row(kind, title, sub, icon, arg): return {"kind": kind, "title": title, "sub": sub, "icon": icon, "arg": arg}
    @pyqtProperty(list, notify=results)
    def rows(self): return self._r
    lookChanged = pyqtSignal()
    @pyqtProperty("QVariantMap", notify=lookChanged)
    def look(self): return LOOK
    @pyqtProperty(bool, constant=True)
    def isGrid(self): return self.grid
    @pyqtProperty(str, constant=True)
    def wallpaper(self): return wallpaper_path()
    @pyqtProperty(float, constant=True)
    def scale(self): return get_scale()
    @pyqtSlot(str)
    def search(self, q):
        q = q.strip(); ql = q.lower(); out = []
        if not q: self._r = []; self.results.emit(); return
        c = calc(q)
        if c is not None: out.append(self.row("calc", c, f"{q} =", "accessories-calculator", c))
        app = [a for a in self.apps if ql in a["name"].lower() or ql in a["keywords"]]
        app.sort(key=lambda a: (not a["name"].lower().startswith(ql), a["name"].lower()))
        out += [self.row("app", a["name"], _T("Приложение"), a["icon"], a["id"]) for a in app[:6]]
        out += [self.row("pane", n, _T("Системные настройки"), "preferences-system", k) for n, k in PANES if ql in n.lower()][:3]
        try:
            f = subprocess.run(["plocate", "-i", "-l", "8", "-b", "--", q], capture_output=True, text=True, timeout=0.5).stdout.splitlines()
            home = str(Path.home())
            out += [self.row("file", os.path.basename(p), p.replace(home, "~"), "text-x-generic", p) for p in f if p.startswith(home) and "/." not in p][:6]
        except Exception: pass
        out.append(self.row("web", _T("Искать «{0}» в интернете").format(q), "DuckDuckGo", "internet-web-browser", q))
        self._r = out; self.results.emit()
    @pyqtSlot(int)
    def activate(self, i):
        if not 0 <= i < len(self._r): return
        r = self._r[i]; k, a = r["kind"], r["arg"]
        try:
            if k == "app":
                x = next(x for x in self.apps if x["id"] == a)
                subprocess.Popen(["gtk-launch", a] if _has("gtk-launch") else shlex.split(x["exec"].split("%")[0]), start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            elif k == "pane": subprocess.Popen([sys.executable, str(SETTINGS), a], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            elif k == "file": subprocess.Popen(["xdg-open", a], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            elif k == "web": subprocess.Popen(["xdg-open", "https://duckduckgo.com/?q=" + QUrl.toPercentEncoding(a).data().decode()], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            elif k == "calc": QGuiApplication.clipboard().setText(a)
        except Exception: pass
        self.closeMe.emit()

def _has(c): return any((Path(p) / c).exists() for p in os.environ.get("PATH", "").split(":"))

SVC = "org.hyperos.Launchpad"

def call(service, path, iface, method, *args, wait=False):
    m = QDBusMessage.createMethodCall(service, path, iface, method); m.setArguments(list(args)); bus = QDBusConnection.sessionBus()
    if wait: return bus.call(m, QDBus.CallMode.Block, 1500).type() != QDBusMessage.MessageType.ErrorMessage
    bus.send(m); return True

LOOK = {}
def read_look():
    """Вид значков: тот же, что у дока, включая стиль, заданный отдельной программе."""
    try: d = json.loads(DOCK.read_text()); d = d if isinstance(d, dict) else {}
    except Exception: d = {}
    st = d.get("iconStyle") or "auto"; dark = is_dark(); auto = "dark" if dark else "default"
    return {"style": auto if st == "auto" else st, "tint": d.get("iconTint") or "#0a84ff", "own": {k: (auto if v == "auto" else v) for k, v in (d.get("iconOverrides") or {}).items()}, "dark": dark}

def signature():
    """От чего зависит готовое окно: набор программ, вид значков, тема, масштаб, обои. Изменилось - незаметно перезапускаемся."""
    out = []
    for d in APP_DIRS:
        try: out.append(Path(d).stat().st_mtime_ns)
        except OSError: out.append(0)
    try: d = json.loads(DOCK.read_text()); d = d if isinstance(d, dict) else {}
    except Exception: d = {}
    return (*out, get_scale(), wallpaper_path())

class Host(QObject):
    def __init__(self):
        super().__init__(); self.v = {}; self.sig = signature(); self.last = {}
        LOOK.update(read_look()); self.w = QFileSystemWatcher(self); self.w.directoryChanged.connect(self.relook); self.w.fileChanged.connect(self.relook); self.arm()
        self.t = QTimer(self); self.t.timeout.connect(self.refresh); self.t.start(3000)
    def arm(self):
        """Файлы настроек заменяют целиком, поэтому следим и за папкой, и за самими файлами."""
        c = Path.home() / ".config"; want = [str(p) for p in (c, DOCK, c / "kdeglobals") if p.exists()]; have = set(self.w.files() + self.w.directories()); new = [p for p in want if p not in have]
        if new: self.w.addPaths(new)
    def relook(self, *_):
        self.arm(); n = read_look()
        if n != LOOK: LOOK.clear(); LOOK.update(n); [v[2].lookChanged.emit() for v in self.v.values()]
    def view(self, kind):
        if kind in self.v: return self.v[kind][0]
        eng = QQmlApplicationEngine(); eng.addImageProvider("theme", SquircleIcons())
        be = Backend(kind == "apps"); bl = Blur("hyperspotlight"); ctx = eng.rootContext()
        ctx.setContextProperty("backend", be); ctx.setContextProperty("blur", bl)
        eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Spotlight.qml"))))
        if not eng.rootObjects(): return None
        w = eng.rootObjects()[0]; bl.win = w; self.v[kind] = (w, eng, be, bl)
        if kind == "apps": be.shownChanged.connect(lambda on: call("org.hyperos.Dock", "/Dock", "org.hyperos.Dock", "Cover", on))
        return w
    def open(self, kind):
        return kind in self.v and bool(self.v[kind][0].property("up"))
    def toggle(self, kind):
        now = time.monotonic()
        if now - self.last.get(kind, 0) < 0.35: return
        self.last[kind] = now; other = "spot" if kind == "apps" else "apps"
        if self.open(other): QMetaObject.invokeMethod(self.v[other][0], "leave")
        w = self.view(kind)
        if w is not None: QMetaObject.invokeMethod(w, "leave" if self.open(kind) else "present")
    def refresh(self):
        if self.open("apps") or self.open("spot"): return
        if signature() != self.sig: os.execv(sys.executable, [sys.executable, os.path.abspath(__file__), "--hidden"])

@pyqtClassInfo("D-Bus Interface", SVC)
class Adaptor(QDBusAbstractAdaptor):
    @pyqtSlot(str)
    def Toggle(self, kind): QTimer.singleShot(0, lambda: self.parent().toggle("apps" if kind == "apps" else "spot"))

if __name__ == "__main__":
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hyperspotlight"); app.setQuitOnLastWindowClosed(False); setup_icons()
    kind = "apps" if "--apps" in sys.argv else "spot"; hidden = "--hidden" in sys.argv; bus = QDBusConnection.sessionBus()
    signal.signal(signal.SIGTERM, signal.SIG_DFL)
    if not bus.registerService(SVC):
        if not hidden: call(SVC, "/Launchpad", SVC, "Toggle", kind, wait=True)
        sys.exit(0)
    host = Host(); ad = Adaptor(host); bus.registerObject("/Launchpad", host, QDBusConnection.RegisterOption.ExportAdaptors)
    if hidden: host.view("apps"); QTimer.singleShot(1500, lambda: host.view("spot"))
    else: host.toggle(kind); QTimer.singleShot(2500, lambda: host.view("spot" if kind == "apps" else "apps"))
    sys.exit(app.exec())
