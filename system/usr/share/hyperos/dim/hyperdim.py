#!/usr/bin/env python3
"""Программное затемнение экрана (когда у экрана нет управляемой подсветки: виртуалка, внешний монитор без DDC).
Чёрное окно на весь экран, сквозное для мыши; прозрачность = 1 - яркость. Уровень читается из ~/.config/hyperos/dim.json."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import install
import json, os, sys
from pathlib import Path
from PyQt6.QtCore import QCoreApplication, QFileSystemWatcher, QObject, QTimer, QUrl, pyqtProperty, pyqtSignal

DIM_FILE = Path.home() / ".config/hyperos/dim.json"

class Level(QObject):
    changed = pyqtSignal()
    def __init__(self):
        super().__init__(); self._v = 1.0; self.load()
        self.w = QFileSystemWatcher(self); DIM_FILE.parent.mkdir(parents=True, exist_ok=True)
        self.w.addPath(str(DIM_FILE.parent)); self.w.directoryChanged.connect(self._poke); self.w.fileChanged.connect(self._poke)
        self.t = QTimer(self); self.t.timeout.connect(self.load); self.t.start(5000)
    def _poke(self, *_):
        if DIM_FILE.exists() and str(DIM_FILE) not in self.w.files(): self.w.addPath(str(DIM_FILE))
        self.load()
    def load(self):
        try: v = max(0.12, min(1.0, float(json.loads(DIM_FILE.read_text()).get("level", 1.0))))
        except Exception: v = 1.0
        if abs(v - self._v) > 0.001: self._v = v; self.changed.emit()
    @pyqtProperty(float, notify=changed)
    def level(self): return self._v

if __name__ == "__main__":
    me = str(Path(__file__).resolve())
    def again(*a): os.execv(sys.executable, [sys.executable, me, *a])
    if "--show" not in sys.argv:
        app = QCoreApplication(sys.argv); lv = Level()
        if lv.level < 0.999: again("--show")
        lv.changed.connect(lambda: again("--show") if lv.level < 0.999 else None); sys.exit(app.exec())
    from PyQt6.QtGui import QGuiApplication
    from PyQt6.QtQml import QQmlApplicationEngine
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hyperdim")
    eng = QQmlApplicationEngine(); lv = Level(); eng.rootContext().setContextProperty("lv", lv)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Dim.qml"))))
    off = QTimer(); off.setSingleShot(True); off.setInterval(20000); off.timeout.connect(again)
    lv.changed.connect(lambda: off.start() if lv.level >= 0.999 else off.stop())
    sys.exit(app.exec() if eng.rootObjects() else 1)
