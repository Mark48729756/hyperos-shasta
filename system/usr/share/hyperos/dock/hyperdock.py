#!/usr/bin/env python3
"""HyperDock: плавающая стеклянная капсула, всегда видна, увеличение выключено по умолчанию.
Настройки: ~/.config/hyperdock.json  {"pins": [...], "showRunning": true, "autohide": false, "magnification": false, "size": 80, ...}
Файл отслеживается: изменения из «Системных настроек» применяются сразу, без перезапуска дока.
Закреплённые приложения слева от разделителя; открытые, но не закреплённые, справа от него (ПКМ -> «Оставить в доке»).
Список окон присылает KWin-скрипт hyperwindows по D-Bus (org.hyperos.Dock); без него остаётся проверка через pgrep."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T, install
import json, os, queue, shlex, subprocess, sys, tempfile, threading, time
from pathlib import Path
from PyQt6.QtCore import QFileSystemWatcher, QObject, QTimer, QUrl, pyqtClassInfo, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtDBus import QDBus, QDBusAbstractAdaptor, QDBusConnection, QDBusMessage
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
import sys as _s; _s.path.insert(0, str(Path(__file__).resolve().parent.parent))
from common import app_name, TRASH_FILES, SquircleIcons, blur_rects, glass_area, glass_installed, glass_state, is_dark, set_blur_region, set_x11_cardinals, setup_icons, trash_full, trash_icon_path, wallpaper_path

CFG = Path.home() / ".config/hyperdock.json"
FINDER = str(Path(__file__).resolve().parents[1] / "apps/finder/hyperfinder.py")
DEFAULTS = {"pins": ["hyperfinder", "hyperlaunchpad", "firefox", "org.kde.kmail2", "hyperphotos", "hypernotes",
                     "hypermusic", "hyperstore", "hypersettings", "org.kde.konsole"],
            "autohide": False, "reserveSpace": True, "smartHide": False, "magnification": True, "size": 80, "magStrength": 0.7, "speed": 1.0, "showRunning": True,
            "iconStyle": "auto", "iconTint": "#0a84ff", "iconOverrides": {},
            "autoSize": True}
DIRS = [Path.home() / ".local/share/applications", Path("/usr/share/applications"),
        Path("/var/lib/flatpak/exports/share/applications"), Path.home() / ".local/share/flatpak/exports/share/applications"]
KW = "org.kde.KWin"
WIN_SCRIPT = "/usr/share/kwin/scripts/hyperwindows/contents/code/main.js"
SKIP_CLASSES = ("ksplashqml", "hyperdim", "hypergate", "hyperdock", "hypermenu", "hypercontrol", "hyperpower", "hyperspotlight", "hypershot", "hyperabout", "hyperquicklook", "hyperfaceid", "plasmashell", "org.kde.plasmashell", "krunner",
                "kwin", "ksmserver", "org.kde.polkit", "polkit", "xwaylandvideobridge")
LOG = Path.home() / ".cache/hyperdock.log"

def log(msg):
    try:
        LOG.parent.mkdir(parents=True, exist_ok=True)
        with LOG.open("a") as f: f.write(time.strftime("%H:%M:%S ") + str(msg) + "\n")
    except OSError: pass

def dbus_call(service, path, iface, method, *args, timeout=1500):
    """Вызов метода на сессионной шине без внешних утилит. Возвращает первый результат, True или None при ошибке."""
    try:
        msg = QDBusMessage.createMethodCall(service, path, iface, method)
        if args: msg.setArguments(list(args))
        rep = QDBusConnection.sessionBus().call(msg, QDBus.CallMode.Block, timeout)
        if rep.type() == QDBusMessage.MessageType.ErrorMessage: return None
        a = rep.arguments(); return a[0] if a else True
    except Exception as e:
        log(f"dbus {method}: {e}"); return None

def load_settings():
    s = dict(DEFAULTS)
    try:
        d = json.loads(CFG.read_text())
        s.update({"pins": d} if isinstance(d, list) else d)
        if isinstance(s.get("pins"), list): s["pins"] = ["hypernotes" if p in ("org.kde.kate", "kate") and "hypernotes" not in s["pins"] else p for p in s["pins"]]
    except Exception: pass
    return s

def read_desktop(app_id):
    for d in DIRS:
        f = d / f"{app_id}.desktop"
        if f.exists():
            kv = {}
            for line in f.read_text(errors="ignore").splitlines():
                if line.startswith("["):
                    if kv: break
                    continue
                if "=" in line: k, v = line.split("=", 1); kv.setdefault(k, v)
            return kv
    return None

def new_window_exec(app_id):
    for d in DIRS:
        f = d / f"{app_id}.desktop"
        if not f.exists(): continue
        group = ""
        for line in f.read_text(errors="ignore").splitlines():
            if line.startswith("["): group = line.lower()
            elif line.startswith("Exec=") and group.startswith("[desktop action") and "new" in group and "window" in group and "private" not in group:
                return line[5:]
        return None
    return None

class Index:
    """Сопоставление окна с .desktop файлом: по имени файла, StartupWMClass и имени программы."""
    def __init__(self): self.map = {}; self.build()
    def build(self):
        m = {}
        for d in DIRS:
            if not d.is_dir(): continue
            for f in sorted(d.glob("*.desktop")):
                kv = read_desktop(f.stem)
                if not kv or kv.get("Type", "Application") != "Application": continue
                keys = {f.stem.lower(), f.stem.lower().split(".")[-1]}
                if kv.get("StartupWMClass"): keys.add(kv["StartupWMClass"].lower())
                try:
                    cmd = shlex.split(kv.get("Exec", "").split("%")[0])
                    if cmd:
                        b = os.path.basename(cmd[-1]); b = b.rsplit(".", 1)[0] if b.endswith((".py", ".sh")) else b
                        if b.lower() not in ("python3", "python", "env", "sh", "bash", "flatpak", "true", ""): keys.add(b.lower())
                except ValueError: pass
                for k in keys: m.setdefault(k, f.stem)
        self.map = m
    def resolve(self, w):
        for c in (w.get("df"), w.get("cls"), w.get("name")):
            n = str(c or "").lower().removesuffix(".desktop").removesuffix(".py").removesuffix(".sh")
            if not n: continue
            for k in (n, n.split(".")[-1]):
                if k in self.map: return self.map[k]
        n = str(w.get("cls") or w.get("name") or "").lower()
        return "win:" + n if n else None

SEPTOKEN = "@sep"
SEP = {"sep": True, "id": "", "name": "", "icon": "", "exec": "", "running": False, "pinned": False, "canPin": False, "wins": 0}

class Backend(QObject):
    changed = pyqtSignal()
    cfgChanged = pyqtSignal()
    coveredChanged = pyqtSignal()
    blurChanged = pyqtSignal()
    _checked = pyqtSignal(object, object)
    _lost = pyqtSignal()
    def __init__(self):
        super().__init__(); self._s = load_settings(); self._mt = self._mtime(); self._idx = Index()
        self._wins = []; self._apps = []; self._sig = None; self._last = 0.0; self._seen = []; self._pg = {}; self._n = 0
        self._pad = False; self._covered = False; self._sig_w = None; self._blur_on = True; self._glass_on = glass_installed(); self._gmiss = self._bmiss = 0
        self._scripts = threading.Lock(); self._cmd = self._worker(); self._chk = self._worker(); self._checked.connect(self._on_checked); self._lost.connect(lambda: self.set_pad(False))
        self._tfull = trash_full(); self._tdark = is_dark(); 
        self.rebuild()
        self.tt = QTimer(self); self.tt.timeout.connect(self.check_trash); self.tt.start(3000)
        self.t = QTimer(self); self.t.timeout.connect(self.scan); self.t.start(2500)
        self.w = QTimer(self); self.w.timeout.connect(self.reload); self.w.start(5000)
        self._deb = QTimer(self); self._deb.setSingleShot(True); self._deb.timeout.connect(self.reload)
        self.fw = QFileSystemWatcher(self); self._watch(); self.fw.directoryChanged.connect(self._poke); self.fw.fileChanged.connect(self._poke)
        self.k = QTimer(self); self.k.timeout.connect(self.ensure_script); self.k.start(5000)
        QTimer.singleShot(1500, self.ensure_script); QTimer.singleShot(3000, self.ensure_genie); QTimer.singleShot(20000, self.ensure_genie)
        QTimer.singleShot(90000, self._idx.build)
    @staticmethod
    def _worker():
        q = queue.Queue()
        def loop():
            while True:
                fn = q.get()
                try: fn()
                except Exception as e: log(f"фон: {e}")
        threading.Thread(target=loop, daemon=True).start(); return q
    def _watch(self):
        for p in (CFG.parent, CFG, TRASH_FILES):
            if p.exists() and str(p) not in self.fw.files() + self.fw.directories(): self.fw.addPath(str(p))
    def _poke(self, p):
        self._watch()
        if p == str(TRASH_FILES): self.check_trash()
        else: self._deb.start(70)
    def check_trash(self):
        """Значок Корзины: пустая/полная сразу после удаления/очистки; светлая/тёмная вместе с темой (тема проверяется раз в 3 с)."""
        f = trash_full(); d = is_dark(); self._watch()
        if f != self._tfull or d != self._tdark: self._tfull, self._tdark = f, d; self.rebuild()
    def _mtime(self):
        try: return CFG.stat().st_mtime_ns
        except OSError: return 0
    def reload(self):
        m = self._mtime()
        if m != self._mt: self._mt = m; self._s = load_settings(); self.rebuild(); self.cfgChanged.emit()
    @property
    def have_kwin(self): return time.time() - self._last < 30
    def on_windows(self, js):
        try: lst = json.loads(js)
        except ValueError: return
        self._wins = [w for w in lst if isinstance(w, dict) and not str(w.get("cls", "")).lower().startswith(SKIP_CLASSES)];
        self._stack = self._wins; ids = {w.get("id") for w in self._wins}; self._ord = [i for i in getattr(self, "_ord", []) if i in ids]
        for w in self._wins:
            if w.get("id") not in self._ord: self._ord.append(w.get("id"))
        self._wins = sorted(self._wins, key=lambda w: self._ord.index(w.get("id")))
        self._last = time.time()
        sig = tuple((w.get("id"), w.get("df"), w.get("cls"), bool(w.get("min")), bool(w.get("act"))) for w in self._wins)
        if sig != self._sig_w: self._sig_w = sig; self.rebuild()
        cov = self._pad or any(w.get("full") and w.get("act") and not w.get("min") for w in self._wins) or self._smart_covered()
        if cov != self._covered:
            self._covered = cov; self.coveredChanged.emit()
            QTimer.singleShot(700, self.reblur)
    def set_pad(self, on):
        self._pad = bool(on); full = any(w.get("full") and w.get("act") and not w.get("min") for w in self._wins); cov = self._pad or full or self._smart_covered()
        if cov != self._covered: self._covered = cov; self.coveredChanged.emit()
    def _smart_covered(self):
        """Умное скрытие: true, если развёрнутое окно этого рабочего стола перекрывает капсулу дока по горизонтали и заходит в зону дока снизу."""
        win = getattr(self, "win", None)
        if win is None or not self._s.get("smartHide", False): return False
        try:
            scr = win.screen().geometry()
            size = int(self._s.get("size", 80)); zone = size + 28
            top = scr.bottom() - zone
            bx, bw = getattr(self, "_blurkey", (0, 0, 0, 0, 0))[0:3:2] if getattr(self, "_blurkey", None) else (0, 0)
            if bw > 0: cx0, cx1 = win.x() + bx, win.x() + bx + bw
            else: cx0, cx1 = scr.x() + scr.width() // 4, scr.x() + scr.width() * 3 // 4
            for w in self._wins:
                if w.get("min") or not w.get("cur", True): continue
                x, y, gw, gh = (int(w.get(k, 0)) for k in ("x", "y", "gw", "gh"))
                if gw <= 0 or gh <= 0: continue
                if y + gh > top and x < cx1 and x + gw > cx0: return True
        except Exception as e: log(f"smart_covered: {e}")
        return False
    def reblur(self):
        a = getattr(self, "_blurargs", None)
        if a: self._blurt = 0; self.setBlur(*a)
    @pyqtProperty(bool, notify=coveredChanged)
    def coveredByFullscreen(self): return self._covered
    def entry(self, i, kv, running, pinned, ws):
        return {"sep": False, "id": i, "name": app_name(kv, i), "icon": kv.get("Icon", i), "exec": kv.get("Exec", ""),
                "running": running, "pinned": pinned, "canPin": not i.startswith("win:") and i not in ("downloads", "trash"), "wins": len(ws),
                "wl": [{"id": str(w.get("id", "")), "t": str(w.get("cap", ""))[:60], "m": bool(w.get("min"))} for w in ws[:8]]}
    @pyqtSlot(float, float, float, float)
    def setMask(self, x, y, w, h):
        from PyQt6.QtGui import QRegion
        win = getattr(self, "maskwin", None); r = (int(x), int(y), int(w), int(h))
        if win is not None and r != getattr(self, "_mask", None): self._mask = r; win.setMask(QRegion(*r))
    def rebuild(self):
        pins = [p for p in self._s.get("pins", []) if isinstance(p, str)]
        byapp = {}
        for w in self._wins:
            if str(w.get("cls", "")).lower().startswith(SKIP_CLASSES): continue
            k = self._idx.resolve(w)
            if k: byapp.setdefault(k, []).append(w)
        self._by = byapp
        apps = []; user_sep = SEPTOKEN in pins
        for pid in pins:
            if pid == SEPTOKEN:
                if not (apps and apps[-1].get("sep")): apps.append(dict(SEP))
                continue
            kv = read_desktop(pid)
            if not kv: continue
            ws = byapp.get(pid, [])
            apps.append(self.entry(pid, kv, bool(ws) or (not self.have_kwin and self._pg.get(pid, False)), True, ws))
        if not user_sep: apps.append(dict(SEP))
        extra = []
        if self._s.get("showRunning", True):
            for k in byapp:
                if k not in self._seen: self._seen.append(k)
            self._seen = [k for k in self._seen if k in byapp]
            for k in self._seen:
                if k in pins: continue
                ws = byapp[k]; kv = read_desktop(k) if not k.startswith("win:") else None
                if kv is None: kv = {"Name": (ws[0].get("cls") or k[4:]).capitalize(), "Icon": str(ws[0].get("cls") or "application-x-executable").lower(), "Exec": ""}
                extra.append(self.entry(k, kv, True, False, ws))
        if extra:
            if user_sep and not apps[-1].get("sep"): apps.append(dict(SEP))
            apps += extra
        if not apps[-1].get("sep"): apps.append(dict(SEP))
        apps.append({"sep": False, "id": "downloads", "name": _T("Загрузки"), "icon": "folder-download", "exec": f"env QT_QPA_PLATFORM=xcb python3 {FINDER} {Path.home() / 'Downloads'}",
                     "running": False, "pinned": False, "canPin": False, "wins": 0})
        apps.append({"sep": False, "id": "trash", "name": _T("Корзина"), "icon": trash_icon_path(self._tfull, self._tdark), "exec": f"env QT_QPA_PLATFORM=xcb python3 {FINDER} trash://",
                     "running": False, "pinned": False, "canPin": False, "wins": 0})
        ids = {k: [str(w.get("id", "")) for w in v] for k, v in byapp.items()}
        if ids != getattr(self, "_ids", None):
            self._ids = ids
            if getattr(self, "_rects", None): self.publishRects(self._rects)
        sig = json.dumps(apps, sort_keys=True)
        if sig != self._sig: self._sig = sig; self._apps = apps; self.changed.emit()
    @pyqtProperty(list, notify=changed)
    def apps(self): return self._apps
    @pyqtProperty(str, constant=True)
    def wallpaper(self): return wallpaper_path()
    @pyqtSlot(result=str)
    def wallpaperNow(self): return wallpaper_path()
    @pyqtProperty("QVariantMap", notify=cfgChanged)
    def settings(self): return self._s
    def scan(self):
        """Запасной путь без KWin-скрипта: «запущено» по pgrep (только для закреплённых)."""
        if self.have_kwin: return
        for pid in [p for p in self._s.get("pins", []) if isinstance(p, str)]:
            kv = read_desktop(pid)
            if not kv: continue
            cmd = shlex.split(kv.get("Exec", "").split("%")[0]); key = os.path.basename(cmd[-1]) if cmd else ""
            self._pg[pid] = bool(key) and subprocess.run(["pgrep", "-f", key], capture_output=True).returncode == 0
        self.rebuild()
    def _check(self):
        """В фоне: работают ли стекло и блюр, загружен ли скрипт окон. None = KWin не ответил, ничего не меняем."""
        E = "org.kde.kwin.Effects"; g = glass_state()
        b = dbus_call(KW, "/Effects", E, "isEffectLoaded", "blur")
        if b is False: b = dbus_call(KW, "/Effects", E, "loadEffect", "blur")
        self._checked.emit(g, b)
        if self._pad and dbus_call("org.freedesktop.DBus", "/", "org.freedesktop.DBus", "NameHasOwner", "org.hyperos.Launchpad") is False: self._lost.emit()
        S = "org.kde.kwin.Scripting"
        with self._scripts:
            if dbus_call(KW, "/Scripting", S, "isScriptLoaded", "hyperwindows") is False:
                i = dbus_call(KW, "/Scripting", S, "loadScript", WIN_SCRIPT, "hyperwindows")
                if isinstance(i, int) and i >= 0: dbus_call(KW, f"/Scripting/Script{i}", "org.kde.kwin.Script", "run"); log(f"hyperwindows loaded id={i}")
    def _on_checked(self, g, b):
        """Выключаем вид стекла, только если KWin дважды подряд ответил «нет»: один сбой не должен перекрашивать док."""
        self._gmiss = 0 if g is not False else self._gmiss + 1; self._bmiss = 0 if b is not False else self._bmiss + 1
        g = True if g else (False if self._gmiss >= 2 else self._glass_on); b = True if b else (False if self._bmiss >= 2 else self._blur_on)
        if (g, b) == (self._glass_on, self._blur_on): return
        log(f"стекло KWin: {g}, блюр: {b}"); self._glass_on, self._blur_on = g, b; self.blurChanged.emit(); self.reblur()
    @pyqtProperty(bool, notify=blurChanged)
    def glassOn(self): return self._glass_on
    @pyqtSlot(float, float, float, float)
    def setGlassArea(self, x, y, w, h): glass_area("hyperdock", x, y, w, h, 28)
    @pyqtProperty(bool, notify=blurChanged)
    def blurOn(self): return self._blur_on
    def ensure_script(self):
        if self._chk.empty(): self._chk.put(self._check)
    def ensure_genie(self): self._chk.put(self._genie)
    def _genie(self):
        """Джин: 1) hyperlamp (C++, сетка), 2) hypergenie (скрипт). Встроенный magiclamp НЕ берём:
        без положения значка (а наш док его не публикует через Plasma) он уходит к КУРСОРУ мыши."""
        loaded = lambda n: dbus_call(KW, "/Effects", "org.kde.kwin.Effects", "isEffectLoaded", n) is True
        for bad in ("magiclamp", "squash"):
            if loaded(bad): dbus_call(KW, "/Effects", "org.kde.kwin.Effects", "unloadEffect", bad)
        for name in ("hyperlamp", "hypergenie"):
            if loaded(name) or (dbus_call(KW, "/Effects", "org.kde.kwin.Effects", "loadEffect", name) is True and loaded(name)):
                other = "hypergenie" if name == "hyperlamp" else "hyperlamp"
                if loaded(other): dbus_call(KW, "/Effects", "org.kde.kwin.Effects", "unloadEffect", other)
                log(f"джин: {name}"); return
        log("джин: ни один эффект не загрузился (hyperlamp.so не собран? см. hyper-diag)")
    def oneshot(self, code):
        """Разовая команда KWin. Строго по одной: номер скрипта в KWin = число загруженных, и если грузить новый, пока старый
        не выгружен, номера совпадают и команда уходит чужому скрипту (клик по значку иногда не срабатывал)."""
        self._n += 1; name = f"hyperdock-one-{os.getpid()}-{self._n}"
        def job():
            p = Path(tempfile.gettempdir()) / (name + ".js"); S = "org.kde.kwin.Scripting"; p.write_text(code)
            with self._scripts:
                i = dbus_call(KW, "/Scripting", S, "loadScript", str(p), name)
                if isinstance(i, int) and i >= 0: dbus_call(KW, f"/Scripting/Script{i}", "org.kde.kwin.Script", "run")
                time.sleep(0.12); dbus_call(KW, "/Scripting", S, "unloadScript", name)
            p.unlink(missing_ok=True)
        self._cmd.put(job)
    def ids_of(self, a): return [w["id"] for w in self._by.get(a["id"], [])]
    def activate(self, a):
        ids = json.dumps(self.ids_of(a))
        self.oneshot("var ids=" + ids + ",first=null,l=workspace.windowList();for(var i=0;i<l.length;i++){if(ids.indexOf(String(l[i].internalId))>=0){l[i].minimized=false;first=l[i];}}"
                     "if(first){workspace.activeWindow=first;}")
    @pyqtSlot("QVariantList")
    def publishRects(self, rects):
        self._rects = list(rects)
        """Положения иконок -> kwinrc [Effect-hypergenie] icons (читает эффект «джин»)."""
        out = []
        for r in rects:
            try:
                cmd = shlex.split(str(r["exec"]).split("%")[0]); ex = os.path.basename(cmd[-1]) if cmd else ""
                ex = ex.replace("|", "").replace("~", "")
                out.append(f"{str(r['id']).replace('|', '').replace('~', '')}|{ex}|{int(r['x'])}|{int(r['y'])}|{int(r['w'])}|{int(r['h'])}|" + ",".join(str(w.get("id", "")) for w in getattr(self, "_by", {}).get(str(r["id"]), [])))
            except Exception: continue
        val = "~".join(out)
        if val == getattr(self, "_pub", None): return
        self._pub = val
        def job():
            subprocess.run(["kwriteconfig6", "--file", "kwinrc", "--group", "Effect-hypergenie", "--key", "icons", val], check=False, timeout=5)
            for n in ("hyperlamp", "hypergenie"): dbus_call(KW, "/Effects", "org.kde.kwin.Effects", "reconfigureEffect", n)
        self._chk.put(job)
    @pyqtSlot(int, int, int, int)
    def setInput(self, x, y, w, h):
        """Область ввода (X Shape, вид INPUT): окно дока принимает мышь только там, где капсула; остальное прозрачно для кликов."""
        win = getattr(self, "win", None)
        if win is None or w <= 0 or h <= 0: return
        import ctypes, ctypes.util
        try:
            if not hasattr(self, "_xcb"):
                xcb = ctypes.CDLL(ctypes.util.find_library("xcb") or "libxcb.so.1")
                sh = ctypes.CDLL(ctypes.util.find_library("xcb-shape") or "libxcb-shape.so.0")
                xcb.xcb_connect.restype = ctypes.c_void_p; xcb.xcb_connect.argtypes = [ctypes.c_char_p, ctypes.c_void_p]
                xcb.xcb_flush.argtypes = [ctypes.c_void_p]
                sh.xcb_shape_rectangles.argtypes = [ctypes.c_void_p, ctypes.c_uint8, ctypes.c_uint8, ctypes.c_uint8, ctypes.c_uint32,
                                                    ctypes.c_int16, ctypes.c_int16, ctypes.c_uint32, ctypes.c_void_p]
                class Rect(ctypes.Structure):
                    _fields_ = [("x", ctypes.c_int16), ("y", ctypes.c_int16), ("w", ctypes.c_uint16), ("h", ctypes.c_uint16)]
                self._xcb = (xcb, sh, Rect, xcb.xcb_connect(None, None))
            xcb, sh, Rect, conn = self._xcb
            k = float(win.devicePixelRatio() or 1.0)
            r = Rect(int(round(x * k)), int(round(y * k)), int(round(w * k)), int(round(h * k)))
            sh.xcb_shape_rectangles(conn, 0, 2, 0, int(win.winId()), 0, 0, 1, ctypes.byref(r))   # SO_SET, SK_INPUT, UNSORTED
            xcb.xcb_flush(conn)
        except Exception as e: log(f"setInput: {e}")
    def dock_top(self): return 0
    @pyqtSlot(int, int, int, int, int)
    def setBlur(self, x, y, w, h, r):
        """Реальное размытие фона: область _KDE_NET_WM_BLUR_BEHIND_REGION (KWin blur) по форме скруглённой капсулы."""
        win = getattr(self, "win", None)
        if win is None or w <= 0 or h <= 0: return
        key = (x, y, w, h, r); self._blurargs = key
        if key == getattr(self, "_blurkey", None) and time.time() - getattr(self, "_blurt", 0) < 10: return
        self._blurkey = key; self._blurt = time.time()
        k = float(win.devicePixelRatio() or 1.0)
        clip = (int(round(win.width() * k)), int(round(win.height() * k)))
        rects = blur_rects(*(int(round(v * k)) for v in key), clip=clip) if self._blur_on and not self._glass_on else []
        if not set_blur_region(int(win.winId()), rects) and not getattr(self, "_blurerr", False):
            self._blurerr = True; log("blur: не удалось записать область размытия (xcb)")
    @pyqtSlot(int)
    def toggle(self, i):
        """Одиночный клик по запущенному: окно активно -> свернуть, свёрнуто/неактивно -> развернуть и поднять."""
        if not 0 <= i < len(self._apps): return
        a = self._apps[i]; ws = self._by.get(a["id"], [])
        if not ws: self.launch(i); return
        self.oneshot("var ids=" + json.dumps(self.ids_of(a)) + """,l=workspace.stackingOrder||workspace.windowList(),top=null,mine=[],i,w;
for(i=0;i<l.length;i++){w=l[i];if(ids.indexOf(String(w.internalId))>=0)mine.push(w);
 if(w.normalWindow&&!w.skipTaskbar&&!w.minimized&&(w.onAllDesktops||!w.desktops||!w.desktops.length||w.desktops.indexOf(workspace.currentDesktop)>=0))top=w;}
var hit=workspace.activeWindow&&mine.indexOf(workspace.activeWindow)>=0&&!workspace.activeWindow.minimized||top&&mine.indexOf(top)>=0;
if(hit){for(i=0;i<mine.length;i++)mine[i].minimized=true;}
else if(mine.length){for(i=0;i<mine.length;i++)mine[i].minimized=false;workspace.activeWindow=mine[mine.length-1];}""")
    @pyqtSlot(int)
    def hideApp(self, i):
        """Пункт «Скрыть» меню дока: свернуть все окна приложения."""
        if not 0 <= i < len(self._apps): return
        ids = json.dumps(self.ids_of(self._apps[i]))
        self.oneshot("var ids=" + ids + ",l=workspace.windowList();for(var i=0;i<l.length;i++){if(ids.indexOf(String(l[i].internalId))>=0){l[i].minimized=true;}}")
    @pyqtSlot(str)
    def focusWindow(self, wid):
        """Пункт-заголовок окна в меню дока: развернуть и активировать именно это окно."""
        self.oneshot("var w0=" + json.dumps(wid) + ",l=workspace.windowList();for(var i=0;i<l.length;i++){if(String(l[i].internalId)===w0){l[i].minimized=false;workspace.activeWindow=l[i];break;}}")
    @pyqtSlot(int)
    def newInstance(self, i):
        """Быстрый двойной клик: запустить ещё одно окно/экземпляр приложения."""
        if not 0 <= i < len(self._apps): return
        cmd = shlex.split((new_window_exec(self._apps[i]["id"]) or self._apps[i]["exec"]).split("%")[0])
        if cmd: subprocess.Popen(cmd, start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    @pyqtSlot(int)
    def launch(self, i):
        if not 0 <= i < len(self._apps): return
        a = self._apps[i]
        if a["wins"] and self._by.get(a["id"]): self.activate(a); return
        cmd = shlex.split(a["exec"].split("%")[0])
        if cmd: subprocess.Popen(cmd, start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    def save_pins(self, pins):
        try: cur = json.loads(CFG.read_text()); cur = {"pins": cur} if isinstance(cur, list) else cur
        except Exception: cur = {}
        cur["pins"] = pins; CFG.parent.mkdir(parents=True, exist_ok=True)
        tmp = CFG.with_suffix(".tmp"); tmp.write_text(json.dumps(cur)); tmp.replace(CFG)
        self._mt = self._mtime(); self._s = load_settings(); self.rebuild(); self.cfgChanged.emit()
    def cur_pins(self): return [p for p in self._s.get("pins", []) if isinstance(p, str)]
    @pyqtSlot(int)
    def togglePin(self, i):
        if not 0 <= i < len(self._apps) or not self._apps[i]["canPin"]: return
        a = self._apps[i]; pins = self.cur_pins()
        if a["id"] in pins: pins.remove(a["id"])
        else: pins.append(a["id"])
        self.save_pins(pins)
    @pyqtSlot("QVariantList")
    def setOrder(self, tokens):
        """tokens: id приложений и "sep" слева направо (только то, что левее Загрузок). Закреплённые остаются закреплёнными,
        незакреплённое, брошенное левее разделителя, закрепляется; единственный разделитель запоминается как "@sep"."""
        known = {a["id"]: a for a in self._apps if not a.get("sep")}
        out, seen_sep = [], False
        for t in tokens:
            t = str(t)
            if t == "sep":
                if not seen_sep: out.append(SEPTOKEN); seen_sep = True
                continue
            a = known.get(t)
            if not a or not a["canPin"]: continue
            if a["pinned"] or not seen_sep: out.append(t)
        for p in self.cur_pins():
            if p != SEPTOKEN and p not in out: out.append(p)
        if out != self.cur_pins(): self.save_pins(out)
        else: self.rebuild()
    def desktop_dir(self):
        try:
            r = subprocess.run(["xdg-user-dir", "DESKTOP"], capture_output=True, text=True, timeout=3).stdout.strip()
            if r: return Path(r)
        except Exception: pass
        return Path.home() / "Desktop"
    def desktop_file(self, app_id):
        for d in DIRS:
            f = d / f"{app_id}.desktop"
            if f.exists(): return f
        return None
    @pyqtSlot(str, bool)
    def removeFromDock(self, app_id, toDesktop):
        """Значок утащили из дока: убираем из дока ("пуф") и, если просили, кладём ярлык на рабочий стол."""
        pins = self.cur_pins()
        if app_id == SEPTOKEN:
            if SEPTOKEN in pins: pins.remove(SEPTOKEN); self.save_pins(pins)
            return
        if app_id not in pins: return
        if toDesktop:
            src = self.desktop_file(app_id)
            if src:
                try:
                    dd = self.desktop_dir(); dd.mkdir(parents=True, exist_ok=True); dst = dd / src.name
                    if not dst.exists():
                        dst.write_text(src.read_text(errors="ignore")); dst.chmod(0o755)
                        subprocess.run(["gio", "set", str(dst), "metadata::trusted", "true"], check=False, timeout=5,
                                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                except (OSError, subprocess.TimeoutExpired, FileNotFoundError) as e: log(f"на рабочий стол: {e}")
        pins.remove(app_id); self.save_pins(pins)
    @pyqtSlot("QVariantList", str)
    def dropUrls(self, urls, beforeKey):
        """Со стола (или из Файлов) в док: ярлыки .desktop закрепляются перед значком beforeKey ("" = в конец левой части).
        Ярлык-копия на рабочем столе при этом убирается, то есть значок именно переносится."""
        pins = self.cur_pins(); added = 0
        for u in urls:
            path = Path(QUrl(str(u)).toLocalFile() or str(u))
            if path.suffix != ".desktop" or not path.is_file(): log(f"в док можно бросать только ярлыки .desktop: {path}"); continue
            app_id = path.stem
            if not self.desktop_file(app_id):
                try:
                    dst = DIRS[0] / path.name; dst.parent.mkdir(parents=True, exist_ok=True); dst.write_text(path.read_text(errors="ignore"))
                except OSError as e: log(f"копирование ярлыка: {e}"); continue
            if app_id in pins: continue
            if beforeKey in pins: pins.insert(pins.index(beforeKey), app_id)
            elif SEPTOKEN in pins and beforeKey == "sep": pins.insert(pins.index(SEPTOKEN), app_id)
            else: pins.append(app_id)
            added += 1
            try:
                if path.parent.resolve() == self.desktop_dir().resolve(): path.unlink()
            except OSError: pass
        if added:
            self._idx.build(); self.save_pins(pins)
    @pyqtSlot(int)
    def closeApp(self, i):
        if not 0 <= i < len(self._apps): return
        ids = json.dumps(self.ids_of(self._apps[i]))
        self.oneshot("var ids=" + ids + ",l=workspace.windowList();for(var i=0;i<l.length;i++){if(ids.indexOf(String(l[i].internalId))>=0){l[i].closeWindow();}}")

@pyqtClassInfo("D-Bus Interface", "org.hyperos.Dock")
class DockAdaptor(QDBusAbstractAdaptor):
    @pyqtSlot(str)
    def Windows(self, js): self.parent().on_windows(js)
    @pyqtSlot(bool)
    def Cover(self, on): self.parent().set_pad(on)
    @pyqtSlot(result=str)
    def List(self): return json.dumps(getattr(self.parent(), "_stack", []))
    @pyqtSlot(result=int)
    def DockTop(self): return self.parent().dock_top()

def start_reserve():
    """Место под док для развёрнутых окон держит отдельный Wayland-помощник (reserve.py): от X11-окон KWin 6.6 резерв не принимает."""
    try: return subprocess.Popen([sys.executable, str(Path(__file__).with_name("reserve.py"))], stdout=subprocess.DEVNULL,
                                 stderr=LOG.open("a") if LOG.parent.is_dir() else subprocess.DEVNULL)
    except OSError as e: log(f"reserve: {e}")

if __name__ == "__main__":
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hyperdock")
    setup_icons()
    eng = QQmlApplicationEngine(); eng.addImageProvider("theme", SquircleIcons())
    be = Backend(); eng.rootContext().setContextProperty("backend", be)
    adaptor = DockAdaptor(be); bus = QDBusConnection.sessionBus()
    if bus.isConnected():
        for _ in range(12):
            if bus.registerService("org.hyperos.Dock"): break
            time.sleep(0.25)
        else: log("док уже запущен, второй не нужен"); sys.exit(0)
        bus.registerObject("/Dock", be, QDBusConnection.RegisterOption.ExportAdaptors)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Dock.qml"))))
    be.maskwin = eng.rootObjects()[0] if eng.rootObjects() else None
    if not eng.rootObjects(): sys.exit(1)
    win = eng.rootObjects()[0]; be.win = win
    set_x11_cardinals(int(win.winId()), "_NET_WM_WINDOW_TYPE", ["_NET_WM_WINDOW_TYPE_DOCK"])
    QTimer.singleShot(350, lambda: Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "hyperdock.ready").touch())
    if os.environ.get("WAYLAND_DISPLAY"): QTimer.singleShot(600, lambda: setattr(be, "helper", start_reserve()))
    sys.exit(app.exec())
