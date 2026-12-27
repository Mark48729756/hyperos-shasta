#!/usr/bin/env python3
"""Окно «Об этом HyperOS»."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T, install
import os, shutil, socket, subprocess, sys
from pathlib import Path
from PyQt6.QtCore import QObject, QUrl, pyqtProperty, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine

BASE = Path(__file__).resolve().parent

def read(p, default=""):
    try: return Path(p).read_text().strip()
    except Exception: return default

def gather():
    cpu = ""
    try:
        for line in Path("/proc/cpuinfo").read_text().splitlines():
            if line.startswith("model name"): cpu = line.split(":", 1)[1].strip(); break
    except Exception: pass
    ram = "—"
    try:
        kb = int([l for l in Path("/proc/meminfo").read_text().splitlines() if l.startswith("MemTotal")][0].split()[1])
        ram = _T("{0} ГБ").format(round(kb / 1024 / 1024))
    except Exception: pass
    gpu = "—"
    try:
        out = subprocess.run(["lspci"], capture_output=True, text=True, timeout=3).stdout
        for l in out.splitlines():
            if any(k in l for k in ("VGA", "3D controller", "Display controller")): gpu = l.split(": ", 1)[1][:60]; break
    except Exception: pass
    du = shutil.disk_usage("/")
    return {"model": read("/sys/class/dmi/id/product_name") or _T("Компьютер"), "hostname": socket.gethostname(),
            "cpu": cpu or "—", "ram": ram, "serial": read("/sys/class/dmi/id/product_serial") or "—", "gpu": gpu,
            "version": read(str(BASE.parent / "version"), "1.0").split("(")[0].strip(),
            "free": _T("Свободно {0} ГБ из {1} ГБ").format(du.free // 10**9, du.total // 10**9),
            "logo": str(BASE.parent / "logo.png")}

class Backend(QObject):
    @pyqtProperty("QVariantMap", constant=True)
    def info(self): return gather()
    @pyqtSlot()
    def more(self):
        try: subprocess.Popen([sys.executable, str(Path(__file__).resolve().parent.parent / "settings" / "hypersettings.py"), "about"], start_new_session=True)
        except FileNotFoundError: pass

import sys as _sys; _sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from common import Blur

if __name__ == "__main__":
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hyperabout")
    eng = QQmlApplicationEngine(); be = Backend(); eng.rootContext().setContextProperty("backend", be)
    bl = Blur("hyperabout"); eng.rootContext().setContextProperty("blur", bl)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("About.qml"))))
    if eng.rootObjects(): bl.win = eng.rootObjects()[0]
    sys.exit(app.exec() if eng.rootObjects() else 1)
