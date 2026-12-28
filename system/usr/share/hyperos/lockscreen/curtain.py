#!/usr/bin/env python3
"""Первая разблокировка после включения. Пока экран закрыт, рабочий стол ещё ни разу не нарисовал обои, и на миг был виден чёрный фон.
Это окно держит под экраном блокировки те же обои, а после пароля закрывается: картинка та же, и смены не видно."""
import os, sys
from pathlib import Path
FLAG = Path("/run/hyperos/start-locked")
if __name__ == "__main__":
    if not FLAG.exists(): sys.exit(0)
    os.environ["QT_QPA_PLATFORM"] = "xcb"
    from PyQt6.QtCore import QTimer, QUrl
    from PyQt6.QtGui import QGuiApplication
    from PyQt6.QtQml import QQmlComponent, QQmlEngine
    app = QGuiApplication(sys.argv[:1]); app.setApplicationName("ksplashqml"); app.setDesktopFileName("ksplashqml")
    e = QQmlEngine(); c = QQmlComponent(e, QUrl.fromLocalFile(str(Path(__file__).with_name("Curtain.qml")))); W = []
    for s in app.screens():
        w = c.create()
        if w is None: sys.exit(1)
        w.setProperty("_q_xcb_wm_window_type", 2); w.setScreen(s); w.setGeometry(s.geometry()); w.show(); W.append(w)
    t = QTimer(); t.setInterval(80); n = [0]
    def look():
        n[0] += 1
        if not FLAG.exists(): t.stop(); QTimer.singleShot(1100, app.quit)
        elif n[0] in (12, 40, 90, 200): [w.raise_() for w in W]
    t.timeout.connect(look); t.start(); sys.exit(app.exec())
