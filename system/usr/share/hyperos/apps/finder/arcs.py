"""Архивы для Проводника: содержимое читается без распаковки, распаковать можно всё, папку или один файл.
ZIP и TAR читает сам Python, RAR, 7z и остальное - lsar/unar, ZIP и 7z с паролем - 7z."""
import datetime, gzip, bz2, json, lzma, os, posixpath, shutil, subprocess, tarfile, tempfile, zipfile
from pathlib import Path
try: from compression import zstd
except ImportError: zstd = None

ZIPS = (".zip", ".cbz")
TARS = (".tar", ".tgz", ".tbz", ".tbz2", ".txz", ".tzst", ".tar.gz", ".tar.bz2", ".tar.xz", ".tar.zst")
ONE = {".gz": gzip.open, ".bz2": bz2.open, ".xz": lzma.open, **({".zst": zstd.open} if zstd else {})}
REST = (".7z", ".rar", ".cbr", ".cb7", ".lha", ".lzh", ".arj", ".cab", ".sit")
ALL = TARS + ZIPS + tuple(ONE) + REST

class NeedPassword(Exception): pass
class Broken(Exception): pass
class NoRoom(Exception): pass
class Cancelled(Exception): pass

def is_archive(p): return str(p).lower().endswith(ALL)
def stem(name):
    """Имя папки для распаковки: «фото.tar.gz» -> «фото»."""
    low = name.lower()
    for x in sorted(ALL, key=len, reverse=True):
        if low.endswith(x) and len(name) > len(x): return name[:-len(x)]
    return name

def clean(name):
    """Путь внутри архива без «..», дисков и начальной косой: файл не должен вылезти за пределы папки распаковки."""
    parts = [x for x in name.replace("\\", "/").split("/") if x not in ("", ".", "..")]
    if parts and len(parts[0]) == 2 and parts[0][1] == ":": parts = parts[1:]
    return "/".join(x.replace("\0", "") for x in parts)

def zname(i):
    """Архивы из старых программ Windows хранят имена в кодировке DOS: без этого вместо букв были закорючки."""
    if i.flag_bits & 0x800: return i.filename
    try: raw = i.filename.encode("cp437")
    except UnicodeEncodeError: return i.filename
    for enc in ("utf-8", "cp866"):
        try: return raw.decode(enc)
        except UnicodeDecodeError: pass
    return i.filename

class Archive:
    def __init__(self, path):
        self.path = Path(path); self.items = {}; self.locked = self.blind = False; low = self.path.name.lower()
        self.kind = "tar" if low.endswith(TARS) else "zip" if low.endswith(ZIPS) else "one" if low.endswith(tuple(ONE)) else "ext"
        try: getattr(self, "_read_" + self.kind)()
        except (zipfile.BadZipFile, tarfile.TarError, EOFError, lzma.LZMAError, ValueError) as e: raise Broken(str(e))
        self.total = sum(x["size"] for x in self.items.values() if not x["dir"])
    def _add(self, name, size, mtime, isdir, src=None):
        n = clean(name)
        if not n: return
        d = posixpath.dirname(n)
        while d and d not in self.items: self.items[d] = {"dir": True, "size": 0, "mtime": mtime, "src": None}; d = posixpath.dirname(d)
        if isdir and n in self.items: self.items[n]["mtime"] = mtime; return
        self.items[n] = {"dir": isdir, "size": 0 if isdir else size, "mtime": mtime, "src": src}
    def _read_zip(self):
        with zipfile.ZipFile(self.path) as z:
            for i in z.infolist():
                try: t = datetime.datetime(*i.date_time).timestamp()
                except (ValueError, OverflowError, OSError): t = 0
                self.locked |= bool(i.flag_bits & 1); self._add(zname(i), i.file_size, t, i.is_dir(), i)
    def _read_tar(self):
        with tarfile.open(self.path) as t:
            for m in t: self._add(m.name, m.size, m.mtime, m.isdir(), m)
    def _read_one(self):
        n = stem(self.path.name); st = self.path.stat(); size = 0
        with ONE[self.path.suffix.lower()](self.path) as f:
            while b := f.read(1 << 20): size += len(b)
        self._add(n, size, st.st_mtime, False)
    def _read_ext(self):
        r = subprocess.run(["lsar", "-j", str(self.path)], capture_output=True, text=True, timeout=120)
        try: j = json.loads(r.stdout)
        except ValueError: j = {}
        for x in j.get("lsarContents", []):
            try: t = datetime.datetime.strptime(x.get("XADLastModificationDate", "")[:19], "%Y-%m-%d %H:%M:%S").timestamp()
            except ValueError: t = 0
            self.locked |= bool(x.get("XADIsEncrypted")); n = x.get("XADFileName")
            if isinstance(n, str): self._add(n, x.get("XADFileSize") or 0, t, bool(x.get("XADIsDirectory")), n)
        if not self.items:
            if "assword" in r.stdout + r.stderr: self.locked = self.blind = True
            else: raise Broken(r.stderr.strip()[-200:])
    def children(self, inner):
        pre = inner + "/" if inner else ""
        return [(n[len(pre):], x) for n, x in self.items.items() if n.startswith(pre) and n != inner and "/" not in n[len(pre):]]
    def pick(self, members):
        """Что именно распаковывать: None - всё, иначе указанные файлы и всё внутри указанных папок."""
        if members is None: return dict(self.items)
        return {n: x for n, x in self.items.items() if any(n == m or n.startswith(m + "/") for m in members)}

    def extract(self, dst, members=None, password="", progress=lambda p: None, stop=lambda: False):
        """Распаковывает в папку dst. Сначала во временную папку рядом: если что-то пойдёт не так, обрывков не останется.
        Возвращает список того, что появилось в dst."""
        dst = Path(dst); want = self.pick(members); need = sum(x["size"] for x in want.values())
        if need > shutil.disk_usage(dst).free - (64 << 20): raise NoRoom()
        if self.locked and not password: raise NeedPassword()
        tmp = Path(tempfile.mkdtemp(prefix=".hyperos-unpack-", dir=dst))
        try:
            fn = self._x7z if self.locked and self.kind == "zip" or self.path.suffix.lower() == ".7z" else getattr(self, "_x_" + self.kind)
            fn(tmp, want, need, password, progress, stop)
            if stop(): raise Cancelled()
            if self.blind: want = {x.name: None for x in tmp.iterdir()}
            tops = [Path(m) for m in members] if members is not None else [Path(n) for n in {x.split("/")[0] for x in want}]
            if members is None and len(tops) > 1: out = free(dst / stem(self.path.name)); out.mkdir(); into = out; res = [str(out)]
            else: into = dst; res = []
            for t in sorted(tops):
                s = tmp / t
                if not s.exists() and not s.is_symlink(): continue
                to = free(into / t.name); os.rename(s, to)
                if into is dst: res.append(str(to))
            return res
        finally: shutil.rmtree(tmp, ignore_errors=True)
    def _copy(self, f, to, st, progress, stop):
        to.parent.mkdir(parents=True, exist_ok=True)
        with open(to, "wb") as o:
            while b := f.read(1 << 19):
                if stop(): raise Cancelled()
                o.write(b); st[0] += len(b); progress(st[0] / max(1, st[1]))
    def _x_zip(self, tmp, want, need, password, progress, stop):
        st = [0, need]
        with zipfile.ZipFile(self.path) as z:
            for n, x in want.items():
                to = tmp / n
                if x["dir"] or x["src"] is None: to.mkdir(parents=True, exist_ok=True); continue
                with z.open(x["src"]) as f: self._copy(f, to, st, progress, stop)
                m = x["src"].external_attr >> 16 & 0o777
                if m: to.chmod(m & 0o755 | 0o600)
                if x["mtime"] > 0: os.utime(to, (x["mtime"], x["mtime"]))
    def _x_tar(self, tmp, want, need, password, progress, stop):
        done = 0
        with tarfile.open(self.path) as t:
            for m in t:
                n = clean(m.name)
                if stop(): raise Cancelled()
                if n not in want: continue
                try: t.extract(m, tmp, filter="data")
                except tarfile.FilterError: continue
                done += m.size; progress(done / max(1, need))
    def _x_one(self, tmp, want, need, password, progress, stop):
        with ONE[self.path.suffix.lower()](self.path) as f: self._copy(f, tmp / next(iter(want)), [0, need], progress, stop)
    def _tool(self, cmd, stop, text=None):
        p = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
        out = b""
        try:
            try: out, _ = p.communicate((text or "").encode(), timeout=0.25)
            except subprocess.TimeoutExpired:
                while True:
                    if stop(): p.kill(); p.wait(); raise Cancelled()
                    try: out, _ = p.communicate(timeout=0.25); break
                    except subprocess.TimeoutExpired: pass
        finally:
            if p.poll() is None: p.kill()
        return p.returncode, out.decode(errors="replace")
    def _x7z(self, tmp, want, need, password, progress, stop):
        progress(-1); rc, out = self._tool(["7z", "x", "-y", "-bd", "-sccUTF-8", "-o" + str(tmp), str(self.path)], stop, password + "\n")
        if rc > 1: raise NeedPassword() if "assword" in out or "Data Error in encrypted" in out else Broken(out.strip()[-200:])
    def _x_ext(self, tmp, want, need, password, progress, stop):
        one = [x["src"] for x in want.values() if not x["dir"]]; progress(-1)
        rc, out = self._tool(["unar", "-q", "-D", "-f", *(["-p", password] if password else []), "-o", str(tmp), str(self.path), *(one if len(one) == 1 and one[0] else [])], stop)
        if rc: raise NeedPassword() if "assword" in out or self.locked else Broken(out.strip()[-200:])

def free(p):
    if not (p.exists() or p.is_symlink()): return p
    s, e = (p.name, "") if p.is_dir() else (p.stem, p.suffix); i = 2
    while (q := p.with_name(f"{s} {i}{e}")).exists(): i += 1
    return q

def pack(paths, out, progress=lambda p: None, stop=lambda: False):
    """ZIP из файлов и папок, вместе с пустыми папками."""
    files = []
    for s in paths:
        p = Path(s)
        if p.is_dir() and not p.is_symlink(): files += [(p, p.name + "/")] + [(f, str(f.relative_to(p.parent)) + ("/" if f.is_dir() else "")) for f in p.rglob("*") if not f.is_symlink() or f.is_file()]
        elif p.is_file(): files.append((p, p.name))
    need = sum(f.stat().st_size for f, n in files if not n.endswith("/")); done = 0; tmp = out.with_name("." + out.name + ".part")
    if need > shutil.disk_usage(out.parent).free: raise NoRoom()
    ready = {".jpg", ".jpeg", ".png", ".webp", ".heic", ".avif", ".mp3", ".flac", ".ogg", ".opus", ".mp4", ".mkv", ".mov", ".webm", ".zip", ".7z", ".rar", ".gz", ".xz", ".zst"}
    try:
        with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
            for f, n in files:
                if stop(): raise Cancelled()
                if n.endswith("/"): z.write(f, n); continue
                i = zipfile.ZipInfo.from_file(f, n, strict_timestamps=False); i.compress_type = zipfile.ZIP_STORED if f.suffix.lower() in ready else zipfile.ZIP_DEFLATED
                with open(f, "rb") as r, z.open(i, "w") as w:
                    while b := r.read(1 << 19):
                        if stop(): raise Cancelled()
                        w.write(b); done += len(b); progress(done / max(1, need))
        os.rename(tmp, out)
    finally: tmp.unlink(missing_ok=True)
