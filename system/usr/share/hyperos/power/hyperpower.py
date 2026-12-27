#!/usr/bin/env python3
"""Окно подтверждения питания HyperOS: hyperpower.py reboot|poweroff|logout.
Вопрос, кнопки «Отмена» / действие, обратный отсчёт 60 с. Команды идут без терминала и без запроса пароля."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T, install
import os, subprocess, sys
from pathlib import Path
from PyQt6.QtCore import QObject, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine

TEXT = {
    "reboot":   (_T("Перезагрузить компьютер?"), _T("Все открытые приложения будут закрыты."), _T("Перезагрузить")),
    "poweroff": (_T("Выключить компьютер?"), _T("Все открытые приложения будут закрыты."), _T("Выключить")),
    "logout":   (_T("Завершить сеанс?"), _T("Все открытые приложения будут закрыты."), _T("Завершить")),
}
SHUTDOWN = {"reboot": "logoutAndReboot", "poweroff": "logoutAndShutdown", "logout": "logout"}
LOGIN1 = {"reboot": "Reboot", "poweroff": "PowerOff"}

def sh(*a):
    """Запуск без терминала и без ввода пароля. True, если команда отработала."""
    try:
        return subprocess.run(a, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10).returncode == 0
    except Exception:
        return False

def do(action):
    if sh("dbus-send", "--session", "--type=method_call", "--dest=org.kde.Shutdown", "/Shutdown", f"org.kde.Shutdown.{SHUTDOWN[action]}"): return
    if action in LOGIN1 and sh("dbus-send", "--system", "--type=method_call", "--dest=org.freedesktop.login1", "/org/freedesktop/login1",
                               f"org.freedesktop.login1.Manager.{LOGIN1[action]}", "boolean:false"): return
    if action in LOGIN1 and sh("systemctl", LOGIN1[action].lower().replace("poweroff", "poweroff"), "--no-ask-password"): return
    if action == "logout": sh("loginctl", "terminate-session", os.environ.get("XDG_SESSION_ID", ""))

class Backend(QObject):
    tick = pyqtSignal()
    def __init__(self, action):
        super().__init__(); self.action = action; self.left = 60
        self.t = QTimer(self); self.t.timeout.connect(self._tick); self.t.start(1000)
    def _tick(self):
        self.left -= 1; self.tick.emit()
        if self.left <= 0: self.confirm()
    @pyqtProperty(str, constant=True)
    def title(self): return TEXT[self.action][0]
    @pyqtProperty(str, constant=True)
    def body(self): return TEXT[self.action][1]
    @pyqtProperty(str, constant=True)
    def okLabel(self): return TEXT[self.action][2]
    @pyqtProperty(int, notify=tick)
    def secondsLeft(self): return self.left
    @pyqtSlot()
    def confirm(self):
        self.t.stop(); do(self.action); QGuiApplication.quit()
    @pyqtSlot()
    def cancel(self): QGuiApplication.quit()

import sys as _sys; _sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from common import Blur

if __name__ == "__main__":
    action = sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] in TEXT else "poweroff"
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hyperpower")
    eng = QQmlApplicationEngine(); be = Backend(action); eng.rootContext().setContextProperty("backend", be)
    bl = Blur(); eng.rootContext().setContextProperty("blur", bl)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Power.qml"))))
    if eng.rootObjects(): bl.win = eng.rootObjects()[0]
    sys.exit(app.exec() if eng.rootObjects() else 1)
