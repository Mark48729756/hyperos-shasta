#!/usr/bin/env python3
"""Пункт управления HyperOS: Wi-Fi, Bluetooth, тёмная тема, фокус, яркость, звук, медиа, быстрые кнопки.
Все команды вызываются списком аргументов (без shell)."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import install
import json, os, re, signal, subprocess, sys, threading, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PyQt6.QtCore import QMetaObject, QObject, QTimer, QUrl, pyqtClassInfo, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtDBus import QDBus, QDBusAbstractAdaptor, QDBusConnection, QDBusMessage
from PyQt6.QtGui import QCursor, QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import brightness, netaudio
from common import Blur, SquircleIcons, is_dark, play_sound, setup_icons, wallpaper_path

CACHE = Path.home() / ".cache/hyperos/control-state.json"

def run(*a, t=1.5):
    try: return subprocess.run(a, capture_output=True, text=True, timeout=t).stdout.strip()
    except Exception: return ""
def fire(*a):
    try: subprocess.Popen(a, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception: pass

class Backend(QObject):
    changed = pyqtSignal()
    fetched = pyqtSignal(dict)
    closeMe = pyqtSignal()
    netsChanged = pyqtSignal()
    audioChanged = pyqtSignal()
    wifiDone = pyqtSignal(str, str)
    _gotNets = pyqtSignal(object, str)
    _gotAudio = pyqtSignal(object)
    def __init__(self):
        super().__init__()
        self._d = {"wifi": False, "ssid": "", "bt": False, "dark": False, "focus": False, "night": False, "bright": 0.7, "vol": 0.5,
                   "title": "", "artist": "", "art": "", "playing": False}
        try: self._d.update(json.loads(CACHE.read_text()))
        except Exception: pass
        self._hold = 0.0; self._busy = False
        self.fetched.connect(self._apply)
        self._bq = None; self._bt = QTimer(self); self._bt.setSingleShot(True); self._bt.setInterval(60); self._bt.timeout.connect(self._push_bright)
        self.t = QTimer(self); self.t.setInterval(3000); self.t.timeout.connect(self.refresh); self._page = ""; self._nets = []; self._netmsg = ""; self._outs = []; self._ins = []; self._netbusy = False; self._tick = 0
        self._gotNets.connect(self._on_nets); self._gotAudio.connect(self._on_audio); self.wifiDone.connect(lambda *_: (self.refresh(), self._load_nets(False)))
        self.pt = QTimer(self); self.pt.setInterval(2500); self.pt.timeout.connect(self._poll)
    @pyqtProperty("QVariantList", notify=netsChanged)
    def nets(self): return self._nets
    @pyqtProperty(str, notify=netsChanged)
    def netMsg(self): return self._netmsg
    @pyqtProperty("QVariantList", notify=audioChanged)
    def outs(self): return self._outs
    @pyqtProperty("QVariantList", notify=audioChanged)
    def ins(self): return self._ins
    @pyqtSlot(str)
    def setPage(self, p):
        self._page = p; self._tick = 0
        if p: self._poll(); self.pt.start()
        else: self.pt.stop()
    def _poll(self):
        self._tick += 1
        if self._page == "wifi": self._load_nets(self._tick % 4 == 1)
        elif self._page == "sound": self._bg(lambda: self._gotAudio.emit(netaudio.audio()))
    @staticmethod
    def _bg(fn): threading.Thread(target=fn, daemon=True).start()
    def _load_nets(self, rescan):
        if self._netbusy: return
        self._netbusy = True
        def work():
            try:
                if rescan: fire("nmcli", "dev", "wifi", "rescan")
                r = netaudio.networks()
            except Exception: r = ([], "")
            self._gotNets.emit(*r)
        self._bg(work)
    def _on_nets(self, lst, msg):
        self._netbusy = False
        pos = {n["ssid"]: i for i, n in enumerate(self._nets)}; lst = sorted(lst, key=lambda n: (not n["use"], pos.get(n["ssid"], 999 if pos else 0)))
        key = lambda l: [(n["ssid"], n["use"], n["sec"], n["saved"], n["sig"] // 20) for n in l]
        if key(lst) != key(self._nets) or msg != self._netmsg: self._nets, self._netmsg = lst, msg; self.netsChanged.emit()
    def _on_audio(self, a):
        if (a["out"], a["in"]) != (self._outs, self._ins): self._outs, self._ins = a["out"], a["in"]; self.audioChanged.emit()
    @pyqtSlot(str, str)
    def wifiConnect(self, ssid, pw): self._bg(lambda: self.wifiDone.emit(ssid, netaudio.connect(ssid, pw)))
    @pyqtSlot()
    def wifiDisconnect(self): self._bg(lambda: (netaudio.disconnect(), self.wifiDone.emit("", "")))
    @pyqtSlot(str, str)
    def setAudio(self, kind, name):
        for x in (self._outs if kind == "out" else self._ins): x["on"] = x["id"] == name
        self.audioChanged.emit()
        self._bg(lambda: (netaudio.set_audio(kind, name), self._gotAudio.emit(netaudio.audio()), self.refresh()))
    @pyqtSlot(bool)
    def setShown(self, on):
        """Систему опрашиваем, только пока панель на экране; тему берём сразу, чтобы не мигнуть старой."""
        if on: self._d["dark"] = is_dark(); self.changed.emit(); self.refresh(); self.t.start()
        else: self.t.stop()
    @pyqtProperty("QVariantMap", notify=changed)
    def d(self): return self._d
    @pyqtProperty(str, notify=changed)
    def wallpaper(self): return wallpaper_path()
    @pyqtSlot(result="QVariantList")
    def cursor(self):
        p = QCursor.pos(); return [p.x(), p.y()]
    def refresh(self):
        """Опрос системы в фоне и параллельно: окно больше не ждёт десяток команд подряд."""
        if self._busy: return
        self._busy = True
        import threading; threading.Thread(target=self._fetch, daemon=True).start()
    def _fetch(self):
        out = {}
        try:
            jobs = {"wifi": ("nmcli", "radio", "wifi"), "ssid": ("nmcli", "-t", "-f", "ACTIVE,SSID", "dev", "wifi"),
                    "bt": ("bluetoothctl", "show"), "dark": ("kreadconfig6", "--file", "kdeglobals", "--group", "General", "--key", "ColorScheme"),
                    "night": ("kreadconfig6", "--file", "kwinrc", "--group", "NightColor", "--key", "Active"),
                    "vol": ("wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"),
                    "title": ("playerctl", "metadata", "title"), "artist": ("playerctl", "metadata", "artist"), "art": ("playerctl", "metadata", "mpris:artUrl"), "st": ("playerctl", "status")}
            with ThreadPoolExecutor(len(jobs)) as ex:
                fut = {k: ex.submit(run, *a) for k, a in jobs.items()}
                r = {k: f.result() for k, f in fut.items()}
            out["wifi"] = r["wifi"] == "enabled"
            out["ssid"] = next((l.split(":", 1)[1] for l in r["ssid"].splitlines() if l.startswith("yes:")), "")
            out["bt"] = "Powered: yes" in r["bt"]
            out["dark"] = "Dark" in r["dark"]; out["night"] = r["night"] == "true"
            try: out["vol"] = min(1.0, float(r["vol"].split()[1]))
            except Exception: pass
            try: out["bright"] = brightness.get()
            except Exception: pass
            out["title"] = r["title"]; out["artist"] = r["artist"]; out["art"] = r["art"] if r["art"].startswith("file://") else ""; out["playing"] = r["st"] == "Playing"
        except Exception: pass
        self.fetched.emit(out)
    def _apply(self, out):
        self._busy = False
        if time.time() - self._hold < 2.0:
            for k in ("wifi", "bt", "dark", "vol", "bright", "night"): out.pop(k, None)
        self._d.update(out); self.changed.emit()
        try: CACHE.parent.mkdir(parents=True, exist_ok=True); CACHE.write_text(json.dumps(self._d))
        except Exception: pass
    @pyqtSlot(str)
    def toggle(self, k):
        d = self._d; d[k] = not d[k]; self._hold = time.time()
        if k == "wifi":
            fire("nmcli", "radio", "wifi", "on" if d[k] else "off")
            if not d[k]: d["ssid"] = ""; self._nets = []; self.netsChanged.emit()
        elif k == "bt": fire("bluetoothctl", "power", "on" if d[k] else "off")
        elif k == "dark": fire("hyper-appearance", "dark" if d[k] else "light")
        elif k == "night":
            on = d[k]
            def work():
                n = ("--file", "kwinrc", "--group", "NightColor", "--key")
                if on: run("kwriteconfig6", *n, "HyperPrevMode", run("kreadconfig6", *n, "Mode") or "Automatic")
                run("kwriteconfig6", "--notify", *n, "Mode", "Constant" if on else run("kreadconfig6", *n, "HyperPrevMode") or "Automatic")
                run("kwriteconfig6", "--notify", *n, "Active", "true" if on else "false"); run("qdbus6", "org.kde.KWin", "/KWin", "reconfigure")
            self._bg(work)
        elif k == "focus": fire("sh", "-c", 'kwriteconfig6 --notify --file plasmanotifyrc --group DoNotDisturb --key Until "$0" || kwriteconfig6 --file plasmanotifyrc --group DoNotDisturb --key Until "$0"', "2999-01-01T00:00:00" if d[k] else "1970-01-01T00:00:00")
        self.changed.emit()
    @pyqtSlot(str, float)
    def setLevel(self, k, v):
        v = max(0.0, min(1.0, v)); self._d[k] = v; self._hold = time.time()
        if k == "vol": fire("wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", f"{v:.2f}"); play_sound("volume", 0.25)
        else: self._bq = v; self._bt.start()
        self.changed.emit()
    def _push_bright(self):
        v, self._bq = self._bq, None
        if v is None: return
        import threading; threading.Thread(target=brightness.set, args=(v,), daemon=True).start()
    @pyqtSlot(str)
    def media(self, a): fire("playerctl", a); QTimer.singleShot(400, self.refresh)
    @pyqtSlot(str)
    def open(self, what):
        """Пункт управления закрывается после открытия настроек. what: settings | wifi | bluetooth (сразу нужная панель)."""
        late = {"lock": ("loginctl", "lock-session"), "windows": ("qdbus6", "org.kde.kglobalaccel", "/component/kwin", "org.kde.kglobalaccel.Component.invokeShortcut", "Overview"),
                "calc": ("env", "QT_QPA_PLATFORM=xcb", "python3", str(Path(__file__).resolve().parents[1] / "apps/calc/hypercalc.py"))}
        if what in late: self.closeMe.emit(); QTimer.singleShot(220, lambda: fire(*late[what])); return
        if what == "shot": self.closeMe.emit(); QTimer.singleShot(350, lambda: fire("env", "QT_QPA_PLATFORM=xcb", "python3", str(Path(__file__).resolve().parents[1] / "apps/shot/hypershot.py"))); return
        if what in ("settings", "wifi", "bluetooth", "sound"):
            fire("python3", str(Path(__file__).resolve().parents[1] / "settings/hypersettings.py"), "wifi" if what == "settings" else what)
        self.closeMe.emit()

SVC = "org.hyperos.Control"

class Host(QObject):
    def __init__(self, win): super().__init__(); self.win = win; self.last = 0.0
    def toggle(self):
        now = time.monotonic()
        if now - self.last < 0.35: return
        self.last = now; QMetaObject.invokeMethod(self.win, "leave" if self.win.property("up") else "present")

@pyqtClassInfo("D-Bus Interface", SVC)
class Adaptor(QDBusAbstractAdaptor):
    @pyqtSlot()
    def Toggle(self): QTimer.singleShot(0, self.parent().toggle)

if __name__ == "__main__":
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hypercontrol"); app.setQuitOnLastWindowClosed(False); setup_icons()
    signal.signal(signal.SIGTERM, signal.SIG_DFL); hidden = "--hidden" in sys.argv; bus = QDBusConnection.sessionBus()
    if not bus.registerService(SVC):
        if not hidden: bus.call(QDBusMessage.createMethodCall(SVC, "/Control", SVC, "Toggle"), QDBus.CallMode.Block, 1500)
        sys.exit(0)
    eng = QQmlApplicationEngine(); eng.addImageProvider("theme", SquircleIcons())
    be = Backend(); eng.rootContext().setContextProperty("backend", be)
    bl = Blur("hypercontrol"); eng.rootContext().setContextProperty("blur", bl)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Control.qml"))))
    if not eng.rootObjects(): sys.exit(1)
    bl.win = eng.rootObjects()[0]; host = Host(bl.win); ad = Adaptor(host)
    bus.registerObject("/Control", host, QDBusConnection.RegisterOption.ExportAdaptors)
    if not hidden: host.toggle()
    else: QTimer.singleShot(5000, be.refresh)
    sys.exit(app.exec())
