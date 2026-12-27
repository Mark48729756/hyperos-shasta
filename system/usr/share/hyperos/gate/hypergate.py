#!/usr/bin/env python3
"""Открыть программу под замком: hypergate.py <имя ярлыка> -- <команда...>. Без пароля у учётной записи замка нет.
hypergate.py --ask <имя>: только спросить лицо или пароль. Так окно зовёт служба hyper-applockd, когда программу запускают мимо ярлыка."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T, install
import os, sys
from pathlib import Path
B = Path(__file__).resolve().parent; sys.path[:0] = [str(B), str(B.parent)]

if __name__ == "__main__":
    a = sys.argv[1:]; ask = a[:1] == ["--ask"]; a = a[1:] if ask else a; i = a.index("--") if "--" in a else len(a); app_id = a[0] if a and i else ""; cmd = a[i + 1:]
    import lockclient
    if not cmd and not ask: sys.exit("использование: hypergate.py ярлык -- команда")
    from gatecore import Gate, has_password
    def go(): os.execvp(cmd[0], cmd)
    if not has_password(): go() if cmd else sys.exit(0)
    if not ask and app_id not in ((lockclient.call(cmd="list") or {}).get("apps") or [app_id]): lockclient.call(cmd="set", app=app_id, on=True)
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    from PyQt6.QtCore import QObject, QTimer, QUrl, pyqtProperty
    from PyQt6.QtGui import QGuiApplication
    from PyQt6.QtQml import QQmlApplicationEngine
    from common import Blur, SquircleIcons, is_dark, list_apps, setup_icons
    q = install(QGuiApplication(sys.argv[:1])); q.setApplicationName("hypergate"); q.setDesktopFileName("hypergate"); setup_icons()
    e = next((x for x in list_apps() if x["id"] == app_id), {"name": app_id, "icon": "system-lock-screen"})
    class App(QObject):
        name = pyqtProperty(str, lambda s: e["name"], constant=True); icon = pyqtProperty(str, lambda s: e["icon"], constant=True); dark = pyqtProperty(bool, lambda s: is_dark(), constant=True)
    ap, g, bl = App(), Gate(app_id), Blur("hypergate"); eng = QQmlApplicationEngine(); eng.addImageProvider("theme", SquircleIcons()); c = eng.rootContext()
    c.setContextProperty("app", ap); c.setContextProperty("gate", g); c.setContextProperty("blur", bl); ok = []
    g.opened.connect(lambda: (ok.append(1), QTimer.singleShot(260 if g.face else 60, q.quit)))
    eng.load(QUrl.fromLocalFile(str(B / "Gate.qml")))
    if not eng.rootObjects(): sys.exit(1)
    bl.win = eng.rootObjects()[0]; q.exec(); g.stop()
    if ask:
        if not ok: lockclient.call(cmd="cancel", app=app_id)
        sys.exit(0)
    if ok:
        os.environ.pop("QT_QPA_PLATFORM", None) if os.environ.get("QT_QPA_PLATFORM") == "xcb" and "QT_QPA_PLATFORM" not in " ".join(cmd) and not any("/hyperos/" in x for x in cmd) else None
        eng.rootObjects()[0].hide(); q.processEvents(); go()
