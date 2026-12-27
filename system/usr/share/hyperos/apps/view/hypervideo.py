#!/usr/bin/env python3
"""Видео: hypervideo.py [файл]. Помнит, где остановились, и не даёт экрану погаснуть, пока идёт фильм."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T
import json, os, subprocess, sys, threading
from pathlib import Path
B = Path(__file__).resolve().parent; sys.path[:0] = [str(B.parent), str(B.parent.parent)]
from PyQt6.QtCore import QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtDBus import QDBus, QDBusConnection, QDBusMessage
from glassapp import Base, start

EXT = {".mp4", ".mkv", ".webm", ".mov", ".avi", ".m4v", ".mpg", ".mpeg", ".ts", ".m2ts", ".wmv", ".flv", ".ogv", ".3gp"}
MEM = Path.home() / ".cache/hyperos/video.json"

class App(Base):
    changed = pyqtSignal(); _picked = pyqtSignal(str)
    def __init__(self):
        super().__init__(); self._f = None; self._ck = None; self._busy = False; self._picked.connect(self._on_pick)
        try: self._mem = json.loads(MEM.read_text())
        except Exception: self._mem = {}
        if len(sys.argv) > 1: self.open(sys.argv[1])
    @pyqtProperty(str, notify=changed)
    def url(self): return QUrl.fromLocalFile(str(self._f)).toString() if self._f else ""
    @pyqtProperty(str, notify=changed)
    def name(self): return self._f.stem if self._f else ""
    @pyqtProperty(int, notify=changed)
    def at(self): return int(self._mem.get(str(self._f), 0)) if self._f else 0
    @pyqtSlot(str)
    def open(self, p):
        p = QUrl(p).toLocalFile() if p.startswith("file:") else p
        if p and Path(p).is_file(): self._f = Path(p).resolve(); self.changed.emit()
    def _near(self): return sorted((x for x in self._f.parent.iterdir() if x.suffix.lower() in EXT), key=lambda x: x.name.lower()) if self._f else []
    @pyqtSlot(int, result=bool)
    def step(self, d):
        """Соседнее видео в той же папке."""
        l = self._near(); i = l.index(self._f) + d if self._f in l else -1
        if 0 <= i < len(l): self._f = l[i]; self.changed.emit(); return True
        return False
    @pyqtSlot(int, int)
    def keep(self, pos, dur):
        if not self._f or dur < 120000: return
        self._mem.pop(str(self._f), None)
        if 15000 < pos < dur * 0.96: self._mem[str(self._f)] = pos
        self._mem = dict(list(self._mem.items())[-200:])
        try: MEM.parent.mkdir(parents=True, exist_ok=True); MEM.write_text(json.dumps(self._mem, ensure_ascii=False))
        except OSError: pass
    @pyqtSlot(bool)
    def awake(self, on):
        def call(m, *a):
            q = QDBusMessage.createMethodCall("org.freedesktop.ScreenSaver", "/ScreenSaver", "org.freedesktop.ScreenSaver", m); q.setArguments(list(a)); return QDBusConnection.sessionBus().call(q, QDBus.CallMode.Block, 800).arguments()
        if on and self._ck is None: r = call("Inhibit", "hypervideo", _T("Идёт видео")); self._ck = r[0] if r and isinstance(r[0], int) else None
        elif not on and self._ck is not None:
            from PyQt6.QtCore import QMetaType
            from PyQt6.QtDBus import QDBusArgument
            v = QDBusArgument(); v.add(self._ck, QMetaType.Type.UInt.value); call("UnInhibit", v); self._ck = None
    @pyqtSlot()
    def pick(self):
        if self._busy: return
        self._busy = True
        def work():
            q = {"mode": "open", "title": _T("Открыть видео"), "folder": str(self._f.parent) if self._f else "", "filters": [{"name": _T("Видео"), "rules": [[1, "video/*"]]}]}
            try: r = json.loads(subprocess.run([sys.executable, str(B.parent / "finder/hyperfinder.py"), "--pick"], input=json.dumps(q), capture_output=True, text=True).stdout or "[]")
            except Exception: r = []
            self._picked.emit(r[0] if r else "")
        threading.Thread(target=work, daemon=True).start()
    def _on_pick(self, p):
        self._busy = False
        if p: self.open(p)

if __name__ == "__main__": start("hypervideo", B / "Video.qml", App)
