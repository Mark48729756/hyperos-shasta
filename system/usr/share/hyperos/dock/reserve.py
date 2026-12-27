#!/usr/bin/env python3
"""Помощник дока: держит место под док для развёрнутых окон (см. Reserve.qml). Запускает его hyperdock.py; завершается вместе с доком."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import install
import ctypes, json, os, signal, sys
from pathlib import Path
ctypes.CDLL(None).prctl(1, signal.SIGTERM)
os.environ["QT_QPA_PLATFORM"] = "wayland"
from PyQt6.QtCore import QFileSystemWatcher, QObject, QTimer, QUrl, pyqtProperty, pyqtSignal
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
CFG = Path.home() / ".config/hyperdock.json"

class Res(QObject):
    changed = pyqtSignal()
    def __init__(self):
        super().__init__(); self._z = 0; self._m = None; self.read()
        self.t = QTimer(self); self.t.timeout.connect(self.read); self.t.start(5000)
        self.w = QFileSystemWatcher([str(CFG.parent)], self); self.w.directoryChanged.connect(self.read)
    def read(self):
        try: m = CFG.stat().st_mtime_ns
        except OSError: m = 0
        if m == self._m: return
        self._m = m
        try: c = json.loads(CFG.read_text())
        except Exception: c = {}
        if not isinstance(c, dict): c = {}
        z = int(c.get("size", 80)) + 32 + 8 if c.get("reserveSpace", True) and not c.get("autohide") else 0
        if z != self._z: self._z = z; self.changed.emit()
    @pyqtProperty(int, notify=changed)
    def zone(self): return self._z

if __name__ == "__main__":
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hyperdockreserve"); app.setQuitOnLastWindowClosed(False)
    r = Res(); e = QQmlApplicationEngine(); e.rootContext().setContextProperty("res", r)
    e.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Reserve.qml"))))
    sys.exit(app.exec() if e.rootObjects() else 1)