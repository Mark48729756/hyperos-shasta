#!/usr/bin/env python3
"""Меню HyperOS: «Об этом HyperOS», настройки, питание."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T, install
import os, subprocess, sys
from pathlib import Path
from PyQt6.QtCore import QObject, QUrl, pyqtProperty, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine

POWER = str(Path(__file__).resolve().parent.parent / "power" / "hyperpower.py")
ABOUT = Path(__file__).resolve().parent.parent / "about" / "hyperabout.py"
ITEMS = [
    (_T("Об этом HyperOS"), [sys.executable, str(ABOUT)]), None,
    (_T("Системные настройки…"), [sys.executable, str(Path(__file__).resolve().parent.parent / "settings" / "hypersettings.py")]),
    (_T("Магазин приложений…"), [sys.executable, str(Path(__file__).resolve().parent.parent / "apps/store/hyperstore.py")]), None,
    (_T("Заблокировать экран"), ["loginctl", "lock-session"]),
    (_T("Сон"), ["dbus-send", "--system", "--type=method_call", "--dest=org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager.Suspend", "boolean:false"]),
    (_T("Перезагрузить…"), [sys.executable, POWER, "reboot"]),
    (_T("Выключить…"), [sys.executable, POWER, "poweroff"]), None,
    (_T("Завершить сеанс…"), [sys.executable, POWER, "logout"]),
]

class Backend(QObject):
    @pyqtProperty(list, constant=True)
    def items(self): return [{"label": i[0], "sep": False} if i else {"label": "", "sep": True} for i in ITEMS]
    @pyqtSlot(int)
    def run(self, idx):
        it = ITEMS[idx]
        if it:
            try: subprocess.Popen(it[1], start_new_session=True)
            except FileNotFoundError: pass
        QGuiApplication.quit()

import sys as _sys; _sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from common import Blur

if __name__ == "__main__":
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hypermenu")
    eng = QQmlApplicationEngine(); be = Backend(); eng.rootContext().setContextProperty("backend", be)
    bl = Blur("hypermenu"); eng.rootContext().setContextProperty("blur", bl)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Menu.qml"))))
    if eng.rootObjects(): bl.win = eng.rootObjects()[0]
    sys.exit(app.exec() if eng.rootObjects() else 1)
