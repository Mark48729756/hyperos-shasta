#!/usr/bin/env python3
"""Окно «Обновить HyperOS»: находит установленную систему и обновляет её с флешки. Открывается из меню загрузки флешки."""
import json, os, subprocess, sys, threading
from pathlib import Path
from PyQt6.QtCore import QObject, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
TOOL = ["sudo", "-n", "/usr/local/sbin/hyper-update"]

class Backend(QObject):
    changed = pyqtSignal(); _got = pyqtSignal(list); _line = pyqtSignal(int, str, str)
    def __init__(self):
        super().__init__(); self._list = []; self._st = "search"; self._pct = 0; self._txt = ""; self._got.connect(self._found); self._line.connect(self._step); self.search()
    systems = pyqtProperty("QVariantList", lambda s: s._list, notify=changed); state = pyqtProperty(str, lambda s: s._st, notify=changed)
    pct = pyqtProperty(int, lambda s: s._pct, notify=changed); text = pyqtProperty(str, lambda s: s._txt, notify=changed)
    @pyqtSlot()
    def search(self):
        self._st = "search"; self.changed.emit()
        def work():
            try: out = subprocess.run(TOOL + ["find"], capture_output=True, text=True, timeout=90).stdout
            except (OSError, subprocess.SubprocessError): out = ""
            r = []
            for l in out.splitlines():
                try: r.append(json.loads(l))
                except ValueError: pass
            self._got.emit(r)
        threading.Thread(target=work, daemon=True).start()
    def _found(self, r): self._list = r; self._st = "ready" if r else "none"; self.changed.emit()
    @pyqtSlot(str)
    def start(self, dev):
        if self._st == "work": return
        self._st = "work"; self._pct = 0; self.changed.emit()
        def work():
            end = False
            try:
                p = subprocess.Popen(TOOL + ["run", dev], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
                for l in p.stdout:
                    a = l.rstrip("\n").split("|", 3)
                    if len(a) == 4 and a[0] == "PROGRESS" and a[1].isdigit(): end = a[2] in ("DONE", "ERROR"); self._line.emit(int(a[1]), a[2], a[3])
                p.wait()
            except OSError: pass
            if not end: self._line.emit(0, "ERROR", "")
        threading.Thread(target=work, daemon=True).start()
    def _step(self, pct, st, txt):
        if st == "DONE": self._st = "done"; self._pct = 100
        elif st == "ERROR": self._st = "error"; self._txt = txt
        else: self._pct = max(self._pct, pct); self._txt = st
        self.changed.emit()
    @pyqtSlot(bool)
    def leave(self, reboot):
        if self._st == "work": return
        if reboot: subprocess.Popen(["sudo", "-n", "/usr/bin/systemctl", "reboot"])
        else: QGuiApplication.quit()

if __name__ == "__main__":
    app = QGuiApplication(sys.argv); app.setApplicationName("hyperupdater"); eng = QQmlApplicationEngine(); be = Backend()
    eng.rootContext().setContextProperty("backend", be); eng.rootContext().setContextProperty("logoPath", QUrl.fromLocalFile("/usr/share/hyperos/logo-512.png").toString())
    eng.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parent / "Updater.qml"))); sys.exit(app.exec() if eng.rootObjects() else 1)