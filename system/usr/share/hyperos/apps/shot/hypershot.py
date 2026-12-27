#!/usr/bin/env python3
"""Снимки экрана. Без ключей: панель внизу (Ctrl/Cmd+Shift+5); --full: весь экран сразу (…3); --area: обвести область (…4)."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T, install
import json, os, subprocess, sys, tempfile, threading, time
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from PyQt6.QtCore import QObject, QRect, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtDBus import QDBus, QDBusConnection, QDBusMessage
from PyQt6.QtGui import QGuiApplication, QImage
from PyQt6.QtQml import QQmlApplicationEngine
from common import Blur, is_dark, play_sound, setup_icons

GRAB = os.environ.get("HYPER_GRAB", "/usr/lib/hyperos/hyper-grab")
CFG = Path.home() / ".config/hypershot.json"
MONTHS = None

def folder(kind):
    n = {"desktop": "DESKTOP", "documents": "DOCUMENTS"}.get(kind, "PICTURES")
    try: p = Path(subprocess.run(["xdg-user-dir", n], capture_output=True, text=True, timeout=2).stdout.strip() or Path.home())
    except Exception: p = Path.home() / {"DESKTOP": "Desktop", "DOCUMENTS": "Documents"}.get(n, "Pictures")
    if p == Path.home() and n != "DESKTOP": p = p / {"DOCUMENTS": "Documents"}.get(n, "Pictures")
    if n == "PICTURES": p = p / _T("Снимки экрана")
    p.mkdir(parents=True, exist_ok=True); return p

class Shot(QObject):
    changed = pyqtSignal(); taken = pyqtSignal(str, str); failed = pyqtSignal(str); windowsChanged = pyqtSignal()
    _raw = pyqtSignal(str, str)
    def __init__(self, mode):
        super().__init__(); self._mode = mode; self._img = None; self._wins = []; self._rect = (0, 0, 1, 1); self._clip = False
        self.c = {"mode": "area", "dest": "photos", "timer": 0, "thumb": True, "cursor": False, "clip": True, "v": 2, "rect": [0.25, 0.22, 0.5, 0.5]}
        try: old = json.loads(CFG.read_text()); self.c.update(old); self.c["v"] = 2; self.c["dest"] = "photos" if old.get("v") != 2 and old.get("dest") == "desktop" else self.c["dest"]
        except Exception: pass
        self._raw.connect(self._done); QGuiApplication.clipboard().dataChanged.connect(self._clipmaybe)
        self.loadWindows()
    @pyqtProperty(str, constant=True)
    def start(self): return self._mode
    @pyqtProperty(bool, constant=True)
    def dark(self): return is_dark()
    @pyqtProperty("QVariantMap", notify=changed)
    def cfg(self): return self.c
    @pyqtSlot(str, "QVariant")
    def set(self, k, v):
        v = v.toVariant() if hasattr(v, "toVariant") else v; self.c[k] = v; self.changed.emit()
        try: CFG.parent.mkdir(parents=True, exist_ok=True); CFG.write_text(json.dumps(self.c))
        except OSError: pass
    @pyqtSlot()
    def loadWindows(self):
        m = QDBusMessage.createMethodCall("org.hyperos.Dock", "/Dock", "org.hyperos.Dock", "List")
        r = QDBusConnection.sessionBus().call(m, QDBus.CallMode.Block, 700); a = r.arguments()
        try: l = json.loads(a[0]) if a and r.type() != QDBusMessage.MessageType.ErrorMessage else []
        except (ValueError, TypeError): l = []
        self._wins = [w for w in reversed(l) if not w.get("min") and w.get("cur", True) and w.get("gw", 0) > 0]; self.windowsChanged.emit()
    @pyqtProperty("QVariantList", notify=windowsChanged)
    def windows(self): return self._wins
    @pyqtSlot(float, float, float, float)
    def grabRect(self, x, y, w, h):
        """Доли экрана 0..1; окно программы к этому моменту уже спрятано."""
        self._rect = (x, y, w, h); self._run(["screen"])
    @pyqtSlot(str)
    def grabWindow(self, wid): self._rect = (0, 0, 1, 1); self._run(["window", wid])
    def _run(self, a):
        f = tempfile.mktemp(prefix="hypershot-", suffix=".png", dir=os.environ.get("XDG_RUNTIME_DIR") or None)
        def work():
            try: r = subprocess.run([GRAB, *a, f, *(["cursor"] if self.c["cursor"] else [])], capture_output=True, text=True, timeout=12); e = "" if r.returncode == 0 else (r.stderr.strip() or _T("KWin не отдал снимок"))
            except Exception as x: e = str(x)
            self._raw.emit(f, e)
        threading.Thread(target=work, daemon=True).start()
    def _done(self, f, err):
        img = QImage(f) if not err else QImage()
        try: os.unlink(f)
        except OSError: pass
        if img.isNull(): self.failed.emit(err or _T("Снимок пустой")); return
        x, y, w, h = self._rect
        if self._rect != (0, 0, 1, 1):
            W, H = img.width(), img.height(); x0, y0 = round(x * W), round(y * H)
            img = img.copy(QRect(x0, y0, max(1, round((x + w) * W) - x0), max(1, round((y + h) * H) - y0)).intersected(img.rect()))
        play_sound("shutter"); self._img = img
        if self.c["dest"] == "clipboard": path = Path(tempfile.gettempdir()) / f"hypershot-{os.getpid()}.png"; self.copy()
        else:
            t = time.localtime(); name = _T("Снимок экрана {0} в {1}").format(time.strftime('%Y-%m-%d', t), time.strftime('%H.%M.%S', t))
            d = folder(self.c["dest"]); path = d / f"{name}.png"; n = 2
            while path.exists(): path = d / f"{name} ({n}).png"; n += 1
        if not img.save(str(path), "PNG", 60): self.failed.emit(_T("Не удалось сохранить: {0}").format(path)); return
        if self.c["clip"] and self.c["dest"] != "clipboard": self.copy()
        self.path = str(path); self.taken.emit(QUrl.fromLocalFile(str(path)).toString(), f"{img.width()} × {img.height()}")
    @pyqtSlot()
    def copy(self):
        """Картинка в буфере жива, пока жив владелец: программа остаётся в фоне, пока не скопируют что-то другое."""
        if self._img is not None: self._clip = True; QGuiApplication.clipboard().setImage(self._img)
    _over = False
    def _clipmaybe(self):
        if self._clip and not QGuiApplication.clipboard().ownsClipboard(): self._clip = False; self._over and QGuiApplication.quit()
    @pyqtSlot()
    def finish(self):
        self._over = True; QDBusConnection.sessionBus().unregisterService("org.hyperos.Shot")
        if not self._clip: QGuiApplication.quit()
    @pyqtSlot()
    def openShot(self): subprocess.Popen(["xdg-open", self.path], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    @pyqtSlot()
    def removeShot(self):
        try: os.unlink(self.path)
        except OSError: pass

if __name__ == "__main__":
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hypershot"); app.setQuitOnLastWindowClosed(False); setup_icons()
    if not QDBusConnection.sessionBus().registerService("org.hyperos.Shot"): sys.exit(0)
    s = Shot("full" if "--full" in sys.argv else "area" if "--area" in sys.argv else "panel")
    eng = QQmlApplicationEngine(); bl = Blur("hypershot"); eng.rootContext().setContextProperty("shot", s); eng.rootContext().setContextProperty("blur", bl)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Shot.qml"))))
    if eng.rootObjects(): bl.win = eng.rootObjects()[0]
    sys.exit(app.exec() if eng.rootObjects() else 1)