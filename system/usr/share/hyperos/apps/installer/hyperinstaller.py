#!/usr/bin/env python3
"""HyperInstaller: открывает .hpk, пользователь тащит иконку в «Приложения»."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T, install
import json, sys, zipfile
sys.path.insert(0, str(__import__('pathlib').Path(__file__).resolve().parent))
import hpkverify
from pathlib import Path
from PyQt6.QtCore import QObject, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine

class Backend(QObject):
    done = pyqtSignal(str)
    def __init__(self, hpk):
        super().__init__(); self.hpk = Path(hpk)
        with zipfile.ZipFile(self.hpk) as z: self.meta = json.loads(z.read("app.json"))
        self.state, self.trustText = hpkverify.check(self.hpk)
        self.target = Path.home() / "Applications" / self.meta["name"]
    @pyqtProperty(str, constant=True)
    def trust(self): return self.trustText
    @pyqtProperty(bool, constant=True)
    def trusted(self): return self.state == "trusted"
    @pyqtProperty(bool, constant=True)
    def allowed(self): return self.state != "invalid"
    @pyqtProperty(str, constant=True)
    def name(self): return self.meta["name"]
    @pyqtProperty(str, constant=True)
    def iconUrl(self):
        d = Path.home() / ".cache" / "hyperinstaller"; d.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(self.hpk) as z: (d / "icon.svg").write_bytes(z.read(self.meta["icon"]))
        return QUrl.fromLocalFile(str(d / "icon.svg")).toString()
    @pyqtSlot()
    def install(self):
        try:
            if not self.allowed: raise ValueError(self.trustText)
            self.target.mkdir(parents=True, exist_ok=True)
            with zipfile.ZipFile(self.hpk) as z:
                for m in z.namelist():
                    if not (self.target / m).resolve().is_relative_to(self.target.resolve()): raise ValueError("bad path")
                z.extractall(self.target)
            icon = self.target / self.meta["icon"]
            desk = Path.home() / ".local/share/applications"; desk.mkdir(parents=True, exist_ok=True)
            (desk / f"hyper-{self.meta['name']}.desktop").write_text(
                f"[Desktop Entry]\nType=Application\nName={self.meta['name']}\nIcon={icon}\n"
                f"Exec=python3 {self.target / self.meta['exec']}\nCategories=Utility;\n")
            self.done.emit("ok")
        except Exception as e: self.done.emit(_T("Ошибка: {0}").format(e))

if __name__ == "__main__":
    if len(sys.argv) < 2: sys.exit("Использование: hyperinstaller.py app.hpk")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hyperinstaller"); app.setDesktopFileName("hyperinstaller"); be = Backend(sys.argv[1])
    eng = QQmlApplicationEngine(); ctx = eng.rootContext()
    sys.path.insert(0, str(Path(__file__).resolve().parents[2])); from common import Blur
    bl = Blur("hyperinstaller"); ctx.setContextProperty("blur", bl); ctx.setContextProperty("backend", be)
    ctx.setContextProperty("assets", QUrl.fromLocalFile(str(Path(__file__).resolve().parent.parent / "assets")).toString())
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Installer.qml"))))
    if not eng.rootObjects(): sys.exit(1)
    bl.win = eng.rootObjects()[0]
    sys.exit(app.exec())
