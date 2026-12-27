#!/usr/bin/env python3
"""Заметки: каждая заметка - обычный текстовый файл в «Документы/Заметки», сохраняется сама. Чужие текстовые файлы тоже открываются, но пишутся только по Ctrl+S."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T
import datetime, json, os, re, subprocess, sys, threading
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from PyQt6.QtCore import QFileSystemWatcher, QObject, QStandardPaths, QTimer, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QColor, QFont, QSyntaxHighlighter, QTextCharFormat
from PyQt6.QtNetwork import QLocalServer, QLocalSocket
from PyQt6.QtQuick import QQuickTextDocument
from glassapp import Base, start

STATE = Path.home() / ".config/hypernotes.json"; SOCK = f"hypernotes-{os.getuid()}"; EXT = (".txt", ".md"); LIMIT = 8_000_000
MON = [_T("янв"), _T("фев"), _T("мар"), _T("апр"), _T("мая"), _T("июн"), _T("июл"), _T("авг"), _T("сен"), _T("окт"), _T("ноя"), _T("дек")]; BOX = "\u2610\u2611"

def when(t):
    d = datetime.datetime.fromtimestamp(t); n = (datetime.date.today() - d.date()).days
    return d.strftime("%H:%M") if n <= 0 else _T("Вчера") if n == 1 else f"{d.day} {MON[d.month - 1]}" + ("" if d.year == datetime.date.today().year else f" {d.year}")
def group(t):
    n = (datetime.date.today() - datetime.date.fromtimestamp(t)).days
    return _T("Сегодня") if n <= 0 else _T("Вчера") if n == 1 else _T("Последние 7 дней") if n < 8 else _T("Последние 30 дней") if n < 31 else _T("Раньше")
def clean(line): return re.sub(r"^\s*(#{1,6} |[-*•] |[\u2610\u2611] ?|> )", "", line).strip()
def title_of(text): return next((c for c in (clean(l) for l in text.splitlines()) if c), "")
def put(p, data):
    t = p.with_name(f".{p.name}.{os.getpid()}~")
    try:
        t.write_bytes(data)
        try: os.chmod(t, os.stat(p).st_mode & 0o7777)
        except OSError: pass
        os.replace(t, p)
    except OSError:
        t.unlink(missing_ok=True); raise

class Paint(QSyntaxHighlighter):
    """Вид строк: первая - крупный заголовок, # - подзаголовки, выполненные дела - бледные и зачёркнутые."""
    def __init__(self, doc, dark, plain): super().__init__(doc); self.dark = dark; self.plain = plain
    def highlightBlock(self, s):
        if self.plain or not s: return
        sub = QColor("#8e8e95"); f = QTextCharFormat(); first = self.currentBlock().blockNumber() == 0; m = re.match(r"(#{1,3}) ", s)
        if first: f.setProperty(QTextCharFormat.Property.FontPixelSize, 27); f.setFontWeight(QFont.Weight.Bold); self.setFormat(0, len(s), f)
        elif m: f.setProperty(QTextCharFormat.Property.FontPixelSize, (23, 19, 17)[len(m[1]) - 1]); f.setFontWeight(QFont.Weight.Bold); self.setFormat(0, len(s), f); g = QTextCharFormat(f); g.setForeground(sub); self.setFormat(0, len(m[1]), g)
        if s[0] in BOX:
            g = QTextCharFormat(); g.setProperty(QTextCharFormat.Property.FontPixelSize, 17); g.setForeground(QColor("#ff9f0a") if s[0] == BOX[1] else sub); self.setFormat(0, 1, g)
            if s[0] == BOX[1]: g = QTextCharFormat(); g.setForeground(sub); g.setFontStrikeOut(True); self.setFormat(2, len(s), g)
        for u in re.finditer(r"https?://[^\s<>\"]+", s): g = QTextCharFormat(self.format(u.start())); g.setForeground(QColor("#0a84ff")); g.setFontUnderline(True); self.setFormat(u.start(), len(u[0]), g)

class App(Base):
    changed = pyqtSignal(); toast = pyqtSignal(str); show = pyqtSignal(str); moved = pyqtSignal(str, str)
    def __init__(self):
        super().__init__(); docs = QStandardPaths.writableLocation(QStandardPaths.StandardLocation.DocumentsLocation) or str(Path.home() / "Documents")
        self.dir = (Path(docs) / "Заметки" if (Path(docs) / "Заметки").is_dir() else Path(docs) / _T("Заметки")); self._ext = []; self._meta = {}; self._cache = {}; self._hl = None; self._rev = 0
        try: self._pin = set(json.loads(STATE.read_text(encoding="utf-8")).get("pins", []))
        except Exception: self._pin = set()
        try: self.dir.mkdir(parents=True, exist_ok=True)
        except OSError: pass
        self._w = QFileSystemWatcher([str(self.dir)] if self.dir.is_dir() else [], self); self._t = QTimer(self, singleShot=True, interval=250); self._t.timeout.connect(self._bump); self._w.directoryChanged.connect(lambda *_: self._t.start())
        self._srv = QLocalServer(self); QLocalServer.removeServer(SOCK); self._srv.listen(SOCK); self._srv.newConnection.connect(self._call)
        self.darkChanged.connect(lambda: self._hl and self._hl.rehighlight()); self._first = [str(Path(a).resolve()) for a in sys.argv[1:] if Path(a).is_file()]
    def _call(self):
        c = self._srv.nextPendingConnection()
        if c is None: return
        def read():
            ps = [x for x in bytes(c.readAll()).decode(errors="replace").split("\n") if x]
            for p in ps: self.add(p)
            self.show.emit(ps[-1] if ps else "")
        c.readyRead.connect(read)
        if c.bytesAvailable(): read()
    def _bump(self): self._rev += 1; self.changed.emit()
    @pyqtProperty(int, notify=changed)
    def rev(self): return self._rev
    @pyqtProperty("QVariantList", notify=changed)
    def files(self): return [{"path": p, "name": os.path.basename(p)} for p in self._ext]
    @pyqtSlot(result=str)
    def begin(self):
        for p in self._first: self.add(p)
        return self._first[-1] if self._first else ""
    def add(self, p):
        if Path(p).parent != self.dir and p not in self._ext: self._ext.append(p); self._bump()
    @pyqtSlot(str)
    def forget(self, p):
        if p in self._ext: self._ext.remove(p); self._bump()
    @pyqtSlot(str, result=bool)
    def foreign(self, p): return bool(p) and Path(p).parent != self.dir

    def _all(self):
        out = []; seen = set()
        try: es = list(os.scandir(self.dir))
        except OSError: es = []
        for e in es:
            if e.name.startswith(".") or not e.name.lower().endswith(EXT): continue
            try: st = e.stat()
            except OSError: continue
            if not e.is_file() or st.st_size > LIMIT: continue
            c = self._cache.get(e.path); seen.add(e.path)
            if not c or c[0] != st.st_mtime_ns:
                try: t = Path(e.path).read_text(encoding="utf-8", errors="replace")
                except OSError: continue
                ls = [x for x in (clean(l) for l in t[:4000].splitlines()) if x]; todo = len(re.findall(r"(?m)^\u2610", t)); done = len(re.findall(r"(?m)^\u2611", t))
                c = self._cache[e.path] = (st.st_mtime_ns, {"p": e.path, "f": e.name, "t": (ls[0] if ls else Path(e.name).stem)[:120], "s": " ".join(ls[1:4])[:160] or _T("Нет текста"), "m": st.st_mtime, "todo": _T("{0} из {1}").format(done, todo + done) if todo + done else ""}, t.lower())
            out.append(c)
        for k in set(self._cache) - seen: del self._cache[k]
        return out
    @pyqtSlot(str, str, result="QVariantList")
    def notes(self, sec, q):
        l = [dict(c[1], pin=c[1]["f"] in self._pin) for c in self._all() if all(w in c[2] for w in q.split())]
        if sec == "pin" and not q: l = [x for x in l if x["pin"]]
        if sec == "todo" and not q: l = [x for x in l if x["todo"]]
        l.sort(key=lambda x: (not x["pin"], -x["m"])); last = None
        for x in l:
            g = _T("Закреплённые") if x["pin"] else group(x["m"]); x["d"] = when(x["m"]); x["g"] = g if g != last else ""; last = g
        return l

    @pyqtSlot(str, result="QVariantMap")
    def load(self, p):
        try:
            if os.path.getsize(p) > LIMIT: return {"err": _T("Файл слишком большой для Заметок")}
            b = Path(p).read_bytes(); st = os.stat(p)
        except OSError: return {"err": _T("Не удалось открыть файл")}
        if b"\0" in b[:65536] and b[:2] not in (b"\xff\xfe", b"\xfe\xff"): return {"err": _T("Это не текстовый файл")}
        enc = "utf-16" if b[:2] in (b"\xff\xfe", b"\xfe\xff") else "utf-8-sig" if b[:3] == b"\xef\xbb\xbf" else "utf-8"
        try: t = b.decode(enc)
        except UnicodeDecodeError: enc = "cp1251"; t = b.decode(enc, errors="replace"); enc = enc if t.encode(enc, errors="replace") == b else ""
        nl = "\r\n" if "\r\n" in t else "\n"; self._meta[p] = (enc, nl, st.st_mtime_ns)
        return {"text": t.replace("\r\n", "\n"), "ro": not enc or not os.access(p, os.W_OK)}
    @pyqtSlot(str, str, result=str)
    def save(self, p, text):
        """Своя заметка: пишем молча. Возвращает путь (у новой заметки он появляется с первым словом)."""
        if not text.strip(): return p
        try:
            if not p: self.dir.mkdir(parents=True, exist_ok=True); p = str(self._free(title_of(text)))
            enc, nl, _ = self._meta.get(p, ("utf-8", "\n", 0)); put(Path(p), text.replace("\n", nl).encode(enc or "utf-8", errors="replace"))
        except (OSError, UnicodeError): self.toast.emit(_T("Не удалось сохранить заметку")); return p
        self._bump(); return p
    def _free(self, title, own=None):
        s = re.sub(r'[\\/:*?"<>|\x00-\x1f]+', " ", title); s = re.sub(r"\s+", " ", s).strip(" .")[:60].strip() or _T("Заметка"); s = s.encode()[:180].decode(errors="ignore"); n = 1
        while True:
            q = self.dir / f"{s}{'' if n == 1 else f' {n}'}.txt"
            if q == own or not q.exists(): return q
            n += 1
    @pyqtSlot(str, str)
    def leave(self, p, text):
        """Ушли с заметки: пустую - в Корзину, имя файла - по заголовку."""
        if not p or self.foreign(p) or not os.path.exists(p): return
        if not text.strip(): self._gio(p); return
        q = Path(p); n = self._free(title_of(text), q)
        if q.suffix == ".txt" and n != q and not re.fullmatch(re.escape(n.stem.rsplit(" ", 1)[0]) + r"( \d+)?", q.stem):
            try: os.rename(q, n)
            except OSError: return
            if q.name in self._pin: self._pin ^= {q.name, n.name}; self._keep()
            self.moved.emit(p, str(n)); self._bump()
    @pyqtSlot(str, str, bool, result=str)
    def saveFile(self, p, text, force):
        enc, nl, m = self._meta.get(p, ("utf-8", "\n", 0))
        try:
            if not force and os.path.exists(p) and os.stat(p).st_mtime_ns != m: return "changed"
            try: b = text.replace("\n", nl).encode(enc)
            except UnicodeError: enc = "utf-8"; b = text.replace("\n", nl).encode()
            if Path(p).is_symlink(): Path(p).write_bytes(b)
            else: put(Path(p), b)
            self._meta[p] = (enc, nl, os.stat(p).st_mtime_ns); self.toast.emit(_T("Сохранено")); return "ok"
        except OSError: self.toast.emit(_T("Нет прав на запись этого файла")); return "err"
    def _gio(self, p): ok = subprocess.run(["gio", "trash", p], capture_output=True).returncode == 0; self._bump(); return ok
    @pyqtSlot(str, result=bool)
    def trash(self, p): ok = self._gio(p); self.toast.emit(_T("Заметка в Корзине") if ok else _T("Не удалось удалить")); return ok
    def _keep(self):
        try: STATE.parent.mkdir(parents=True, exist_ok=True); STATE.write_text(json.dumps({"pins": sorted(self._pin)}, ensure_ascii=False), encoding="utf-8")
        except OSError: pass
    @pyqtSlot(str)
    def pin(self, p): self._pin ^= {os.path.basename(p)}; self._keep(); self._bump()
    @pyqtSlot(str, result=bool)
    def pinned(self, p): return os.path.basename(p) in self._pin
    @pyqtSlot(QQuickTextDocument, bool)
    def paint(self, d, plain): self._hl = Paint(d.textDocument(), self._dk, plain) if self._hl is None else self._hl; self._hl.plain = plain; self._hl.rehighlight()
    @pyqtSlot(str)
    def link(self, u):
        if u.startswith(("http://", "https://")): subprocess.Popen(["xdg-open", u], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def handed():
    """Окно уже открыто - передать ему файл и выйти."""
    s = QLocalSocket(); s.connectToServer(SOCK)
    if not s.waitForConnected(300): return False
    s.write(("\n".join(str(Path(a).resolve()) for a in sys.argv[1:] if Path(a).is_file()) + "\n").encode()); s.flush(); s.waitForBytesWritten(500); s.disconnectFromServer(); return True

if __name__ == "__main__":
    if not handed(): start("hypernotes", Path(__file__).with_name("Notes.qml"), App)