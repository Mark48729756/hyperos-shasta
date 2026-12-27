#!/usr/bin/env python3
"""Фото HyperOS: снимки из папки «Изображения» по месяцам, папки как альбомы, избранное, просмотр с увеличением."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T
import datetime, json, os, subprocess, sys, threading
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from glassapp import Base, start
from PyQt6.QtCore import QFileSystemWatcher, QMimeData, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication, QImageReader

EXT = {"." + bytes(f).decode() for f in QImageReader.supportedImageFormats()} - {".pdf", ".svgz", ".mng", ".pcx", ".eps", ".ani"} | {".jpg", ".jpeg"}
STATE = Path.home() / ".config/hyperphotos.json"; DB = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "hyperos/photos.json"
MON = [_T("Январь"), _T("Февраль"), _T("Март"), _T("Апрель"), _T("Май"), _T("Июнь"), _T("Июль"), _T("Август"), _T("Сентябрь"), _T("Октябрь"), _T("Ноябрь"), _T("Декабрь")]

def pics_dir():
    try:
        for l in (Path.home() / ".config/user-dirs.dirs").read_text().splitlines():
            if l.startswith("XDG_PICTURES_DIR="): return Path(os.path.expandvars(l.split("=", 1)[1].strip().strip('"')))
    except OSError: pass
    for n in ("Pictures", _T("Изображения")):
        if (Path.home() / n).is_dir(): return Path.home() / n
    return Path.home() / "Pictures"

def shot_time(p, st):
    """Когда снято: из EXIF, иначе время файла."""
    if p.suffix.lower() in (".jpg", ".jpeg", ".heic", ".tif", ".tiff"):
        try:
            from PIL import Image
            with Image.open(p) as im: e = im.getexif(); v = e.get_ifd(0x8769).get(36867) or e.get(306)
            if v: return datetime.datetime.strptime(str(v)[:19], "%Y:%m:%d %H:%M:%S").timestamp()
        except Exception: pass
    return st.st_mtime

class App(Base):
    changed = pyqtSignal(); favChanged = pyqtSignal(); show = pyqtSignal(list, int); _got = pyqtSignal(object); toast = pyqtSignal(str)
    def __init__(self):
        super().__init__(); self._all = []; self._months = []; self._alb = []; self._busy = True; self.dir = pics_dir()
        try: self._fav = set(json.loads(STATE.read_text()).get("fav", []))
        except Exception: self._fav = set()
        self._got.connect(self._apply); self.w = QFileSystemWatcher(self); self.t = QTimer(self); self.t.setSingleShot(True); self.t.timeout.connect(self.scan); self.w.directoryChanged.connect(lambda *_: self.t.start(900)); self.scan()
        fs = [a for a in sys.argv[1:] if not a.startswith("-")]; self._file = bool(fs)
        if fs: QTimer.singleShot(0, lambda: self._open(fs))
    def _open(self, fs):
        ps = [Path(QUrl(a).toLocalFile() if a.startswith("file:") else a).resolve() for a in fs]
        if len(ps) == 1 and ps[0].is_file():
            try: sib = sorted((q for q in ps[0].parent.iterdir() if q.suffix.lower() in EXT), key=lambda q: q.name.lower())
            except OSError: sib = []
            if ps[0] not in sib: sib = [ps[0]]
            self.show.emit([self._item(q, 0) for q in sib], sib.index(ps[0]))
        elif ps: self.show.emit([self._item(q, 0) for q in ps if q.is_file()], 0)
    @staticmethod
    def _item(p, t): return {"p": str(p), "u": QUrl.fromLocalFile(str(p)).toString(), "n": p.name, "t": t}
    @pyqtProperty(bool, constant=True)
    def single(self): return self._file
    def scan(self):
        def work():
            try: old = json.loads(DB.read_text())
            except Exception: old = {}
            out, dirs, new = [], [str(self.dir)], {}
            for r, ds, fs in os.walk(self.dir):
                ds[:] = sorted(d for d in ds if not d.startswith(".")); dirs += [os.path.join(r, d) for d in ds]
                for n in fs:
                    p = Path(r) / n
                    if p.suffix.lower() not in EXT or n.startswith("."): continue
                    try: st = p.stat()
                    except OSError: continue
                    o = old.get(str(p)); t = o[1] if o and o[0] == st.st_mtime else shot_time(p, st); new[str(p)] = [st.st_mtime, t]; out.append(self._item(p, t))
            try: DB.parent.mkdir(parents=True, exist_ok=True); DB.write_text(json.dumps(new))
            except OSError: pass
            out.sort(key=lambda x: -x["t"]); self._got.emit((out, dirs[:400]))
        threading.Thread(target=work, daemon=True).start()
    def _apply(self, r):
        self._all, dirs = r; self._busy = False; alb = {}
        for x in self._all: alb.setdefault(os.path.dirname(x["p"]), []).append(x)
        self._alb = [{"name": _T("Изображения") if Path(k) == self.dir else os.path.basename(k), "path": k, "n": len(v), "cover": v[0]["u"]} for k, v in sorted(alb.items(), key=lambda q: q[0].lower())]
        if self.w.directories(): self.w.removePaths(self.w.directories())
        self.w.addPaths([d for d in dirs if os.path.isdir(d)]); self.changed.emit()
    @pyqtSlot(str, str, result="QVariantList")
    def months(self, what, q):
        """[{title, items}]: what = all | fav | путь папки; q - поиск по имени файла."""
        l = [x for x in self._all if (what == "all" or (what == "fav" and x["p"] in self._fav) or os.path.dirname(x["p"]) == what) and (not q or q in x["n"].lower())]; out = []
        for x in l:
            d = datetime.datetime.fromtimestamp(x["t"]); k = f"{MON[d.month - 1]} {d.year}"
            if not out or out[-1]["title"] != k: out.append({"title": k, "items": []})
            out[-1]["items"].append(x)
        return out
    @pyqtProperty("QVariantList", notify=changed)
    def albums(self): return self._alb
    @pyqtProperty(int, notify=changed)
    def total(self): return len(self._all)
    @pyqtProperty(bool, notify=changed)
    def busy(self): return self._busy
    @pyqtSlot(str, result=bool)
    def isFav(self, p): return p in self._fav
    @pyqtSlot(str)
    def fav(self, p):
        self._fav ^= {p}
        try: STATE.parent.mkdir(parents=True, exist_ok=True); STATE.write_text(json.dumps({"fav": sorted(self._fav)}, ensure_ascii=False))
        except OSError: pass
        self.favChanged.emit()
    @pyqtSlot(str, result=bool)
    def trash(self, p): ok = subprocess.run(["gio", "trash", p], capture_output=True).returncode == 0; self.toast.emit(_T("В Корзине") if ok else _T("Не удалось удалить")); return ok
    @pyqtSlot(str)
    def copy(self, p):
        from PyQt6.QtGui import QImage
        m = QMimeData(); m.setUrls([QUrl.fromLocalFile(p)]); m.setImageData(QImage(p)); QGuiApplication.clipboard().setMimeData(m); self.toast.emit(_T("Скопировано"))
    @pyqtSlot(str)
    def wallpaper(self, p): subprocess.Popen([sys.executable, str(Path(__file__).resolve().parents[2] / "settings/hypersettings.py"), "wallpaper", p], start_new_session=True)
    @pyqtSlot(str, result="QVariantMap")
    def info(self, p):
        try:
            st = os.stat(p); s = QImageReader(p).size(); r = {_T("Имя"): os.path.basename(p), _T("Размер"): f"{s.width()} × {s.height()}", _T("Файл"): _T("{0:.1f} МБ").format(st.st_size / 1e6), _T("Снято"): datetime.datetime.fromtimestamp(shot_time(Path(p), st)).strftime("%d.%m.%Y, %H:%M"), _T("Папка"): os.path.dirname(p)}
            from PIL import Image
            with Image.open(p) as im: e = im.getexif(); cam = " ".join(str(e.get(k, "")).strip() for k in (271, 272)).strip()
            if cam: r[_T("Камера")] = cam
            return r
        except Exception: return {_T("Имя"): os.path.basename(p)}
    @pyqtSlot()
    def openFolder(self): self.dir.mkdir(parents=True, exist_ok=True); subprocess.Popen([sys.executable, str(Path(__file__).resolve().parents[1] / "finder/hyperfinder.py"), str(self.dir)], start_new_session=True)

if __name__ == "__main__": start("hyperphotos", Path(__file__).with_name("Photos.qml"), App)
