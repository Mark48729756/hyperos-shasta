#!/usr/bin/env python3
"""HyperBrowser в стиле Safari 26: стеклянная панель, по центру «таблетка» адреса, вкладки, стартовая страница с избранным.
Движок Chromium (QtWebEngine), блокировщик трекеров, HTTPS по умолчанию, приватные окна (--private).
Запускать внутри hyper-sandbox (bubblewrap)."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import install
import json, os, sys
from pathlib import Path
from PyQt6.QtCore import QObject, QUrl, pyqtProperty, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
from PyQt6.QtWebEngineCore import QWebEngineUrlRequestInterceptor
from PyQt6.QtWebEngineQuick import QQuickWebEngineProfile, QtWebEngineQuick
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from common import wallpaper_path

HERE = Path(__file__).resolve().parent
FAV = Path.home() / ".config/hyperbrowser-favorites.json"
DEFAULT_FAV = [{"t": "DuckDuckGo", "u": "https://duckduckgo.com"}, {"t": "Wikipedia", "u": "https://wikipedia.org"},
               {"t": "GitHub", "u": "https://github.com"}, {"t": "YouTube", "u": "https://youtube.com"}]
BLOCK = {"doubleclick.net", "googlesyndication.com", "google-analytics.com", "googletagmanager.com", "adservice.google.com",
         "connect.facebook.net", "scorecardresearch.com", "hotjar.com", "taboola.com", "outbrain.com", "criteo.com", "adnxs.com"}

class Blocker(QWebEngineUrlRequestInterceptor):
    def interceptRequest(self, info):
        h = info.requestUrl().host()
        if any(h == d or h.endswith("." + d) for d in BLOCK): info.block(True)

class Backend(QObject):
    @pyqtProperty(str, constant=True)
    def wallpaper(self): return wallpaper_path()
    @pyqtProperty(str, constant=True)
    def startPage(self): return QUrl.fromLocalFile(str(HERE / "start.html")).toString()
    @pyqtProperty(bool, constant=True)
    def private(self): return "--private" in sys.argv
    @pyqtProperty(list, constant=True)
    def favorites(self):
        try: return json.loads(FAV.read_text())
        except Exception: return DEFAULT_FAV
    @pyqtSlot(str, result=str)
    def resolve(self, t):
        """Адрес или поисковый запрос -> URL. Для сайтов без схемы берётся HTTPS."""
        t = t.strip()
        if not t: return self.startPage
        if "://" in t or t.startswith("about:") or t.startswith("file:"): return t
        if "." in t and " " not in t or t.startswith("localhost"): return "https://" + t
        return "https://duckduckgo.com/?q=" + QUrl.toPercentEncoding(t).data().decode()
    @pyqtSlot(str, str)
    def addFavorite(self, title, url):
        f = list(self.favorites) + [{"t": title[:20], "u": url}]
        FAV.parent.mkdir(parents=True, exist_ok=True); FAV.write_text(json.dumps(f))

if __name__ == "__main__":
    os.environ.setdefault("QT_QPA_PLATFORM", "wayland;xcb")
    QtWebEngineQuick.initialize()
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hyperbrowser")
    blocker = Blocker()
    prof = QQuickWebEngineProfile("" if "--private" in sys.argv else "hyperos", app)
    prof.setUrlRequestInterceptor(blocker)
    eng = QQmlApplicationEngine(); eng.rootContext().setContextProperty("hyperProfile", prof); be = Backend(); eng.rootContext().setContextProperty("backend", be)
    eng.load(QUrl.fromLocalFile(str(HERE / "Browser.qml")))
    sys.exit(app.exec() if eng.rootObjects() else 1)
