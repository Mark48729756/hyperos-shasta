#!/usr/bin/env python3
"""Установщик HyperOS: приветствие (hyper-hello), Wi-Fi, условия, имя, диск, установка (shasta-install-backend.sh).
--kiosk: сеанс установщика без рабочего стола. Ручная разметка открывается отдельным мастером (shasta-installer --manual)."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T, install
import json, os, re, subprocess, sys, threading, time
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parents[2]), str(Path(__file__).resolve().parents[2] / "control")]
from PyQt6.QtCore import QObject, QProcess, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
import netaudio
from common import wallpaper_path

BACK = os.environ.get("SHASTA_BACKEND", "/usr/local/bin/shasta-install-backend.sh"); HELLO = os.environ.get("HYPER_HELLO", "/opt/shasta-installer/hyper-hello"); MANUAL = "/opt/shasta-installer/shasta-installer"; LOG = Path("/tmp/shasta-install.log")
MIN = 25 * 10**9
TR = dict(zip("абвгдеёжзийклмнопрстуфхцчшщъыьэюяәғқңөұүһі", ["a", "b", "v", "g", "d", "e", "e", "zh", "z", "i", "y", "k", "l", "m", "n", "o", "p", "r", "s", "t", "u", "f", "kh", "ts", "ch", "sh", "sch", "", "y", "", "e", "yu", "ya", "a", "g", "q", "n", "o", "u", "u", "h", "i"]))
ROOT = os.geteuid() == 0

def run(*a, t=10):
    try: return subprocess.run(a, capture_output=True, text=True, timeout=t).stdout.strip()
    except Exception: return ""

class App(QObject):
    netsChanged = pyqtSignal(); disksChanged = pyqtSignal(); wifiDone = pyqtSignal(str, str); progress = pyqtSignal(int, str, str); done = pyqtSignal(bool, str); begin = pyqtSignal(float, float, float, float); _n = pyqtSignal(object, str, bool); _d = pyqtSignal(object)
    def __init__(self, kiosk):
        super().__init__(); self._kiosk = kiosk; self._nets = []; self._msg = ""; self._wired = False; self._nb = False; self._disks = []; self._p = None; self._ok = False; self._err = ""
        self._n.connect(self._on_n); self._d.connect(self._on_d); self.wifiDone.connect(lambda *_: self.poll()); self.t = QTimer(self); self.t.setInterval(2500); self.t.timeout.connect(self.poll); self.loadDisks(); self.h = None
    @pyqtSlot(str)
    def hello(self, lang):
        if not os.access(HELLO, os.X_OK) or "--no-hello" in sys.argv: QTimer.singleShot(300, lambda: self.begin.emit(0, 0, 0, 0)); return
        self.h = QProcess(self); e = self.h.processEnvironment(); from PyQt6.QtCore import QProcessEnvironment; e = QProcessEnvironment.systemEnvironment(); e.insert("QT_QPA_PLATFORM", "xcb"); self._begun = False; self._tries = 0
        if not e.value("XAUTHORITY"):
            k = sorted(Path(os.environ.get("XDG_RUNTIME_DIR") or "/run/user/1000").glob("xauth_*"), key=lambda f: f.stat().st_mtime)
            if k: e.insert("XAUTHORITY", str(k[-1]))
        self.h.setProcessEnvironment(e); born = time.monotonic()
        def go(*g):
            if not self._begun: self._begun = True; self.begin.emit(*(g or (0.0, 0.0, 0.0, 0.0)))
        def out():
            m = re.search(rb"leave (\S+) (\S+) (\S+) (\S+)", bytes(self.h.readAllStandardOutput()))
            if m: go(*(float(x) for x in m.groups()))
        self.h.readyReadStandardOutput.connect(out); 
        def end(*_):
            if not self._begun and self._tries == 0 and time.monotonic() - born < 4:
                self._tries = 1; e.insert("QT_QPA_PLATFORM", "wayland"); self.h.setProcessEnvironment(e); QTimer.singleShot(0, lambda: self.h.start(HELLO, ["--wait", "--lang", lang])); return
            go()
        self.h.finished.connect(end); self.h.errorOccurred.connect(lambda er: go() if er == QProcess.ProcessError.FailedToStart else None); self.h.start(HELLO, ["--wait", "--lang", lang])
    @pyqtProperty(bool, constant=True)
    def kiosk(self): return self._kiosk
    @pyqtProperty(str, constant=True)
    def wallpaper(self): return wallpaper_path()
    @pyqtProperty(str, constant=True)
    def sysLang(self): l = os.environ.get("LANG", "")[:2]; return l if l in ("ru", "uk", "kk", "en") else "ru"
    @pyqtSlot(bool)
    def watchNet(self, on): (self.poll(True), self.t.start()) if on else self.t.stop()
    def poll(self, rescan=False):
        if self._nb: return
        self._nb = True
        def work():
            if rescan: run("nmcli", "dev", "wifi", "rescan", t=5)
            try: l, m = netaudio.networks()
            except Exception: l, m = [], ""
            self._n.emit(l, m, any(":ethernet:connected" in x for x in run("nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device").splitlines()))
        threading.Thread(target=work, daemon=True).start()
    def _on_n(self, l, m, w):
        self._nb = False; k = lambda q: [(n["ssid"], n["use"], n["sec"], n["saved"], n["sig"] // 20) for n in q]
        if k(l) != k(self._nets) or (m, w) != (self._msg, self._wired): self._nets, self._msg, self._wired = l, m, w; self.netsChanged.emit()
    @pyqtProperty("QVariantList", notify=netsChanged)
    def nets(self): return self._nets
    @pyqtProperty(bool, notify=netsChanged)
    def noWifi(self): return bool(self._msg)
    @pyqtProperty(bool, notify=netsChanged)
    def wired(self): return self._wired
    @pyqtSlot(str, str)
    def join(self, ssid, pw): threading.Thread(target=lambda: self.wifiDone.emit(ssid, netaudio.connect(ssid, pw)), daemon=True).start()
    @pyqtSlot(str, result=str)
    def login(self, full):
        s = "".join(TR.get(c, c) for c in full.strip().lower().split(" ")[0]); s = re.sub(r"[^a-z0-9_-]", "", s).strip("-_0123456789")[:24]; return s if s not in ("root", "daemon", "bin", "sys", "sync", "games", "man", "mail", "news", "www-data", "backup", "nobody", "admin", "user", "sudo", "video", "audio") else s + "1"
    @pyqtSlot(str, result=bool)
    def loginOk(self, s): return bool(re.fullmatch(r"[a-z_][a-z0-9_-]{0,31}", s)) and s != "root"
    @pyqtSlot()
    def loadDisks(self):
        def work():
            try: dev = json.loads(run("lsblk", "-J", "-b", "-o", "NAME,PATH,SIZE,MODEL,TYPE,RM,RO,TRAN,FSTYPE,MOUNTPOINTS,LABEL") or "{}").get("blockdevices", [])
            except ValueError: dev = []
            boot = run("findmnt", "-no", "SOURCE", "/cdrom").split("[")[0]; out = []
            for d in dev:
                if d.get("type") != "disk" or d.get("ro") or str(d.get("name", "")).startswith(("zram", "loop", "fd", "sr")): continue
                ch = d.get("children") or []; paths = {d["path"]} | {c["path"] for c in ch}
                if boot and boot in paths: continue
                fs = [c.get("fstype") or "" for c in ch] + [d.get("fstype") or ""]; usb = d.get("tran") == "usb" or bool(d.get("rm"))
                out.append({"path": d["path"], "name": (d.get("model") or "").strip() or ("USB" if usb else "Disk"), "size": int(d.get("size") or 0), "usb": usb, "small": int(d.get("size") or 0) < MIN, "data": bool(any(fs) or ch), "win": "ntfs" in fs or "BitLocker" in fs, "parts": len(ch), "fast": d.get("tran") == "nvme"})
            out.sort(key=lambda d: (d["small"], d["usb"], -d["size"])); self._d.emit(out)
        threading.Thread(target=work, daemon=True).start()
    def _on_d(self, l): self._disks = l; self.disksChanged.emit()
    @pyqtProperty("QVariantList", notify=disksChanged)
    def disks(self): return self._disks
    @pyqtSlot("QVariantMap")
    def install(self, c):
        env = {"SHASTA_MODE": "AUTO", "SHASTA_DISK": c["disk"], "SHASTA_FMT_ROOT": "1", "SHASTA_FMT_EFI": "1", "SHASTA_HOSTNAME": (re.sub(r"[^A-Za-z0-9]", "", c["user"]).capitalize() or "My") + "-HyperOS", "SHASTA_USER": c["user"], "SHASTA_FULLNAME": c["full"].replace(":", " ").replace(",", " ")[:60],
               "SHASTA_PASSWORD": c["pw"], "SHASTA_NOPASS": "0" if c["pw"] else "1", "SHASTA_SWAP": "1", "SHASTA_TZ": c["tz"], "SHASTA_LANG": c["lang"], "SHASTA_KBD": {"kk": "us,kz,ru", "en": "us"}.get(c["lang"], "us,ru")}
        from PyQt6.QtCore import QProcessEnvironment
        self._ok = False; self._err = ""; p = self._p = QProcess(self); e = QProcessEnvironment.systemEnvironment()
        for k, v in env.items(): e.insert(k, v)
        p.setProcessEnvironment(e); buf = bytearray()
        def out():
            buf.extend(bytes(p.readAllStandardOutput()))
            while b"\n" in buf:
                l, _, r = bytes(buf).partition(b"\n"); buf[:] = r; q = l.decode("utf-8", "replace").split("|", 3)
                if q[0] == "PROGRESS" and len(q) >= 3:
                    if q[2] == "ERROR": self._err = q[3] if len(q) > 3 else ""
                    elif q[2] == "DONE": self._ok = True
                    self.progress.emit(int(q[1]) if q[1].isdigit() else 0, q[2], q[3] if len(q) > 3 else "")
        p.readyReadStandardOutput.connect(out); p.readyReadStandardError.connect(lambda: p.readAllStandardError()); p.finished.connect(lambda code, st: (out(), self.done.emit(code == 0 and self._ok, self._err or ("" if code == 0 and self._ok else _T("код {0}").format(code))))); p.errorOccurred.connect(lambda er: self.done.emit(False, _T("не запустилось")) if er == QProcess.ProcessError.FailedToStart else None)
        p.start("/bin/bash", [BACK])
    @pyqtSlot(result=str)
    def log(self):
        try: return "\n".join(LOG.read_text("utf-8", "replace").splitlines()[-60:])
        except OSError: return ""
    @pyqtSlot()
    def reboot(self): subprocess.Popen((["sudo", "-n"] if not ROOT else []) + ["systemctl", "reboot"])
    @pyqtSlot()
    def live(self): QGuiApplication.quit()
    @pyqtSlot(str)
    def manual(self, lang): subprocess.Popen([MANUAL, "--manual", "--lang", lang] + (["--kiosk"] if self._kiosk else [])).wait(); QGuiApplication.quit()

if __name__ == "__main__":
    os.environ.setdefault("QT_QPA_PLATFORM", "wayland;xcb")
    a = install(QGuiApplication(sys.argv)); a.setApplicationName("hypersetup"); a.setDesktopFileName("hypersetup"); eng = QQmlApplicationEngine(); be = App("--kiosk" in sys.argv); eng.rootContext().setContextProperty("app", be)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Setup.qml")))); sys.exit(a.exec() if eng.rootObjects() else 1)
