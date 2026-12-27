#!/usr/bin/env python3
"""Мастер первой настройки HyperOS (запускается один раз после первого входа)."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import install
import os, pwd, glob, queue, subprocess, sys, threading, time
from pathlib import Path
from PyQt6.QtCore import QObject, QUrl, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine

BASE = Path(__file__).resolve().parent
MARK = Path.home() / ".config" / ".hyperos-oobe"

JOBS = queue.Queue()
def _worker():
    while True:
        a = JOBS.get()
        try: a[0]() if callable(a[0]) else subprocess.run(list(a), capture_output=True, timeout=30)
        except Exception: pass
        JOBS.task_done()
threading.Thread(target=_worker, daemon=True).start()
def run(*a): JOBS.put(a)

class Backend(QObject):
    """Мастер показывает выбор сам и сразу. Систему трогаем один раз, на последней странице: каждая смена темы перечитывает настройки
    окон и держит снимок экрана, и мастер после каждого нажатия замирал на секунду и больше."""
    def __init__(self): super().__init__(); self.want = {}; self.done = {}
    def apply(self):
        new = {k: v for k, v in self.want.items() if self.done.get(k) != v}; self.done.update(new)
        q = lambda *a: subprocess.run(list(a), capture_output=True, timeout=40, env={**os.environ, "HYPER_NOHOLD": "1"})
        def work():
            if "dark" in new: q("/usr/local/bin/hyper-appearance", "dark" if new["dark"] else "light")
            if "wall" in new: q("plasma-apply-wallpaperimage", new["wall"]); q("/usr/local/bin/hyper-panel", "apply")
            if "accent" in new and q("plasma-apply-colorscheme", "--accent-color", new["accent"]).returncode != 0: q("kwriteconfig6", "--file", "kdeglobals", "--group", "General", "--key", "AccentColor", new["accent"])
            if "night" in new: q("kwriteconfig6", "--file", "kwinrc", "--group", "NightColor", "--key", "Active", "true" if new["night"] else "false"); q("qdbus6", "org.kde.KWin", "/KWin", "reconfigure")
        if new: JOBS.put((work,))
    @pyqtSlot()
    def settle(self): self.apply()
    @pyqtSlot(bool)
    def setDark(self, dark): self.want["dark"] = dark
    @pyqtSlot(bool)
    def setAutolock(self, on):
        v = "true" if on else "false"
        run("kwriteconfig6", "--file", "kscreenlockerrc", "--group", "Daemon", "--key", "Autolock", v)
        run("kwriteconfig6", "--file", "kscreenlockerrc", "--group", "Daemon", "--key", "LockOnResume", v)
    @pyqtSlot(bool)
    def setNightShift(self, on):
        self.want["night"] = on
    @pyqtSlot(str)
    def setWallpaper(self, path):
        self.want["wall"] = path
    @pyqtSlot(str)
    def setAccent(self, hexcolor):
        self.want["accent"] = hexcolor
    @pyqtSlot()
    def openSettings(self):
        try: subprocess.Popen([sys.executable, str(BASE.parent / "settings" / "hypersettings.py")], start_new_session=True)
        except Exception: pass
    @pyqtSlot()
    def finish(self):
        try: MARK.parent.mkdir(parents=True, exist_ok=True); MARK.touch()
        except Exception: pass
        self.apply()
        for w in QGuiApplication.allWindows(): w.hide()
        QGuiApplication.processEvents()
        end = time.monotonic() + 40
        while JOBS.unfinished_tasks and time.monotonic() < end: time.sleep(0.05)
        QGuiApplication.quit()

if __name__ == "__main__":
    if MARK.exists() and "--force" not in sys.argv: sys.exit(0)
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hyperoobe")
    eng = QQmlApplicationEngine(); be = Backend()
    eng.rootContext().setContextProperty("backend", be)
    try:
        nm = pwd.getpwuid(os.getuid()).pw_gecos.split(",")[0].strip() or pwd.getpwuid(os.getuid()).pw_name
    except Exception: nm = ""
    walls = sorted(glob.glob("/usr/share/wallpapers/*/contents/images/*.jpg") + glob.glob("/usr/share/wallpapers/*/contents/images/*.png"))
    eng.rootContext().setContextProperty("userName", nm)
    sys.path.insert(0, str(BASE.parent)); from common import wallpaper_path
    eng.rootContext().setContextProperty("wallNow", wallpaper_path() or "/usr/share/wallpapers/HyperWave-Ember/contents/images/3840x2160.jpg")
    eng.rootContext().setContextProperty("wallList", [QUrl.fromLocalFile(w).toLocalFile() for w in walls])
    th = lambda w: str(BASE / "thumbs" / (Path(w).parents[2].name + ".png"))
    eng.rootContext().setContextProperty("thumbs", {w: th(w) if os.path.exists(th(w)) else w for w in walls})
    eng.rootContext().setContextProperty("logoPath", QUrl.fromLocalFile(str(BASE.parent / "logo.png")).toString())
    eng.load(QUrl.fromLocalFile(str(BASE / "Oobe.qml")))
    sys.exit(app.exec() if eng.rootObjects() else 1)
