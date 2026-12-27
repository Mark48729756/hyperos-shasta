#!/usr/bin/env python3
"""Музыка HyperOS: медиатека из папки «Музыка», альбомы, исполнители, очередь; управление из Пункта управления и клавишами (MPRIS)."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T
import colorsys, hashlib, io, json, os, random, subprocess, sys, threading
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from glassapp import Base, start
from PyQt6.QtCore import QFileSystemWatcher, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot

EXT = {".mp3", ".flac", ".ogg", ".opus", ".m4a", ".aac", ".wav", ".oga", ".wma", ".aiff"}
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "hyperos/music"
STATE = Path.home() / ".config/hypermusic.json"

def music_dir():
    try:
        for l in (Path.home() / ".config/user-dirs.dirs").read_text().splitlines():
            if l.startswith("XDG_MUSIC_DIR="): return Path(os.path.expandvars(l.split("=", 1)[1].strip().strip('"')))
    except OSError: pass
    for n in ("Music", _T("Музыка")):
        if (Path.home() / n).is_dir(): return Path.home() / n
    return Path.home() / "Music"

def cover_bytes(path, f):
    """Обложка: из тегов, иначе картинка рядом с файлом."""
    try:
        t = getattr(f, "tags", None)
        if t is not None:
            for k in t.keys():
                if str(k).startswith("APIC"): return t[k].data
            if "covr" in t: return bytes(t["covr"][0])
            if "metadata_block_picture" in t:
                import base64; from mutagen.flac import Picture
                return Picture(base64.b64decode(t["metadata_block_picture"][0])).data
        if getattr(f, "pictures", None): return f.pictures[0].data
    except Exception: pass
    try:
        for p in sorted(path.parent.iterdir()):
            if p.suffix.lower() in (".jpg", ".jpeg", ".png") and p.stem.lower() in ("cover", "folder", "front", "album"): return p.read_bytes()
    except OSError: pass
    return None

def make_cover(data, key, title):
    """Готовая обложка со скруглёнными углами (в QML ничего не маскируем) и её главный цвет. Нет картинки - рисуем свою."""
    from PIL import Image, ImageDraw, ImageFilter
    CACHE.mkdir(parents=True, exist_ok=True); h = hashlib.md5((key + str(len(data or b""))).encode()).hexdigest()[:16]; out = CACHE / f"{h}.png"; meta = CACHE / f"{h}.txt"
    if out.exists() and meta.exists(): return str(out), meta.read_text()
    S = 480; im = None
    if data:
        try: im = Image.open(io.BytesIO(data)).convert("RGB"); m = min(im.size); im = im.crop(((im.width - m) // 2, (im.height - m) // 2, (im.width + m) // 2, (im.height + m) // 2)).resize((S, S), Image.LANCZOS)
        except Exception: im = None
    if im is None:
        r = random.Random(key); hue = r.random(); c = lambda dh, s, v: tuple(int(x * 255) for x in colorsys.hsv_to_rgb((hue + dh) % 1, s, v))
        im = Image.new("RGB", (S, S), c(0, .62, .72)); d = ImageDraw.Draw(im)
        for dh, s, v in ((.08, .7, .95), (-.09, .75, .55), (.16, .55, 1)):
            x, y, q = r.randint(-80, S), r.randint(-80, S), r.randint(200, 420); d.ellipse((x, y, x + q, y + q), fill=c(dh, s, v))
        im = im.filter(ImageFilter.GaussianBlur(60)); d = ImageDraw.Draw(im)
        for x in (178, 286): d.ellipse((x - 44, 300 + (0 if x == 178 else -22), x + 22, 350 + (0 if x == 178 else -22)), fill="white")
        d.polygon([(190, 160), (308, 134), (308, 304), (296, 304), (296, 178), (202, 198), (202, 326), (190, 326)], fill="white")
    c = im.resize((40, 40)).quantize(6).convert("RGB").getcolors(1600); best = max(c, key=lambda q: q[0] * (0.25 + colorsys.rgb_to_hsv(*(v / 255 for v in q[1]))[1]))[1]
    hh, s, v = colorsys.rgb_to_hsv(*(x / 255 for x in best)); col = "#%02x%02x%02x" % tuple(int(x * 255) for x in colorsys.hsv_to_rgb(hh, min(s, .8), min(max(v, .35), .75)))
    k = Image.new("L", (S * 2, S * 2), 0); ImageDraw.Draw(k).rounded_rectangle((0, 0, S * 2 - 1, S * 2 - 1), 68, fill=255); im.putalpha(k.resize((S, S), Image.LANCZOS)); im.save(out); meta.write_text(col); return str(out), col

def read_track(p):
    from mutagen import File
    t = {"path": str(p), "title": p.stem, "artist": _T("Неизвестный исполнитель"), "album": "", "dur": 0, "no": 0, "year": "", "added": p.stat().st_mtime}; f = None
    try:
        e = File(p, easy=True)
        if e is not None:
            g = lambda k: str((e.get(k) or [""])[0]).strip() if e.tags is not None else ""
            t["title"] = g("title") or t["title"]; t["artist"] = g("artist") or t["artist"]; t["aa"] = g("albumartist") or t["artist"]; t["album"] = g("album"); t["year"] = g("date")[:4]
            n = g("tracknumber").split("/")[0]; dn = g("discnumber").split("/")[0]; t["no"] = (int(dn) if dn.isdigit() else 1) * 1000 + (int(n) if n.isdigit() else 0); t["dur"] = int(getattr(e.info, "length", 0))
        f = File(p)
    except Exception: pass
    t.setdefault("aa", t["artist"]); return t, f

class App(Base):
    changed = pyqtSignal(); command = pyqtSignal(str, float); opened = pyqtSignal(list); _got = pyqtSignal(object)
    def __init__(self):
        super().__init__(); self._tr = []; self._al = []; self._ar = []; self._busy = True; self._now = {}; self._st = {"playing": False, "pos": 0.0, "vol": 0.8}; self._mp = None
        try: self._cfg = json.loads(STATE.read_text())
        except Exception: self._cfg = {}
        self._got.connect(self._apply); self.dir = music_dir(); self.w = QFileSystemWatcher(self); self.w.directoryChanged.connect(lambda *_: self.t.start(1500))
        self.t = QTimer(self); self.t.setSingleShot(True); self.t.timeout.connect(self.scan); self.scan(); QTimer.singleShot(0, self._mpris)
        fs = [a for a in sys.argv[1:] if not a.startswith("-")]
        if fs: QTimer.singleShot(300, lambda: self._open_files(fs))
    def _open_files(self, fs):
        ps = [Path(QUrl(a).toLocalFile() if a.startswith("file:") else a) for a in fs]
        def work():
            out = []
            for p in ps:
                if p.suffix.lower() in EXT and p.exists(): out.append(self._full(p))
            if out: self.opened.emit(out)
        threading.Thread(target=work, daemon=True).start()
    def _full(self, p):
        t, f = read_track(p); t["cover"], t["color"] = make_cover(cover_bytes(p, f), t["album"] and t["aa"] + t["album"] or str(p.parent) + t["title"], t["title"]); t["url"] = QUrl.fromLocalFile(str(p)).toString(); t["cover"] = QUrl.fromLocalFile(t["cover"]).toString(); return t
    def scan(self):
        self._busy = True; self.changed.emit()
        def work():
            db = CACHE / "library.json"; old = {}
            try: old = {t["path"]: t for t in json.loads(db.read_text())}
            except Exception: pass
            out, dirs = [], [str(self.dir)]
            for r, ds, fs in os.walk(self.dir, followlinks=True):
                ds[:] = sorted(d for d in ds if not d.startswith(".")); dirs += [os.path.join(r, d) for d in ds]
                for n in sorted(fs):
                    p = Path(r) / n
                    if p.suffix.lower() not in EXT: continue
                    try:
                        o = old.get(str(p))
                        out.append(o if o and o["added"] == p.stat().st_mtime and os.path.exists(QUrl(o["cover"]).toLocalFile()) else self._full(p))
                    except Exception: pass
            try: CACHE.mkdir(parents=True, exist_ok=True); db.write_text(json.dumps(out, ensure_ascii=False))
            except OSError: pass
            self._got.emit((out, dirs[:400]))
        threading.Thread(target=work, daemon=True).start()
    def _apply(self, r):
        tr, dirs = r; self._busy = False; al = {}
        for i, t in enumerate(tr): t["i"] = i
        for t in tr:
            a = al.setdefault((t["aa"], t["album"] or _T("Без альбома")), {"title": t["album"] or _T("Без альбома"), "artist": t["aa"], "cover": t["cover"], "color": t["color"], "year": t["year"], "added": 0, "tracks": []}); a["tracks"].append(t); a["added"] = max(a["added"], t["added"])
        for a in al.values(): a["tracks"].sort(key=lambda t: (t["no"], t["title"]))
        self._tr = sorted(tr, key=lambda t: t["title"].lower()); self._al = sorted(al.values(), key=lambda a: (a["artist"].lower(), a["title"].lower())); ar = {}
        for a in self._al: x = ar.setdefault(a["artist"], {"name": a["artist"], "cover": a["cover"], "n": 0, "songs": 0}); x["n"] += 1; x["songs"] += len(a["tracks"])
        self._ar = list(ar.values())
        if self.w.directories(): self.w.removePaths(self.w.directories())
        self.w.addPaths([d for d in dirs if os.path.isdir(d)]); self.changed.emit()
    @pyqtProperty("QVariantList", notify=changed)
    def tracks(self): return self._tr
    @pyqtProperty("QVariantList", notify=changed)
    def albums(self): return self._al
    @pyqtProperty("QVariantList", notify=changed)
    def recent(self): return sorted(self._al, key=lambda a: -a["added"])[:40]
    @pyqtProperty("QVariantList", notify=changed)
    def artists(self): return self._ar
    @pyqtProperty(bool, notify=changed)
    def busy(self): return self._busy
    @pyqtProperty(float, constant=True)
    def volume(self): return float(self._cfg.get("vol", 0.8))
    @pyqtSlot(float)
    def saveVolume(self, v):
        self._cfg["vol"] = round(v, 3)
        try: STATE.parent.mkdir(parents=True, exist_ok=True); STATE.write_text(json.dumps(self._cfg))
        except OSError: pass
    @pyqtSlot()
    def openFolder(self): self.dir.mkdir(parents=True, exist_ok=True); subprocess.Popen([sys.executable, str(Path(__file__).resolve().parents[1] / "finder/hyperfinder.py"), str(self.dir)], start_new_session=True)
    @pyqtSlot("QVariantMap", bool, float, float)
    def state(self, tr, playing, pos, vol):
        ch = tr.get("path") != self._now.get("path") or playing != self._st["playing"]; self._now = tr; self._st = {"playing": playing, "pos": pos, "vol": vol}
        if ch and self._mp:
            from gi.repository import GLib
            try: self._mp[0].emit_signal(None, "/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties", "PropertiesChanged", GLib.Variant("(sa{sv}as)", ("org.mpris.MediaPlayer2.Player", {"PlaybackStatus": self._prop("PlaybackStatus"), "Metadata": self._prop("Metadata")}, [])))
            except Exception: pass
    def _prop(self, n):
        from gi.repository import GLib
        V = GLib.Variant; t = self._now
        if n == "Metadata":
            if not t: return V("a{sv}", {})
            return V("a{sv}", {"mpris:trackid": V("o", "/org/hyperos/track/%d" % int(t.get("i", 0) or 0)), "mpris:length": V("x", int(t.get("dur", 0)) * 1000000), "mpris:artUrl": V("s", t.get("cover", "")), "xesam:title": V("s", t.get("title", "")), "xesam:artist": V("as", [t.get("artist", "")]), "xesam:album": V("s", t.get("album", "")), "xesam:url": V("s", t.get("url", ""))})
        return {"PlaybackStatus": V("s", "Playing" if self._st["playing"] else "Paused" if t else "Stopped"), "Position": V("x", int(self._st["pos"] * 1000)), "Volume": V("d", self._st["vol"]), "Rate": V("d", 1.0), "MinimumRate": V("d", 1.0), "MaximumRate": V("d", 1.0),
                "Identity": V("s", _T("Музыка")), "DesktopEntry": V("s", "hypermusic"), "HasTrackList": V("b", False), "SupportedUriSchemes": V("as", ["file"]), "SupportedMimeTypes": V("as", [])}.get(n, V("b", True))
    def _mpris(self):
        try:
            from gi.repository import Gio
            pr = lambda n, t, a="read": f'<property name="{n}" type="{t}" access="{a}"/>'
            xml = '<node><interface name="org.mpris.MediaPlayer2"><method name="Raise"/><method name="Quit"/>' + pr("CanQuit", "b") + pr("CanRaise", "b") + pr("HasTrackList", "b") + pr("Identity", "s") + pr("DesktopEntry", "s") + pr("SupportedUriSchemes", "as") + pr("SupportedMimeTypes", "as") + '</interface><interface name="org.mpris.MediaPlayer2.Player">' + "".join(f'<method name="{m}"/>' for m in ("Next", "Previous", "Pause", "PlayPause", "Stop", "Play")) + '<method name="Seek"><arg direction="in" name="o" type="x"/></method><method name="SetPosition"><arg direction="in" name="t" type="o"/><arg direction="in" name="p" type="x"/></method>' + pr("PlaybackStatus", "s") + pr("Metadata", "a{sv}") + pr("Position", "x") + pr("Volume", "d", "readwrite") + pr("Rate", "d") + pr("MinimumRate", "d") + pr("MaximumRate", "d") + "".join(pr(n, "b") for n in ("CanGoNext", "CanGoPrevious", "CanPlay", "CanPause", "CanSeek", "CanControl")) + '</interface></node>'
            bus = Gio.bus_get_sync(Gio.BusType.SESSION)
            def call(c, s, p, i, m, args, inv):
                a = args.unpack() if args else ()
                self.command.emit(m, float(a[-1]) / 1000 if m in ("Seek", "SetPosition") else 0.0); inv.return_value(None)
            def setp(c, s, p, i, n, v):
                if n == "Volume": self.command.emit("Volume", float(v.unpack()))
                return True
            for i in Gio.DBusNodeInfo.new_for_xml(xml).interfaces: bus.register_object("/org/mpris/MediaPlayer2", i, call, lambda c, s, p, i, n: self._prop(n), setp)
            self._mp = (bus, Gio.bus_own_name_on_connection(bus, "org.mpris.MediaPlayer2.hypermusic", Gio.BusNameOwnerFlags.NONE, None, None))
        except Exception as e: print("mpris:", e, file=sys.stderr)

if __name__ == "__main__": start("hypermusic", Path(__file__).with_name("Music.qml"), App)
