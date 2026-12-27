"""Общий запуск стеклянных программ (Музыка, Фото, Магазин): окно QML + app (данные) + blur (стекло KWin)."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import install
import os, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from PyQt6.QtCore import QFileSystemWatcher, QObject, QUrl, pyqtProperty, pyqtSignal
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
from common import Blur, SquircleIcons, is_dark, setup_icons

class Base(QObject):
    darkChanged = pyqtSignal()
    def __init__(self):
        super().__init__(); self._dk = is_dark(); f = str(Path.home() / ".config"); self._dw = QFileSystemWatcher([f] if os.path.isdir(f) else [], self); self._dw.directoryChanged.connect(self._theme)
    def _theme(self, *_):
        d = is_dark()
        if d != self._dk: self._dk = d; self.darkChanged.emit()
    @pyqtProperty(bool, notify=darkChanged)
    def dark(self): return self._dk

def start(name, qml, make, images=None):
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    a = install(QGuiApplication(sys.argv)); a.setApplicationName(name); a.setDesktopFileName(name); setup_icons()
    eng = QQmlApplicationEngine(); eng.addImageProvider("theme", SquircleIcons()); be = make(); [eng.addImageProvider(k, v()) for k, v in (images or {}).items()]; bl = Blur(name)
    eng.rootContext().setContextProperty("app", be); eng.rootContext().setContextProperty("blur", bl)
    eng.load(QUrl.fromLocalFile(str(qml)))
    if not eng.rootObjects(): sys.exit(1)
    bl.win = eng.rootObjects()[0]; r = a.exec(); del eng; sys.exit(r)
