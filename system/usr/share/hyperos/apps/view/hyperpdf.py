#!/usr/bin/env python3
"""Просмотр PDF: hyperpdf.py <файл>. Страницы рисует poppler (pdftoppm) по мере прокрутки, текст ищет pdftotext."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T
import json, os, re, subprocess, sys, threading
from pathlib import Path
B = Path(__file__).resolve().parent; sys.path[:0] = [str(B.parent), str(B.parent.parent)]
from PyQt6.QtCore import QSize, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication, QImage
from PyQt6.QtQuick import QQuickImageProvider
import glassapp

ENV = {**os.environ, "LC_ALL": "C.UTF-8"}
class Pages(QQuickImageProvider):
    """image://pdf/<номер файла>/<страница>/<ширина>: рисуется в отдельном потоке, прокрутка не ждёт."""
    app = None
    def __init__(self): super().__init__(QQuickImageProvider.ImageType.Image, QQuickImageProvider.Flag.ForceAsynchronousImageLoading)
    def requestImage(self, id, size):
        _, n, w = id.split("/")
        try: r = subprocess.run(["pdftoppm", "-f", n, "-l", n, "-singlefile", "-scale-to-x", w, "-scale-to-y", "-1", *self.app.pw(), str(self.app.f)], capture_output=True, timeout=40); im = QImage.fromData(r.stdout)
        except Exception: im = QImage()
        if im.isNull(): im = QImage(8, 8, QImage.Format.Format_RGB32); im.fill(0xffffff)
        return im, im.size()

class App(glassapp.Base):
    changed = pyqtSignal(); found = pyqtSignal(); toast = pyqtSignal(str); _hits = pyqtSignal(str, object); _picked = pyqtSignal(str)
    def __init__(self):
        super().__init__(); Pages.app = self; self.f = None; self._p = ""; self._sizes = []; self._state = "empty"; self._gen = 0; self._text = None; self._h = []; self._q = ""; self._busy = False
        self._hits.connect(self._on_hits); self._picked.connect(self._on_pick)
        if len(sys.argv) > 1: self.open(sys.argv[1])
    def pw(self): return ["-upw", self._p] if self._p else []
    @pyqtSlot(str)
    def open(self, p):
        p = QUrl(p).toLocalFile() if p.startswith("file:") else p
        if p and Path(p).is_file(): self.f = Path(p).resolve(); self._p = ""; self._load()
    @pyqtSlot(str)
    def unlock(self, pw): self._p = pw; self._load()
    def _load(self):
        self._gen += 1; self._text = None; self._h = []; self._q = ""
        r = subprocess.run(["pdfinfo", "-f", "1", "-l", "100000", *self.pw(), str(self.f)], capture_output=True, text=True, errors="replace", env=ENV)
        self._sizes = [(float(h), float(w)) if int(rot) in (90, 270) else (float(w), float(h)) for w, h, rot in re.findall(r"Page +\d+ size: +([\d.]+) x ([\d.]+).*\n(?:Page +\d+ rot: +(\d+))?", r.stdout.replace("\r", "")) for rot in [rot or 0]]
        self._state = "ok" if self._sizes else "locked" if "assword" in r.stderr else "bad"; self.changed.emit()
    @pyqtProperty(str, notify=changed)
    def state(self): return self._state                               # empty, ok, locked, bad
    @pyqtProperty(bool, notify=changed)
    def again(self): return self._p != ""
    @pyqtProperty(str, notify=changed)
    def name(self): return self.f.name if self.f else ""
    @pyqtProperty(int, notify=changed)
    def gen(self): return self._gen
    @pyqtProperty(list, notify=changed)
    def pages(self): return [h / w for w, h in self._sizes]
    @pyqtProperty(list, notify=found)
    def hits(self): return self._h
    @pyqtSlot(str)
    def find(self, q):
        q = q.strip().lower(); self._q = q
        if not q or self._state != "ok": self._h = []; self.found.emit(); return
        def work():
            if self._text is None:
                try: self._text = subprocess.run(["pdftotext", *self.pw(), str(self.f), "-"], capture_output=True, text=True, errors="replace", timeout=120, env=ENV).stdout.split("\f")
                except Exception: self._text = []
            out = []
            for i, t in enumerate(self._text):
                t = re.sub(r"\s+", " ", t); k = t.lower().find(q)
                if k >= 0: out.append({"p": i + 1, "t": ("…" if k > 24 else "") + t[max(0, k - 24):k + 60], "n": t.lower().count(q)})
            self._hits.emit(q, out)
        threading.Thread(target=work, daemon=True).start()
    def _on_hits(self, q, out):
        if q == self._q: self._h = out; self.found.emit()
    @pyqtSlot(int)
    def copyText(self, n):
        r = subprocess.run(["pdftotext", "-f", str(n), "-l", str(n), "-layout", *self.pw(), str(self.f), "-"], capture_output=True, text=True, errors="replace", env=ENV).stdout.strip("\f\n ")
        if r: QGuiApplication.clipboard().setText(r); self.toast.emit(_T("Текст страницы скопирован"))
        else: self.toast.emit(_T("На этой странице только картинка, текста нет"))
    @pyqtSlot()
    def browser(self):
        if self.f: subprocess.Popen(["firefox", str(self.f)], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    @pyqtSlot()
    def pick(self):
        if self._busy: return
        self._busy = True
        def work():
            q = {"mode": "open", "title": _T("Открыть PDF"), "folder": str(self.f.parent) if self.f else "", "filters": [{"name": "PDF", "rules": [[0, "*.pdf"]]}]}
            try: r = json.loads(subprocess.run([sys.executable, str(B.parent / "finder/hyperfinder.py"), "--pick"], input=json.dumps(q), capture_output=True, text=True).stdout or "[]")
            except Exception: r = []
            self._picked.emit(r[0] if r else "")
        threading.Thread(target=work, daemon=True).start()
    def _on_pick(self, p):
        self._busy = False
        if p: self.open(p)

if __name__ == "__main__": glassapp.start("hyperpdf", B / "Pdf.qml", App, {"pdf": Pages})
