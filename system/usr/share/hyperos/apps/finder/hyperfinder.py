#!/usr/bin/env python3
"""Finder (HyperOS): настоящий файловый менеджер. PyQt6 + QML.
Виды: значки, список, колонки, галерея. Боковая панель с местами и дисками, строка пути, поиск, сортировка,
копировать/вставить/переместить, переименовать, дубликат, архив, Корзина (стандарт FreeDesktop: восстановление, очистка),
«Приложения» = установленные программы, быстрый просмотр (Пробел), перетаскивание в папки и боковую панель."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T, install
import fnmatch, hashlib, json, threading
import configparser, datetime, os, shlex, shutil, subprocess, sys, time, zipfile
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from urllib.parse import quote, unquote
from PyQt6.QtCore import QFileSystemWatcher, QMimeDatabase, QObject, QRectF, QStorageInfo, QTimer, QUrl, Qt, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QBrush, QColor, QFont, QGuiApplication, QLinearGradient, QPainter, QPainterPath, QPen, QPixmap
from PyQt6.QtQml import QQmlApplicationEngine
from PyQt6.QtQuick import QQuickImageProvider
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import arcs
from common import SquircleIcons, list_apps, play_sound, setup_icons, trash_icon_path, wallpaper_path

HOME = Path.home()
TRASH = Path(os.environ.get("XDG_DATA_HOME", HOME / ".local/share")) / "Trash"
APPS = "apps://"
ARC = "arc:"
CACHE = Path(os.environ.get("XDG_CACHE_HOME", HOME / ".cache")) / "hyperos/arc"
OFFICE = {"xls", "xlsx", "ods", "ppt", "pptx", "odp"}
MIME = QMimeDatabase()
def arc_split(p): a, _, i = p[len(ARC):].partition("//"); return a, i
def arc_join(a, i): return f"{ARC}{a}//{i}"
IMG = {".png", ".jpg", ".jpeg", ".gif", ".webp", ".bmp", ".svg", ".tif", ".tiff", ".avif"}
CFG = HOME / ".config/hyperfinder.ini"

def xdg(name, fallback):
    try:
        for l in (HOME / ".config/user-dirs.dirs").read_text().splitlines():
            if l.startswith(f"XDG_{name}_DIR="): return Path(os.path.expandvars(l.split("=", 1)[1].strip().strip('"')))
    except OSError: pass
    return HOME / fallback

def human(n):
    for u in (_T("Б"), _T("КБ"), _T("МБ"), _T("ГБ"), _T("ТБ")):
        if n < 1000 or u == _T("ТБ"): return f"{n:.0f} {u}" if u == _T("Б") else f"{n:.1f} {u}".replace(".0 ", " ")
        n /= 1000

def fdate(ts):
    d = datetime.datetime.fromtimestamp(ts); now = datetime.datetime.now()
    if d.date() == now.date(): return _T("Сегодня, ") + d.strftime("%H:%M")
    if d.date() == (now - datetime.timedelta(days=1)).date(): return _T("Вчера, ") + d.strftime("%H:%M")
    return d.strftime("%d.%m.%Y, %H:%M")

PALETTE = {"pdf": "#e5484d", "doc": "#2f6fed", "docx": "#2f6fed", "odt": "#2f6fed", "txt": "#8e8e93", "md": "#8e8e93", "xls": "#1f9d55", "xlsx": "#1f9d55", "csv": "#1f9d55",
           "ppt": "#f76808", "pptx": "#f76808", "zip": "#a07840", "gz": "#a07840", "xz": "#a07840", "7z": "#a07840", "rar": "#a07840", "iso": "#6e56cf",
           "mp3": "#e93d82", "flac": "#e93d82", "wav": "#e93d82", "ogg": "#e93d82", "mp4": "#8e4ec6", "mkv": "#8e4ec6", "mov": "#8e4ec6", "py": "#3b82c4", "js": "#d6a500",
           "html": "#e5702a", "json": "#8e8e93", "sh": "#30a46c", "deb": "#d6409f", "hpk": "#0a84ff"}

def draw_icon(kind, ext, s):
    pm = QPixmap(s, s); pm.fill(Qt.GlobalColor.transparent)
    p = QPainter(pm); p.setRenderHints(QPainter.RenderHint.Antialiasing | QPainter.RenderHint.TextAntialiasing)
    if kind == "disk":
        body = QPainterPath(); body.addRoundedRect(QRectF(s * .08, s * .30, s * .84, s * .42), s * .10, s * .10)
        g = QLinearGradient(0, s * .30, 0, s * .72); g.setColorAt(0, QColor("#e3e6ec")); g.setColorAt(1, QColor("#9aa0ab"))
        p.setPen(QPen(QColor(0, 0, 0, 60), max(1, s * .015))); p.setBrush(QBrush(g)); p.drawPath(body)
        p.setPen(Qt.PenStyle.NoPen); p.setBrush(QColor("#3a3d45")); p.drawRoundedRect(QRectF(s * .16, s * .58, s * .40, s * .05), s * .02, s * .02)
        p.setBrush(QColor("#30d158")); p.drawEllipse(QRectF(s * .76, s * .56, s * .08, s * .08))
    elif kind in ("dir", "trash", "appdir", "arc"):
        top, bot = (QColor("#7cc8ff"), QColor("#2a8cf0")) if kind in ("dir", "appdir") else (QColor("#ffd98a"), QColor("#eda63a")) if kind == "arc" else (QColor("#c9ced6"), QColor("#8e949e"))
        back = QPainterPath(); back.addRoundedRect(QRectF(s * .06, s * .16, s * .88, s * .72), s * .09, s * .09)
        tab = QPainterPath(); tab.addRoundedRect(QRectF(s * .06, s * .10, s * .38, s * .16), s * .05, s * .05)
        p.setPen(Qt.PenStyle.NoPen); p.setBrush(QColor(top).darker(112)); p.drawPath(back.united(tab))
        g = QLinearGradient(0, s * .28, 0, s * .88); g.setColorAt(0, top); g.setColorAt(1, bot)
        front = QPainterPath(); front.addRoundedRect(QRectF(s * .06, s * .28, s * .88, s * .60), s * .09, s * .09)
        p.setBrush(QBrush(g)); p.drawPath(front)
        p.setPen(QPen(QColor(255, 255, 255, 120), max(1, s * .012))); p.drawLine(int(s * .12), int(s * .295), int(s * .88), int(s * .295))
        if kind == "arc":
            p.setPen(Qt.PenStyle.NoPen)
            for i in range(7): p.setBrush(QColor(255, 255, 255, 235)); p.drawRoundedRect(QRectF(s * (.445 if i % 2 else .50), s * (.29 + i * .045), s * .055, s * .034), s * .01, s * .01)
            p.setBrush(QColor("#8a5a12")); p.drawRoundedRect(QRectF(s * .455, s * .61, s * .09, s * .15), s * .035, s * .035); p.setBrush(QColor("#ffd98a")); p.drawRoundedRect(QRectF(s * .485, s * .69, s * .03, s * .045), s * .012, s * .012)
    else:
        w, h, x, y = s * .66, s * .84, s * .17, s * .08
        page = QPainterPath(); fold = s * .2
        page.moveTo(x, y + s * .06); page.quadTo(x, y, x + s * .06, y); page.lineTo(x + w - fold, y); page.lineTo(x + w, y + fold)
        page.lineTo(x + w, y + h - s * .06); page.quadTo(x + w, y + h, x + w - s * .06, y + h); page.lineTo(x + s * .06, y + h)
        page.quadTo(x, y + h, x, y + h - s * .06); page.closeSubpath()
        g = QLinearGradient(0, y, 0, y + h); g.setColorAt(0, QColor("#ffffff")); g.setColorAt(1, QColor("#e6e9ef"))
        p.setPen(QPen(QColor(0, 0, 0, 55), max(1, s * .012))); p.setBrush(QBrush(g)); p.drawPath(page)
        tri = QPainterPath(); tri.moveTo(x + w - fold, y); tri.lineTo(x + w - fold, y + fold); tri.lineTo(x + w, y + fold); tri.closeSubpath()
        p.setBrush(QColor("#d3d8e0")); p.drawPath(tri)
        label = (ext or "").upper()[:4]
        if label:
            c = QColor(PALETTE.get((ext or "").lower(), "#6b7280")); bh = s * .2
            p.setPen(Qt.PenStyle.NoPen); p.setBrush(c); p.drawRoundedRect(QRectF(x + w * .08, y + h * .56, w * .84, bh), s * .04, s * .04)
            f = QFont("Inter"); f.setBold(True); f.setPixelSize(max(6, int(s * .12 if len(label) < 4 else s * .10))); p.setFont(f)
            p.setPen(QColor("white")); p.drawText(QRectF(x + w * .08, y + h * .56, w * .84, bh), Qt.AlignmentFlag.AlignCenter, label)
    p.end(); return pm

class FileIcons(QQuickImageProvider):
    """image://fi/<kind>/<ext>"""
    def __init__(self): super().__init__(QQuickImageProvider.ImageType.Pixmap); self.c = {}
    def requestPixmap(self, id, requested):
        s = requested.width() if requested.width() > 0 else 128
        kind, _, ext = id.partition("/")
        if kind == "bin":
            pm = QPixmap(trash_icon_path())
            if not pm.isNull(): pm = pm.scaled(s, s, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation); return pm, pm.size()
        k = (kind, ext, s)
        if k not in self.c: self.c[k] = draw_icon(kind, ext, s)
        pm = self.c[k]; return pm, pm.size()

def trash_info(name):
    f = TRASH / "info" / (name + ".trashinfo")
    cp = configparser.RawConfigParser(strict=False, interpolation=None)
    try: cp.read(f, encoding="utf-8"); return unquote(cp["Trash Info"]["Path"]), cp["Trash Info"].get("DeletionDate", "")
    except Exception: return "", ""

def unique(dst: Path):
    if not dst.exists(): return dst
    stem, suf, i = dst.stem, dst.suffix, 2
    if dst.is_dir() and not dst.is_symlink(): stem, suf = dst.name, ""
    while True:
        c = dst.with_name(f"{stem} {i}{suf}")
        if not c.exists(): return c
        i += 1

def posix_name(i): return i.rpartition("/")[2]

def sweep():
    """Временные файлы из архивов старше двух дней больше не нужны."""
    try:
        for d in CACHE.iterdir():
            if d.is_dir() and time.time() - d.stat().st_mtime > 172800: shutil.rmtree(d, ignore_errors=True)
    except OSError: pass

class Backend(QObject):
    changed = pyqtSignal(); viewChanged = pyqtSignal(); toast = pyqtSignal(str)
    jobChanged = pyqtSignal(); needPassword = pyqtSignal(str, bool); _step = pyqtSignal(float); _ended = pyqtSignal(object); _read = pyqtSignal(str, object)
    def __init__(self, start: str):
        super().__init__()
        self._p = start; self._back = []; self._fwd = []; self._clip = []; self._cut = False; self._q = ""
        self._sort, self._asc, self._hidden, self._view = "name", True, False, "icons"
        cp = configparser.RawConfigParser()
        try:
            cp.read(CFG); s = cp["finder"]; self._sort = s.get("sort", "name"); self._asc = s.getboolean("asc", True)
            self._hidden = s.getboolean("hidden", False); self._view = s.get("view", "icons")
        except Exception: pass
        self._entries = []; self._status = ""
        self._arcs = {}; self._job = None; self._stop = False; self._retry = None; self._reading = ""; self._pend = {}
        self._step.connect(self._on_step); self._ended.connect(self._on_end); self._read.connect(self._on_read)
        self.w = QFileSystemWatcher(self); self.w.directoryChanged.connect(lambda _: QTimer.singleShot(150, self.refresh))
        self.refresh()
    def save(self):
        cp = configparser.RawConfigParser(); cp["finder"] = {"sort": self._sort, "asc": str(self._asc), "hidden": str(self._hidden), "view": self._view}
        try: CFG.parent.mkdir(parents=True, exist_ok=True); cp.write(CFG.open("w"))
        except OSError: pass

    @pyqtProperty(str, notify=changed)
    def path(self): return self._p
    @pyqtProperty(str, notify=changed)
    def title(self):
        if self._p == APPS: return _T("Приложения")
        if self._p == "trash://": return _T("Корзина")
        if self.inArc: a, i = arc_split(self._p); return posix_name(i) or Path(a).name
        for g in self._known():
            if g[1] == self._p: return g[0]
        return Path(self._p).name or _T("Компьютер")
    def _known(self):
        if not hasattr(self, "_kn"): self._kn = [(_T(n), str(xdg(k, d))) for n, k, d in (("Рабочий стол", "DESKTOP", "Desktop"), ("Документы", "DOCUMENTS", "Documents"), ("Загрузки", "DOWNLOAD", "Downloads"), ("Изображения", "PICTURES", "Pictures"), ("Музыка", "MUSIC", "Music"), ("Видео", "VIDEOS", "Videos"))] + [(_T("Домой"), str(HOME))]
        return self._kn
    @pyqtProperty(bool, notify=changed)
    def canBack(self): return bool(self._back)
    @pyqtProperty(bool, notify=changed)
    def canForward(self): return bool(self._fwd)
    @pyqtProperty(bool, notify=changed)
    def inTrash(self): return self._p == "trash://"
    @pyqtProperty(bool, notify=changed)
    def inApps(self): return self._p == APPS
    @pyqtProperty(list, notify=changed)
    def entries(self): return self._entries
    @pyqtProperty(str, notify=changed)
    def status(self): return self._status
    @pyqtProperty(list, notify=changed)
    def crumbs(self):
        if self._p in (APPS, "trash://"): return [{"name": self.title, "path": self._p}]
        a, i = arc_split(self._p) if self.inArc else (self._p, "")
        out, p = [], Path(a).parent if self.inArc else Path(a)
        for q in [p, *p.parents]: out.append({"name": q.name or _T("Компьютер"), "path": str(q)})
        out.reverse()
        if self.inArc:
            if a.startswith(str(CACHE)): out = []
            out.append({"name": Path(a).name, "path": arc_join(a, "")}); q = ""
            for x in i.split("/") if i else []: q = f"{q}/{x}".strip("/"); out.append({"name": x, "path": arc_join(a, q)})
        return out
    @pyqtProperty(bool, notify=changed)
    def inArc(self): return self._p.startswith(ARC)
    @pyqtProperty(bool, notify=changed)
    def blind(self): z = self._arcs.get(arc_split(self._p)[0]) if self.inArc else None; return bool(z and z[1].blind)
    @pyqtProperty(bool, notify=changed)
    def reading(self): return self.inArc and self._reading == arc_split(self._p)[0]
    @pyqtProperty(str, notify=viewChanged)
    def view(self): return self._view
    @pyqtProperty(str, notify=viewChanged)
    def sortKey(self): return self._sort
    @pyqtProperty(bool, notify=viewChanged)
    def asc(self): return self._asc
    @pyqtProperty(bool, notify=viewChanged)
    def hidden(self): return self._hidden
    @pyqtProperty(int, notify=changed)
    def clipCount(self): return len(self._clip)
    @pyqtProperty(str, constant=True)
    def wallpaper(self): return wallpaper_path()
    @pyqtProperty(list, constant=True)
    def places(self):
        def d(n, p, ic): return {"name": n, "path": str(p), "icon": ic}
        fav = [d(_T("Приложения"), APPS, "app"), d(_T("Рабочий стол"), xdg("DESKTOP", "Desktop"), "dir"), d(_T("Документы"), xdg("DOCUMENTS", "Documents"), "dir"),
               d(_T("Загрузки"), xdg("DOWNLOAD", "Downloads"), "dir")]
        loc = [d(_T("Домой"), HOME, "home"), d(_T("Изображения"), xdg("PICTURES", "Pictures"), "dir"), d(_T("Музыка"), xdg("MUSIC", "Music"), "dir"),
               d(_T("Видео"), xdg("VIDEOS", "Videos"), "dir"), d(_T("Корзина"), "trash://", "trash")]
        return [{"title": _T("Избранное"), "items": fav}, {"title": _T("Места"), "items": loc}]
    @pyqtSlot(result=list)
    def volumes(self):
        out = [{"name": _T("Компьютер"), "path": "/", "icon": "disk", "free": human(QStorageInfo.root().bytesAvailable())}]
        for v in QStorageInfo.mountedVolumes():
            r = v.rootPath()
            if r.startswith(("/media/", "/run/media/", "/mnt/")) and bytes(v.device()).startswith(b"/dev/") and v.device() != QStorageInfo.root().device() and v.isValid() and v.isReady():
                out.append({"name": v.displayName() or Path(r).name, "path": r, "icon": "disk", "free": human(v.bytesAvailable())})
        return out

    def _entry(self, e: Path, name=None, trash=False):
        try: st = e.stat()
        except OSError: return None
        isdir = e.is_dir()
        ext = "" if isdir else e.suffix.lstrip(".")
        if isdir: kt = _T("Папка")
        else:
            try: kt = MIME.mimeTypeForFile(str(e), QMimeDatabase.MatchMode.MatchExtension).comment() or _T("Документ")
            except Exception: kt = _T("Документ")
        return {"name": name or e.name, "path": str(e), "kind": "dir" if isdir else "file", "ext": ext, "img": (not isdir) and e.suffix.lower() in IMG,
                "arc": (not isdir) and arcs.is_archive(e.name), "size": -1 if isdir else st.st_size, "sizeText": "—" if isdir else human(st.st_size), "mtime": st.st_mtime, "date": fdate(st.st_mtime), "type": kt}
    def _list(self, path):
        out = []
        if path.startswith(ARC):
            a, i = arc_split(path); z = self._arc(a)
            for n, x in z.children(i) if z else []:
                if n.startswith(".") and not self._hidden: continue
                out.append(self._arc_entry(a, f"{i}/{n}".strip("/"), x))
        elif path == APPS:
            for a in list_apps():
                out.append({"name": a["name"], "path": "app:" + a["id"], "kind": "app", "ext": "", "icon": a["icon"], "img": False, "size": -1, "sizeText": "—",
                            "mtime": 0, "date": "—", "type": _T("Программа"), "exec": a["exec"]})
            ap = HOME / "Applications"
            if ap.is_dir():
                for e in ap.iterdir():
                    x = self._entry(e)
                    if x: out.append(x)
        elif path == "trash://":
            fd = TRASH / "files"
            if fd.is_dir():
                for e in fd.iterdir():
                    x = self._entry(e)
                    if x:
                        orig, when = trash_info(e.name); x["orig"] = orig; x["type"] = _T("В Корзине"); out.append(x)
        else:
            try:
                for e in Path(path).iterdir():
                    if e.name.startswith(".") and not self._hidden: continue
                    x = self._entry(e)
                    if x: out.append(x)
            except OSError: pass
        if self.ask: out = [x for x in out if self._match(x)]
        key = {"name": lambda x: x["name"].lower(), "date": lambda x: x["mtime"], "size": lambda x: x["size"], "kind": lambda x: (x["type"], x["name"].lower())}[self._sort]
        out.sort(key=key, reverse=not self._asc)
        if self._sort == "name": out.sort(key=lambda x: x["kind"] != "dir")
        return out
    @pyqtSlot(str, result=list)
    def listDir(self, path): return self._list(path) if (path == APPS or path.startswith(ARC) or Path(path).is_dir()) else []
    def _arc_entry(self, a, inner, x):
        n = posix_name(inner); ext = "" if x["dir"] else Path(n).suffix.lstrip(".")
        kt = _T("Папка") if x["dir"] else MIME.mimeTypeForFile(n, QMimeDatabase.MatchMode.MatchExtension).comment() or _T("Документ")
        return {"name": n, "path": arc_join(a, inner), "kind": "dir" if x["dir"] else "file", "ext": ext, "img": False, "arc": not x["dir"] and arcs.is_archive(n), "size": -1 if x["dir"] else x["size"],
                "sizeText": "—" if x["dir"] else human(x["size"]), "mtime": x["mtime"], "date": fdate(x["mtime"]) if x["mtime"] > 0 else "—", "type": kt}
    def _arc(self, a):
        """Содержимое архива. Большой .tar.gz приходится прочитать целиком, поэтому читаем в фоне, окно не замирает."""
        try: st = os.stat(a); key = (st.st_mtime_ns, st.st_size)
        except OSError: return None
        if a in self._arcs and self._arcs[a][0] == key: return self._arcs[a][1]
        if self._reading == a: return None
        self._reading = a
        def work():
            try: r = (key, arcs.Archive(a))
            except Exception as e: r = e
            self._read.emit(a, r)
        threading.Thread(target=work, daemon=True).start(); return None
    def _on_read(self, a, r):
        if self._reading == a: self._reading = ""
        if isinstance(r, tuple):
            self._arcs[a] = r
            if self.inArc and arc_split(self._p)[0] == a: self.refresh()
            f = self._pend.pop(a, None); f and f()
        else:
            self._pend.pop(a, None); self.toast.emit(_T("Архив повреждён или его формат неизвестен"))
            if self.inArc and arc_split(self._p)[0] == a: self._p = str(Path(a).parent) if not a.startswith(str(CACHE)) else str(HOME); self.refresh()
    @pyqtProperty("QVariantMap", notify=jobChanged)
    def job(self): return self._job or {"on": False, "text": "", "p": 0}
    def _on_step(self, p):
        if self._job and (p < 0 or abs(p - self._job["p"]) > 0.004 or p >= 1): self._job["p"] = p; self.jobChanged.emit()
    @pyqtSlot()
    def cancelJob(self): self._stop = True
    def _run(self, text, fn, after, retry=None):
        """Долгое дело в фоне. fn(progress, stop) возвращает результат, after(result) выполняется в окне."""
        if self._job: self.toast.emit(_T("Дождитесь, пока закончится текущее действие")); return
        self._stop = False; self._job = {"on": True, "text": text, "p": 0.0}; self.jobChanged.emit()
        def work():
            try: r = ("ok", fn(self._step.emit, lambda: self._stop))
            except Exception as e: r = ("bad", e)
            self._ended.emit((r, after, retry))
        threading.Thread(target=work, daemon=True).start()
    def _on_end(self, x):
        (ok, r), after, retry = x; self._job = None; self.jobChanged.emit()
        if ok == "ok": after(r)
        elif isinstance(r, arcs.NeedPassword) and retry: self._retry = retry; self.needPassword.emit(retry[0], retry[2])
        elif not isinstance(r, arcs.Cancelled): self.toast.emit(_T("Не хватает места на диске") if isinstance(r, arcs.NoRoom) else _T("Архив повреждён или его формат неизвестен") if isinstance(r, arcs.Broken) else _T("Ошибка: {0}").format(getattr(r, "strerror", None) or r))
        self.refresh()
    @pyqtSlot(str)
    def password(self, pw):
        r, self._retry = self._retry, None
        if r and pw: r[1](pw)
    def _unpack(self, a, members, dst, after, pw=""):
        z = self._arc(a)
        if z is None: self._pend[a] = lambda: self._unpack(a, members, dst, after, pw); return
        self._run(_T("Распаковываю «{0}»").format(Path(a).name), lambda p, s: z.extract(dst, members, pw, p, s), after, (Path(a).name, lambda q: self._unpack(a, members, dst, after, q), pw != ""))
    @pyqtSlot(list)
    def extract(self, paths):
        """Распаковать: выбранные архивы, выбранное внутри архива или весь открытый архив. Рядом с самим архивом, а если туда нельзя писать, в «Загрузки»."""
        inner = [arc_split(p) for p in paths if p.startswith(ARC)]
        if self.inArc: a = arc_split(self._p)[0]; todo = [(a, [i for _, i in inner] or None)]
        else: todo = [(p, None) for p in paths if arcs.is_archive(p) and Path(p).is_file()]
        def nxt(res=None):
            if res: self.toast.emit(_T("Распаковано: {0}").format(", ".join(Path(r).name for r in res[:3])))
            if not todo: res and not self.inArc and self.made.emit([str(r) for r in res]); return
            a, m = todo.pop(0); d = Path(a).parent
            if a.startswith(str(CACHE)) or not os.access(d, os.W_OK): d = xdg("DOWNLOAD", "Downloads"); d.mkdir(parents=True, exist_ok=True)
            self._unpack(a, m, d, nxt)
        nxt()
    made = pyqtSignal(list)
    def _peek(self, path, then):
        """Файл из архива нужен другой программе: достаём только его во временную папку, без права изменять."""
        a, i = arc_split(path); st = os.stat(a); d = CACHE / hashlib.sha1(f"{a}|{st.st_mtime_ns}|{i}".encode()).hexdigest()[:16]; f = d / posix_name(i)
        if f.exists(): then(str(f)); return
        d.mkdir(parents=True, exist_ok=True)
        def done(res):
            if res: os.chmod(res[0], 0o400); then(res[0])
        self._unpack(a, [i], d, done)
    def refresh(self):
        if self._q:
            return
        self._entries = self._list(self._p)
        n = len(self._entries); sel = ""
        if self._p == "trash://": self._status = _T("Объектов: {0}").format(n)
        elif self._p == APPS: self._status = _T("Программ: {0}").format(n)
        elif self.inArc:
            z = self._arcs.get(arc_split(self._p)[0]); self._status = _T("Читаю архив…") if self.reading else _T("Объектов: {0}, всего в архиве {1}").format(n, human(z[1].total)) if z else ""
        else: self._status = _T("Объектов: {0}, свободно {1}").format(n, human(shutil.disk_usage(self._p).free)) if Path(self._p).exists() else ""
        if self.w.directories(): self.w.removePaths(self.w.directories())
        watch = TRASH / "files" if self._p == "trash://" else Path(self._p)
        if watch.is_dir(): self.w.addPath(str(watch))
        self.changed.emit()

    @pyqtSlot(str)
    def go(self, path, push=True):
        if path in (APPS, "trash://") or path.startswith(ARC) or Path(path).is_dir():
            if path != self._p and push: self._back.append(self._p); self._fwd.clear()
            self._p = path; self._q = ""; self.refresh()
    @pyqtSlot()
    def back(self):
        if self._back: self._fwd.append(self._p); self._p = self._back.pop(); self._q = ""; self.refresh()
    @pyqtSlot()
    def forward(self):
        if self._fwd: self._back.append(self._p); self._p = self._fwd.pop(); self._q = ""; self.refresh()
    @pyqtSlot()
    def up(self):
        if self.inArc:
            a, i = arc_split(self._p); self.go(arc_join(a, i.rpartition("/")[0]) if i else str(Path(a).parent) if not a.startswith(str(CACHE)) else str(HOME))
        elif self._p not in (APPS, "trash://") and Path(self._p).parent != Path(self._p): self.go(str(Path(self._p).parent))
    ask = None; _flt = -1
    pickChanged = pyqtSignal()
    @pyqtProperty("QVariantMap", notify=pickChanged)
    def picker(self): return {**self.ask, "names": [f["name"] for f in self.ask["filters"]], "cur": self._flt} if self.ask else {}
    def _match(self, x):
        if not self.ask or self.ask["mode"] == "dir" or not 0 <= self._flt < len(self.ask["filters"]) or x["kind"] == "dir": return x["kind"] == "dir" or not self.ask or self.ask["mode"] != "dir"
        n = x["name"].lower()
        for kind, v in self.ask["filters"][self._flt]["rules"]:
            if kind == 0 and fnmatch.fnmatch(n, v.lower()): return True
            if kind == 1:
                m = MIME.mimeTypeForFile(n, QMimeDatabase.MatchMode.MatchExtension)
                if m.inherits(v) or fnmatch.fnmatch(m.name(), v): return True
        return False
    @pyqtSlot(int)
    def setFilter(self, i): self._flt = i; self.pickChanged.emit(); self.refresh()
    @pyqtSlot(list, str, bool, result=str)
    def choose(self, paths, name, sure):
        """Подтверждение выбора. Возвращает "exists", если файл с таким именем уже есть и надо переспросить."""
        a = self.ask; out = []
        if a["mode"] == "save":
            name = name.strip().replace("/", "-")
            if not name or not self._writable(): return ""
            f = Path(self._p) / name
            if f.exists() and not sure: return "exists"
            out = [str(f)]
        elif a["mode"] == "dir": out = [p for p in paths if Path(p).is_dir()][:1] or ([self._p] if self._writable() else [])
        else:
            dirs = [p for p in paths if Path(p).is_dir()]
            if len(paths) == 1 and dirs: self.go(dirs[0]); return ""
            out = [p for p in paths if Path(p).is_file()]
            if not a["multiple"]: out = out[:1]
        if out: print(json.dumps(out), flush=True); QGuiApplication.exit(0)
        return ""
    @pyqtSlot(str)
    def open(self, path):
        if self.ask and not path.startswith("app:") and not Path(path).is_dir():
            if self.ask["mode"] == "open": self.choose([path], "", False)
            return
        if path.startswith("app:"):
            a = next((a for a in list_apps() if a["id"] == path[4:]), None)
            if a:
                cmd = [c for c in shlex.split(a["exec"]) if not c.startswith("%")]
                try: subprocess.Popen(cmd, start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                except OSError: self.toast.emit(_T("Не удалось запустить программу"))
        elif path.startswith(ARC):
            a, i = arc_split(path); z = self._arcs.get(a); x = z[1].items.get(i) if z else None
            if x and x["dir"]: self.go(path)
            elif x: self._peek(path, lambda f: self.go(arc_join(f, "")) if arcs.is_archive(f) else self._open(f))
        elif Path(path).is_dir(): self.go(path)
        elif self._p == "trash://": self.toast.emit(_T("Файл в Корзине: сначала верните его"))
        elif arcs.is_archive(path): self.go(arc_join(path, ""))
        else: self._open(path)
    def _open(self, path):
        if Path(path).suffix.lower().lstrip(".") in OFFICE:
            m = MIME.mimeTypeForFile(path, QMimeDatabase.MatchMode.MatchExtension).name()
            if subprocess.run(["xdg-mime", "query", "default", m], capture_output=True, text=True).stdout.strip() in ("", "hyperfinder.desktop"): self.toast.emit(_T("Для таких файлов нужна программа: найдите её в Магазине")); return
        try: subprocess.Popen(["xdg-open", path], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError: self.toast.emit(_T("Не удалось открыть файл"))
    @pyqtSlot(str)
    def quicklook(self, path):
        if path.startswith(ARC):
            z = self._arcs.get(arc_split(path)[0]); x = z[1].items.get(arc_split(path)[1]) if z else None
            if x and not x["dir"]: self._peek(path, self.quicklook)
            return
        subprocess.Popen([sys.executable, str(Path(__file__).resolve().parents[2] / "quicklook/hyperquicklook.py"), path], start_new_session=True)
    @pyqtSlot(str)
    def search(self, q):
        q = q.strip().lower(); self._q = q
        if not q: self.refresh(); return
        if self.inArc:
            a = arc_split(self._p)[0]; z = self._arcs.get(a); self._entries = [self._arc_entry(a, i, x) for i, x in (z[1].items.items() if z else []) if q in posix_name(i).lower()][:400]
            self._status = _T("Найдено: {0}").format(len(self._entries)); self.changed.emit(); return
        res, root = [], Path(self._p) if self._p not in (APPS, "trash://") else HOME
        n = 0
        for dp, dn, fn in os.walk(root):
            dn[:] = [d for d in dn if not d.startswith(".")]
            for name in dn + fn:
                if q in name.lower():
                    x = self._entry(Path(dp) / name)
                    if x: x["type"] = str(Path(dp)).replace(str(HOME), "~"); res.append(x)
            n += 1
            if n > 6000 or len(res) > 400: break
        self._entries = res; self._status = _T("Найдено: {0}").format(len(res)) + (_T(" (показаны первые)") if len(res) > 400 else ""); self.changed.emit()

    @pyqtSlot(str)
    def setView(self, v): self._view = v; self.save(); self.viewChanged.emit()
    @pyqtSlot(str)
    def setSort(self, k):
        if k == self._sort: self._asc = not self._asc
        else: self._sort, self._asc = k, True
        self.save(); self.viewChanged.emit(); self.refresh()
    @pyqtSlot()
    def toggleHidden(self): self._hidden = not self._hidden; self.save(); self.viewChanged.emit(); self.refresh()

    def _writable(self): return self._p not in (APPS, "trash://") and not self.inArc
    def _frozen(self, *paths):
        if self.inArc or any(p.startswith(ARC) for p in paths): self.toast.emit(_T("Чтобы менять файлы, сначала распакуйте архив")); return True
        return False
    @pyqtSlot(result=str)
    def newFolder(self):
        if self._frozen() or not self._writable(): return ""
        d = unique(Path(self._p) / _T("Новая папка"))
        try: d.mkdir(); self.refresh(); return str(d)
        except OSError as e: self.toast.emit(_T("Не удалось создать папку: {0}").format(e.strerror)); return ""
    @pyqtSlot(str, str, result=bool)
    def rename(self, path, new):
        if self._frozen(path): return False
        new = new.strip().replace("/", "")
        if not new or new in (".", ".."): return False
        src = Path(path); dst = src.with_name(new)
        if dst == src: return True
        if dst.exists(): self.toast.emit(_T("Такое имя уже занято")); return False
        try: src.rename(dst); self.refresh(); return True
        except OSError as e: self.toast.emit(_T("Не удалось переименовать: {0}").format(e.strerror)); return False
    @pyqtSlot(list)
    def copy(self, paths): self._clip, self._cut = [p for p in paths if not p.startswith("app:")], False; self.changed.emit()
    @pyqtSlot(list)
    def cut(self, paths): self._clip, self._cut = [p for p in paths if not p.startswith("app:")], True; self.changed.emit()
    @pyqtSlot(bool)
    def paste(self, move=False):
        if not self._clip or self._frozen() or not self._writable(): return
        self._transfer(self._clip, self._p, copy=not (self._cut or move))
        if self._cut or move: self._clip = []
        self.refresh()
    @pyqtSlot(str)
    def pasteInto(self, dst):
        if not self._clip or not Path(dst).is_dir(): return
        self._transfer(self._clip, dst, copy=not self._cut)
        if self._cut: self._clip = []
        self.refresh()
    @pyqtSlot(list, str, bool)
    def moveInto(self, paths, dst, copy):
        if self._frozen(dst) if dst.startswith(ARC) else dst == "trash://" and self._frozen(*paths): return
        if not (Path(dst).is_dir() or dst == "trash://"): return
        if dst == "trash://": self.trash(paths); return
        self._transfer([p for p in paths if p != dst], dst, copy); self.refresh()
    def _transfer(self, paths, dst, copy):
        done = 0; got = {}
        for p in paths:
            if p.startswith(ARC): a, i = arc_split(p); got.setdefault(a, []).append(i)
        for a, m in got.items(): self._unpack(a, m, dst, lambda r: None)
        for s in paths:
            if s.startswith(ARC): continue
            src = Path(s)
            if not src.exists(): continue
            if src.is_dir() and (Path(dst) == src or src in Path(dst).parents): self.toast.emit(_T("Нельзя поместить папку саму в себя")); continue
            target = Path(dst) / src.name
            if copy: target = unique(target)
            elif target == src: continue
            elif target.exists(): target = unique(target)
            try:
                if copy: shutil.copytree(src, target, symlinks=True) if src.is_dir() else shutil.copy2(src, target)
                else: shutil.move(str(src), str(target))
                done += 1
            except (OSError, shutil.Error) as e: self.toast.emit(_T("Ошибка: {0}").format(getattr(e, 'strerror', None) or e))
    @pyqtSlot(list)
    def duplicate(self, paths):
        if self._frozen(*paths): return
        for s in paths:
            src = Path(s); t = unique(src.with_name(src.stem + _T(" копия") + src.suffix)) if src.is_file() else unique(src.with_name(src.name + _T(" копия")))
            try: shutil.copytree(src, t, symlinks=True) if src.is_dir() else shutil.copy2(src, t)
            except OSError as e: self.toast.emit(_T("Ошибка: {0}").format(e.strerror))
        self.refresh()
    @pyqtSlot(list)
    def compress(self, paths):
        if not paths or self._frozen(*paths): return
        base = Path(paths[0]); name = (base.stem if len(paths) == 1 else _T("Архив")) + ".zip"
        out = unique(base.with_name(name))
        self._run(_T("Сжимаю в «{0}»").format(out.name), lambda p, s: arcs.pack(paths, out, p, s), lambda r: self.made.emit([str(out)]))
    @pyqtSlot(list)
    def trash(self, paths):
        paths = [p for p in paths if not p.startswith("app:")]
        if not paths or self._frozen(*paths): return
        r = subprocess.run(["gio", "trash", "--", *paths], capture_output=True, text=True)
        if r.returncode != 0: self.toast.emit(_T("Не удалось переместить в Корзину: ") + (r.stderr.strip().splitlines() or [""])[-1])
        else: play_sound("deletefile")
        self.refresh()
    @pyqtSlot()
    def emptyTrash(self): subprocess.run(["gio", "trash", "--empty"]); play_sound("cleartrash"); self.refresh()
    @pyqtSlot(list)
    def deleteForever(self, paths):
        for s in paths:
            p = Path(s)
            try:
                shutil.rmtree(p) if p.is_dir() and not p.is_symlink() else p.unlink()
                (TRASH / "info" / (p.name + ".trashinfo")).unlink(missing_ok=True)
            except OSError as e: self.toast.emit(_T("Ошибка: {0}").format(e.strerror))
        play_sound("deletefile"); self.refresh()
    @pyqtSlot(list)
    def restore(self, paths):
        for s in paths:
            p = Path(s); orig, _ = trash_info(p.name)
            if not orig: self.toast.emit(_T("Неизвестно исходное расположение")); continue
            dst = unique(Path(orig))
            try:
                dst.parent.mkdir(parents=True, exist_ok=True); shutil.move(str(p), str(dst))
                (TRASH / "info" / (p.name + ".trashinfo")).unlink(missing_ok=True)
            except OSError as e: self.toast.emit(_T("Ошибка: {0}").format(e.strerror))
        self.refresh()
    @pyqtSlot(str, result="QVariantMap")
    def info(self, path):
        if path.startswith(ARC):
            a, i = arc_split(path); z = self._arcs.get(a); x = z[1].items.get(i) if z else None
            if not x: return {}
            e = self._arc_entry(a, i, x); size = sum(v["size"] for v in z[1].pick([i]).values())
            return {"name": e["name"], "where": f"{Path(a).name} › {i.rpartition('/')[0]}".rstrip(" ›"), "kind": e["type"], "size": human(size), "created": "—", "modified": e["date"], "mode": "—"}
        p = Path(path)
        try: st = p.stat()
        except OSError: return {}
        size = st.st_size
        if p.is_dir():
            size = sum(f.stat().st_size for f in p.rglob("*") if f.is_file() and not f.is_symlink()) if sum(1 for _ in zip(range(5001), p.rglob("*"))) < 5000 else -1
        return {"name": p.name, "where": str(p.parent), "kind": _T("Папка") if p.is_dir() else (MIME.mimeTypeForFile(str(p)).comment() or _T("Документ")),
                "size": human(size) + (_T(" ({0:,} байт)").format(st.st_size).replace(",", " ") if p.is_file() else "") if size >= 0 else _T("Слишком много файлов для подсчёта"),
                "created": fdate(getattr(st, "st_birthtime", st.st_ctime)), "modified": fdate(st.st_mtime), "mode": oct(st.st_mode)[-3:]}
    @pyqtSlot(str)
    def copyPath(self, path): QGuiApplication.clipboard().setText(path)
    @pyqtSlot(str)
    def openTerminal(self, path): subprocess.Popen(["konsole", "--workdir", path if Path(path).is_dir() else self._p], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    @pyqtSlot(str, result=str)
    def url(self, path): return "hyperarc:" + quote(path[len(ARC):]) if path.startswith(ARC) else QUrl.fromLocalFile(path).toString()
    @pyqtSlot(list, result=list)
    def urls(self, paths): return [QUrl.fromLocalFile(p) for p in paths]

LAST = Path.home() / ".cache/hyperos/pick"
def last_pick():
    """Где выбирали в прошлый раз; впервые - «Изображения»."""
    try: p = Path(LAST.read_text()); return p if p.is_dir() else xdg("PICTURES", "Pictures")
    except OSError: return xdg("PICTURES", "Pictures")
def save_pick(p):
    try: LAST.parent.mkdir(parents=True, exist_ok=True); LAST.write_text(p if Path(p).is_dir() else "")
    except OSError: pass

if __name__ == "__main__":
    os.environ.setdefault("QT_QPA_PLATFORM", "wayland;xcb")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hyperfinder"); app.setDesktopFileName("hyperfinder"); setup_icons()
    ask = None
    if "--pick" in sys.argv:
        ask = {"mode": "open", "multiple": False, "title": "", "accept": "", "folder": "", "name": "", "filters": []}; ask.update(json.loads(sys.stdin.read() or "{}")); sys.argv = sys.argv[:1]
        start = ask["folder"] if Path(ask["folder"] or "/nope").is_dir() else xdg("DOWNLOAD", "Downloads") if ask["mode"] == "save" else last_pick()
    else: start = APPS if len(sys.argv) < 2 else sys.argv[1]
    if len(sys.argv) < 2 and not ask: start = str(HOME)
    start = str(start)
    if start.startswith("trash:"): start = "trash://"
    if start.startswith("file://"): start = QUrl(start).toLocalFile()
    first = ""
    if not ask and Path(start).is_file():
        if arcs.is_archive(start): first = arc_join(str(Path(start).resolve()), "")
        start = str(Path(start).resolve().parent)
    be = Backend(start if (start in (APPS, "trash://") or Path(start).is_dir()) else str(HOME))
    if first: be.go(first, False)
    QTimer.singleShot(4000, sweep)
    if ask: be.ask = ask; be._flt = 0 if ask["filters"] else -1; be.refresh(); app.aboutToQuit.connect(lambda: save_pick(be._p))
    eng = QQmlApplicationEngine(); eng.addImageProvider("theme", SquircleIcons()); eng.addImageProvider("fi", FileIcons())
    from common import Blur
    bl = Blur("hyperfinder"); eng.rootContext().setContextProperty("backend", be); eng.rootContext().setContextProperty("blur", bl)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Finder.qml"))))
    if not eng.rootObjects(): sys.exit(1)
    bl.win = eng.rootObjects()[0]; sys.exit(app.exec())
