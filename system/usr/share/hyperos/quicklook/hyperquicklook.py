#!/usr/bin/env python3
"""Быстрый просмотр (как Quick Look): hyperquicklook.py <файл>. Картинки, текст, видео/аудио; Пробел или Esc закрывает."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T, install
import mimetypes, os, sys
from pathlib import Path
from PyQt6.QtCore import QObject, QUrl, pyqtProperty
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from common import SquircleIcons, setup_icons, wallpaper_path

class B(QObject):
    def __init__(self, p): super().__init__(); self.p = Path(p)
    @pyqtProperty(str, constant=True)
    def name(self): return self.p.name
    @pyqtProperty(str, constant=True)
    def url(self): return QUrl.fromLocalFile(str(self.p)).toString()
    @pyqtProperty(str, constant=True)
    def shown(self):
        """У PDF показываем первую страницу."""
        if self.p.suffix.lower() != ".pdf": return self.url
        import base64, subprocess
        try: b = subprocess.run(["pdftoppm", "-f", "1", "-l", "1", "-singlefile", "-scale-to", "1600", "-png", str(self.p)], capture_output=True, timeout=20).stdout
        except Exception: b = b""
        return "data:image/png;base64," + base64.b64encode(b).decode() if b else ""
    @pyqtProperty(str, constant=True)
    def wallpaper(self): return wallpaper_path()
    @pyqtProperty(str, constant=True)
    def kind(self):
        m = (mimetypes.guess_type(str(self.p))[0] or "")
        if m.startswith("image/") or m == "application/pdf": return "image"
        if m.startswith(("video/", "audio/")): return "media"
        if m.startswith("text/") or self.p.suffix in (".py", ".md", ".json", ".sh", ".qml", ".c", ".h", ".cpp", ".js", ".yml", ".yaml", ".toml", ".ini", ".conf"): return "text"
        return "other"
    @pyqtProperty(str, constant=True)
    def text(self):
        try: return self.p.read_text(errors="replace")[:20000]
        except Exception: return ""
    @pyqtProperty(str, constant=True)
    def info(self):
        try: s = self.p.stat().st_size; return _T("{0} Б").format(s) if s < 1024 else _T("{0:.0f} КБ").format(s/1024) if s < 10**6 else _T("{0:.1f} МБ").format(s/10**6)
        except Exception: return ""

if __name__ == "__main__":
    if len(sys.argv) < 2 or not Path(sys.argv[1]).exists(): sys.exit(1)
    os.environ.setdefault("QT_QPA_PLATFORM", "wayland;xcb")
    app = install(QGuiApplication(sys.argv)); setup_icons()
    eng = QQmlApplicationEngine(); eng.addImageProvider("theme", SquircleIcons())
    be = B(sys.argv[1]); eng.rootContext().setContextProperty("backend", be)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("QuickLook.qml"))))
    sys.exit(app.exec() if eng.rootObjects() else 1)
