"""Общее для приложений HyperOS: иконки-«сквиркли», обои, список приложений."""
import configparser, json, math, os, re, subprocess
from pathlib import Path
from urllib.parse import unquote
from PyQt6.QtCore import QObject, QPointF, QRectF, QSize, Qt, pyqtProperty, pyqtSlot, pyqtSignal
from PyQt6.QtGui import QBrush, QColor, QIcon, QImage, QLinearGradient, QPainter, QPainterPath, QPen, QPixmap, QRadialGradient, QTransform
try:
    from PyQt6.QtQuick import QQuickImageProvider
except Exception:
    QQuickImageProvider = object

HYPER = Path(__file__).resolve().parent
FALLBACK_WALLPAPER = "/usr/share/wallpapers/HyperWave-Ember/contents/images/3840x2160.jpg"
APP_DIRS = [Path.home() / ".local/share/applications", Path("/usr/share/applications"),
            Path("/var/lib/flatpak/exports/share/applications"), Path.home() / ".local/share/flatpak/exports/share/applications"]
SCALE_FILE = Path.home() / ".config/hyperos/scale.json"

TRASH_DIR = HYPER / "trash"
TRASH_FILES = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "Trash" / "files"

def trash_full() -> bool:
    """В Корзине есть что-то (FreeDesktop Trash: ~/.local/share/Trash/files)."""
    try: return any(True for _ in TRASH_FILES.iterdir())
    except OSError: return False

def is_dark() -> bool:
    """Тёмная ли тема. Читаем файл напрямую: запуск kreadconfig6 стоил 50-100 мс при каждой проверке."""
    for f in (Path.home() / ".config/kdeglobals", Path.home() / ".config/kdedefaults/kdeglobals", Path("/etc/xdg/kdeglobals")):
        try:
            g = ""
            for l in f.read_text(errors="ignore").splitlines():
                if l.startswith("["): g = l
                elif g == "[General]" and l.startswith("ColorScheme="): return "dark" in l.lower()
        except OSError: pass
    return False

def trash_icon_path(full=None, dark=None) -> str:
    """Путь к PNG корзины: пустая/полная, светлая/тёмная."""
    full = trash_full() if full is None else full; dark = is_dark() if dark is None else dark
    return str(TRASH_DIR / (("full" if full else "empty") + ("_dark" if dark else "") + ".png"))

SOUNDS = HYPER / "sounds"
_snd_last = {}
def play_sound(name: str, min_gap: float = 0.0):
    """Короткий системный звук (sounds/<name>.wav): pw-play -> paplay -> aplay. min_gap: не чаще раза в N секунд (ползунок громкости)."""
    import shutil, time
    f = SOUNDS / f"{name}.wav"
    now = time.monotonic()
    if not f.exists() or now - _snd_last.get(name, 0.0) < min_gap: return
    _snd_last[name] = now
    for player in ("pw-play", "paplay", "aplay"):
        exe = shutil.which(player)
        if exe:
            try: subprocess.Popen([exe, str(f)] if player != "aplay" else [exe, "-q", str(f)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
            except OSError: pass
            return

def setup_icons():
    QIcon.setThemeSearchPaths(QIcon.themeSearchPaths() + [str(HYPER.parent / "icons")])
    QIcon.setThemeName("HyperOS")

def get_scale() -> float:
    """Масштаб Dock/Launchpad, подобранный hyper-autoscale под разрешение экрана (или выставленный вручную).
    1.0 = экран ~96 DPI / до 1920 px по ширине. Это НЕ масштаб Qt/Plasma (шрифты, системные приложения) —
    только коэффициент для наших QML с «зашитыми» пикселями (плитки Dock/Launchpad)."""
    try:
        v = json.loads(SCALE_FILE.read_text()).get("scale", 1.0)
        v = float(v)
        return v if 0.5 <= v <= 2.5 else 1.0
    except Exception:
        return 1.0

def squircle_path(r: QRectF, n: float = 5.0) -> QPainterPath:
    """Форма плитки 1:1 как у системных иконок (tools/qulion/*.svg, сетка 112x112)."""
    k = r.width() / 112; x0, y0 = r.x(), r.y(); q = lambda x, y: QPointF(x0 + x * k, y0 + y * k); p = QPainterPath(q(40, 0))
    p.lineTo(q(72, 0)); p.cubicTo(q(96.8, 0), q(112, 15.2), q(112, 40)); p.lineTo(q(112, 72)); p.cubicTo(q(112, 96.8), q(96.8, 112), q(72, 112))
    p.lineTo(q(40, 112)); p.cubicTo(q(15.2, 112), q(0, 96.8), q(0, 72)); p.lineTo(q(0, 40)); p.cubicTo(q(0, 15.2), q(15.2, 0), q(40, 0))
    p.closeSubpath(); return p

def _glass_edge(p, size):
    """Стекло поверх плитки: блик сверху, тень снизу и тонкая светлая кромка, те же слои, что в системных иконках."""
    full = QRectF(0, 0, size, size); path = squircle_path(full); w = lambda a: QColor(255, 255, 255, int(255 * a))
    g = QRadialGradient(size / 2, 0, size * .9)
    for t, a in ((0, .18), (.55, .03), (1, 0)): g.setColorAt(t, w(a))
    p.setPen(Qt.PenStyle.NoPen); p.setBrush(QBrush(g)); p.drawPath(path)
    g = QLinearGradient(0, 0, 0, size); g.setColorAt(.55, QColor(0, 16, 48, 0)); g.setColorAt(1, QColor(0, 16, 48, 31)); p.setBrush(QBrush(g)); p.drawPath(path)
    g = QLinearGradient(0, 0, 0, size)
    for t, a in ((0, .62), (.45, .06), (1, .24)): g.setColorAt(t, w(a))
    m = size * .7 / 112; p.setBrush(Qt.BrushStyle.NoBrush); p.setPen(QPen(QBrush(g), size * 1.4 / 112)); p.drawPath(squircle_path(full.adjusted(m, m, -m, -m)))

def _alpha(img: QImage, fx: float, fy: float) -> int:
    return img.pixelColor(int((img.width() - 1) * fx), int((img.height() - 1) * fy)).alpha()

def squircle_icon(src: QPixmap, size: int) -> QPixmap:
    """Любая чужая иконка получает форму и стеклянную кромку системных и ложится ровно по центру.
    Плитка занимает нашу форму целиком, а под её углами - её же цвет, поэтому белое не выглядывает. Круг и «голый» рисунок ставятся на белую плитку."""
    img = src.toImage().convertToFormat(QImage.Format.Format_ARGB32)
    if img.isNull(): return src
    try: import numpy as np
    except ImportError: return src
    A = lambda im: np.frombuffer(im.constBits().asstring(im.sizeInBytes()), np.uint8).reshape(im.height(), im.bytesPerLine() // 4, 4)[:, :im.width()]
    al = A(img)[..., 3]; solid = al > 110
    if not solid.any(): return src
    ys, xs = np.where(solid.any(1))[0], np.where(solid.any(0))[0]; img = img.copy(int(xs[0]), int(ys[0]), int(xs[-1] - xs[0] + 1), int(ys[-1] - ys[0] + 1)); px = A(img); al = px[..., 3]; ch, cw = al.shape
    t = np.abs((np.arange(cw) + .5) / cw * 2 - 1)[None, :]; u = np.abs((np.arange(ch) + .5) / ch * 2 - 1)[:, None]; inner = (t ** 3.4 + u ** 3.4) < .86
    tile = .90 < cw / ch < 1.11 and float((al[inner] > 150).mean()) > .985
    out = QPixmap(size, size); out.fill(Qt.GlobalColor.transparent); full = QRectF(0, 0, size, size); path = squircle_path(full)
    p = QPainter(out); p.setRenderHints(QPainter.RenderHint.Antialiasing | QPainter.RenderHint.SmoothPixmapTransform); p.setPen(Qt.PenStyle.NoPen); g = QLinearGradient(0, 0, 0, size)
    if tile:
        def edge(rows):
            q = px[rows, int(cw * .3):int(cw * .7) + 1].reshape(-1, 4); q = q[q[:, 3] > 200]; c = q.mean(0) if len(q) else np.array([250, 246, 244, 255]); return QColor(int(c[2]), int(c[1]), int(c[0]))
        n = max(1, ch // 24); g.setColorAt(0, edge(slice(n // 2, n * 2))); g.setColorAt(1, edge(slice(ch - n * 2, ch - n // 2 or None))); p.setBrush(QBrush(g)); p.drawPath(path)
        b = QBrush(img); m = size * .012; tr = QTransform(); tr.translate(-m, -m); tr.scale((size + 2 * m) / cw, (size + 2 * m) / ch); b.setTransform(tr); p.setBrush(b); p.drawPath(path)
    else:
        g.setColorAt(0, QColor("#ffffff")); g.setColorAt(1, QColor("#e3e8f0")); p.setBrush(QBrush(g)); p.drawPath(path)
        fill = float((al > 150).mean()); k = size * (.72 if fill < .45 else .68 if fill < .7 else .64) / max(cw, ch); w, h = cw * k, ch * k
        wt = al.astype(np.float32); cx = float((wt.sum(0) * (np.arange(cw) + .5)).sum() / wt.sum()) / cw - .5; cy = float((wt.sum(1) * (np.arange(ch) + .5)).sum() / wt.sum()) / ch - .5
        lim = size * .03; dx, dy = (max(-lim, min(lim, -c * s_ * .35)) for c, s_ in ((cx, w), (cy, h)))
        p.drawImage(QRectF((size - w) / 2 + dx, (size - h) / 2 + dy, w, h), img)
    _glass_edge(p, size); p.end(); return out

OWN_ICONS = HYPER.parent / "icons/HyperOS"
def own_icon(name: str) -> bool:
    """Иконка из темы HyperOS уже нарисована в нужной форме (или обработана hyper-iconify): второй раз маску не накладываем."""
    return (OWN_ICONS / "scalable/apps" / f"{name}.svg").exists() or (OWN_ICONS / "512x512/apps" / f"{name}.png").exists()

_blur_x = None
def blur_rects(x, y, w, h, r, clip=None):
    """Скруглённый прямоугольник как список прямоугольников (x, y, w, h): по строке на пиксель дуги, одинаковые строки склеены."""
    r = max(0, min(r, h // 2, w // 2)); runs = []
    for dy in range(h):
        k = min(dy, h - 1 - dy); d = r - k - 0.5
        inset = int(math.ceil(r - math.sqrt(max(r * r - d * d, 0)) - 0.01)) if d > 0 else 0
        if runs and runs[-1][0] == inset: runs[-1][2] += 1
        else: runs.append([inset, y + dy, 1])
    out = [(x + i, yy, w - 2 * i, n) for i, yy, n in runs if w - 2 * i > 0]
    if clip:
        cw, ch = clip; res = []
        for a, b, c, d in out:
            a2, b2, c2, d2 = max(a, 0), max(b, 0), min(a + c, cw), min(b + d, ch)
            if c2 > a2 and d2 > b2: res.append((a2, b2, c2 - a2, d2 - b2))
        out = res
    return out

def set_blur_region(wid: int, rects) -> bool:
    """_KDE_NET_WM_BLUR_BEHIND_REGION; пустой список снимает свойство."""
    return set_x11_cardinals(wid, "_KDE_NET_WM_BLUR_BEHIND_REGION", [v for rc in rects for v in rc])

def set_x11_cardinals(wid: int, prop: str, values) -> bool:
    """Числовое свойство окна X11 напрямую через xcb; пустой список снимает свойство.
    Утилита xprop не годится: она молча обрезает список до 64 чисел (16 прямоугольников), и KWin размывал только
    полоски по краям, а середина оставалась без размытия."""
    global _blur_x
    import ctypes as C, ctypes.util
    try:
        if _blur_x is None:
            X = C.CDLL(ctypes.util.find_library("xcb") or "libxcb.so.1"); libc = C.CDLL(None)
            class Cookie(C.Structure): _fields_ = [("seq", C.c_uint)]
            class Atom(C.Structure): _fields_ = [("type", C.c_uint8), ("pad", C.c_uint8), ("seq", C.c_uint16), ("length", C.c_uint32), ("atom", C.c_uint32)]
            X.xcb_connect.restype = C.c_void_p; X.xcb_connect.argtypes = [C.c_char_p, C.c_void_p]
            X.xcb_connection_has_error.argtypes = [C.c_void_p]; X.xcb_flush.argtypes = [C.c_void_p]
            X.xcb_intern_atom.restype = Cookie; X.xcb_intern_atom.argtypes = [C.c_void_p, C.c_uint8, C.c_uint16, C.c_char_p]
            X.xcb_intern_atom_reply.restype = C.POINTER(Atom); X.xcb_intern_atom_reply.argtypes = [C.c_void_p, Cookie, C.c_void_p]
            X.xcb_change_property.restype = Cookie
            X.xcb_change_property.argtypes = [C.c_void_p, C.c_uint8, C.c_uint32, C.c_uint32, C.c_uint32, C.c_uint8, C.c_uint32, C.c_void_p]
            X.xcb_delete_property.restype = Cookie; X.xcb_delete_property.argtypes = [C.c_void_p, C.c_uint32, C.c_uint32]
            libc.free.argtypes = [C.c_void_p]
            conn = X.xcb_connect(None, None)
            if X.xcb_connection_has_error(conn): return False
            _blur_x = (X, conn, libc, {})
        X, conn, libc, atoms = _blur_x
        def intern(n):
            if n not in atoms:
                b = n.encode(); rep = X.xcb_intern_atom_reply(conn, X.xcb_intern_atom(conn, 0, len(b), b), None)
                if not rep: raise OSError(n)
                atoms[n] = rep.contents.atom; libc.free(rep)
            return atoms[n]
        atom = intern(prop); kind = 4 if any(isinstance(v, str) for v in values) else 6
        vals = [intern(v) if isinstance(v, str) else int(v) for v in values]
        if vals: X.xcb_change_property(conn, 0, wid, atom, kind, 32, len(vals), (C.c_uint32 * len(vals))(*vals))   # REPLACE
        else: X.xcb_delete_property(conn, wid, atom)
        return X.xcb_flush(conn) > 0
    except Exception: return False

def glass_state(timeout=1500):
    """Эффект KWin hyperdockglass: True - работает, False - его точно нет, None - KWin занят и не ответил (это НЕ значит, что стекла нет)."""
    try:
        from PyQt6.QtDBus import QDBus, QDBusConnection, QDBusMessage
        def ask(m):
            msg = QDBusMessage.createMethodCall("org.kde.KWin", "/Effects", "org.kde.kwin.Effects", m); msg.setArguments(["hyperdockglass"])
            r = QDBusConnection.sessionBus().call(msg, QDBus.CallMode.Block, timeout); a = r.arguments()
            if r.type() == QDBusMessage.MessageType.ErrorMessage: return None
            return bool(a) and a[0] is True
        st = ask("isEffectLoaded")
        return ask("loadEffect") if st is False else st
    except Exception: return None

def glass_installed() -> bool:
    return any(Path("/usr/lib").glob("*/qt6/plugins/kwin/effects/plugins/hyperdockglass.so"))

def glass_ready() -> bool:
    """Для короткого запуска окон: молчит KWin - верим, что установленный эффект работает, и не держим открытие окна."""
    st = glass_state(300)
    return glass_installed() if st is None else st

_GLASS = set()
def glass_area(name, x, y, w, h, r, blur=0):
    """Где в окне может быть стекло (логические px, с запасом на анимацию). Точную форму каждый кадр отдаёт ui/GlassMark.qml; нет точек в кадре - нет и стекла (o: 0)."""
    rd = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    try:
        tmp = os.path.join(rd, f".hyperos-glass-{name}.{os.getpid()}")
        with open(tmp, "w") as f: json.dump({"x": x, "y": y, "w": w, "h": h, "r": r, "b": blur, "o": 0}, f)
        own = os.path.join(rd, f"hyperos-glass-{name}.{os.getpid()}.json")
        if own not in _GLASS:
            import atexit; _GLASS.add(own); atexit.register(lambda: os.path.exists(own) and os.remove(own))
        with open(own + "~", "w") as f: json.dump({"x": x, "y": y, "w": w, "h": h, "r": r, "b": blur, "o": 0}, f)
        os.replace(own + "~", own); os.replace(tmp, os.path.join(rd, f"hyperos-glass-{name}.json"))
    except OSError: pass

class Blur(QObject):
    """Реальное размытие того, что лежит ПОД окном (окна, рабочий стол): область _KDE_NET_WM_BLUR_BEHIND_REGION для KWin.
    В QML: blur.setBlur(x, y, w, h, radius) в координатах окна. self.win ставится после eng.load()."""
    fxChanged = pyqtSignal()
    def __init__(self, glass=""):
        super().__init__(); self.win = None; self._glass = glass; self._fx = bool(glass) and glass_ready(); self._last = None
        if glass and not self._fx:
            from PyQt6.QtCore import QTimer
            for ms in (400, 1500, 4000): QTimer.singleShot(ms, self._again)
    def _again(self):
        if self._fx or not glass_ready(): return
        self._fx = True
        if self._last: glass_area(self._glass, *self._last)
        self.fxChanged.emit()
    @pyqtProperty(float, notify=fxChanged)
    def veil(self):
        """Во сколько раз ослабить подложку окна: ползунок «Жидкое стекло» левее середины делает её прозрачнее."""
        if not self._fx: return 1.0
        try: d = float(json.loads((Path.home() / ".config/hyperdock.json").read_text()).get("density", 0.5))
        except Exception: d = 0.5
        return 0.3 + 0.7 * max(0.0, min(1.0, d * 2))
    @pyqtSlot()
    def reload(self): self.fxChanged.emit()
    @pyqtProperty(bool, notify=fxChanged)
    def fx(self): return self._fx
    @pyqtSlot(float, float, float, float, float, float)
    def setArea(self, x, y, w, h, r, blur):
        self._last = (x, y, w, h, r, blur)
        if self._fx: glass_area(self._glass, x, y, w, h, r, blur)
    @pyqtSlot(float, float, float, float, float)
    def setBlur(self, x, y, w, h, r):
        win = self.win
        if win is None or w <= 0 or h <= 0 or self._fx: return
        k = float(win.devicePixelRatio() or 1.0)
        x, y, w, h, r = (int(round(v * k)) for v in (x, y, w, h, r))
        set_blur_region(int(win.winId()), blur_rects(x, y, w, h, r))

ICON_STYLES = ("default", "dark", "clear", "tinted")

MASKED = {**{n: ("hypersettings", "#f4f5f9", "#9ea2ae") for n in ['hypersettings', 'org.kde.systemsettings', 'preferences-system', 'systemsettings']}, **{n: ("firefox", "#6fd0ff", "#1c7dff") for n in ['firefox', 'firefox-esr', 'internet-web-browser', 'web-browser']}}

def _oklch(c):
    """sRGB 0..1 -> светлота, насыщенность, тон (OKLCH): в этом пространстве одинаковая светлота и на глаз одинакова у любого цвета."""
    l = [((v + .055) / 1.055) ** 2.4 if v > .04045 else v / 12.92 for v in c]
    a, b, d = (sum(k * v for k, v in zip(m, l)) ** (1 / 3) for m in ((.4122214708, .5363325363, .0514459929), (.2119034982, .6806995451, .1073969566), (.0883024619, .2817188376, .6299787005)))
    L, A, B = (sum(k * v for k, v in zip(m, (a, b, d))) for m in ((.2104542553, .7936177850, -.0040720468), (1.9779984951, -2.4285922050, .4505937099), (.0259040371, .7827717662, -.8086757660)))
    return L, math.hypot(A, B), math.atan2(B, A)

def _rgb(L, C, h):
    """OKLCH -> sRGB; если такого цвета на экране нет, уменьшаем насыщенность, а не режем каналы (иначе уплывает тон)."""
    for _ in range(24):
        A, B = C * math.cos(h), C * math.sin(h); q = [(L + x * A + y * B) ** 3 for x, y in ((.3963377774, .2158037573), (-.1055613458, -.0638541728), (-.0894841775, -1.2914855480))]
        o = [sum(k * v for k, v in zip(m, q)) for m in ((4.0767416621, -3.3077115913, .2309699292), (-1.2684380046, 2.6097574011, -.3413193965), (-.0041960863, -.7034186147, 1.7076147010))]
        if min(o) > -.002 and max(o) < 1.002: break
        C *= .92
    return [min(1.0, max(0.0, 1.055 * max(v, 0) ** (1 / 2.4) - .055 if v > .0031308 else 12.92 * v)) for v in o]

def tint_ramp(tint):
    """Свой цвет -> (плитка сверху, плитка снизу, тень рисунка, середина, свет). Плитка - сам выбранный цвет, рисунок на ней светлый.
    Светлоту держим в пределах, где светлый рисунок читается: слишком светлый цвет чуть темнеет, слишком тёмный чуть светлеет."""
    c = QColor(tint) if QColor(tint).isValid() else QColor("#0a84ff"); L, C, h = _oklch(c.getRgbF()[:3]); g = math.degrees(h) % 360
    yel = min(1, max(0, 1 - abs(g - 92) / 48)); low = math.radians(g - yel * 24)
    k = min(1.0, C / .05); L = min(.69 + .11 * yel, max(.50, L))
    return _rgb(min(.76 + .10 * yel, L + .055), C, h), _rgb(L - .115, C * .96, low), _rgb(.815, min(C, .10) * k, h), _rgb(.925, min(C, .045) * k, h), _rgb(.992, min(C, .008) * k, h)

def _from_mask(mask, img, style, tint, spec):
    """Плитка нужного стиля и рисунок по форме: края чистые в любом размере."""
    W, H = img.width(), img.height(); hi = Qt.TransformationMode.SmoothTransformation; tc = QColor(tint) if QColor(tint).isValid() else QColor("#0a84ff")
    def layer(alpha, top, bot, k=1.0):
        o = QImage(W, H, QImage.Format.Format_ARGB32_Premultiplied); o.fill(0); q = QPainter(o); g = QLinearGradient(0, 0, 0, H); g.setColorAt(0, top); g.setColorAt(1, bot); q.setOpacity(k); q.fillRect(0, 0, W, H, g); q.setOpacity(1)
        q.setCompositionMode(QPainter.CompositionMode.CompositionMode_DestinationIn); q.drawImage(0, 0, alpha); q.end(); return o
    def alpha(ch):
        g8 = mask
        if ch is not None:
            import numpy as np
            z = mask.convertToFormat(QImage.Format.Format_RGB888); v = np.frombuffer(z.constBits().asstring(z.sizeInBytes()), np.uint8).reshape(z.height(), z.bytesPerLine())[:, :z.width() * 3].reshape(z.height(), z.width(), 3)[..., ch].copy(); g8 = QImage(v.tobytes(), z.width(), z.height(), z.width(), QImage.Format.Format_Grayscale8).copy()
        o = QImage(W, H, QImage.Format.Format_ARGB32); o.fill(QColor("white")); o.setAlphaChannel(g8.convertToFormat(QImage.Format.Format_Grayscale8).scaled(W, H, Qt.AspectRatioMode.IgnoreAspectRatio, hi)); return o
    layered = not mask.isGrayscale(); a = alpha(0 if layered else None)
    mix = lambda c, d, t: QColor.fromRgbF(*(x + (y - x) * t for x, y in zip(c.getRgbF()[:3], d.getRgbF()[:3]))); w, b = QColor("white"), QColor("#05050a")
    plate, ink = {"dark": ((QColor("#3c3d44"), QColor("#16171b"), 1), (QColor(spec[1]), QColor(spec[2]))), "clear": ((w, w, .02), (w, QColor("#eef2f7"))), "tinted": ((*(QColor.fromRgbF(*c) for c in tint_ramp(tint)[:2]), 1), (QColor.fromRgbF(*tint_ramp(tint)[4]), QColor.fromRgbF(*tint_ramp(tint)[3])))}[style]
    res = QPixmap(W, H); res.fill(Qt.GlobalColor.transparent); p = QPainter(res); p.setRenderHint(QPainter.RenderHint.Antialiasing); p.drawImage(0, 0, layer(img, plate[0], plate[1], plate[2]))
    if layered:
        ramp = [QColor.fromRgbF(*c) for c in tint_ramp(tint)]
        well, ring = {"dark": ((QColor("#07080b"), .62), (QColor("#747782"), QColor("#5d606b"), 1)), "clear": ((QColor("#0a1622"), .20), (w, w, .46)), "tinted": ((mix(ramp[1], b, .72), .66), (mix(ramp[2], ramp[0], .30), mix(ramp[2], ramp[0], .48), 1))}[style]
        p.drawImage(0, 0, layer(alpha(2), well[0], well[0], well[1])); p.drawImage(0, 0, layer(alpha(1), *ring))
    p.drawImage(0, 0, layer(a, ink[0], ink[1])); p.end()
    import numpy as np
    z = a.convertToFormat(QImage.Format.Format_Alpha8); return _glass(res, W, H, np.frombuffer(z.constBits().asstring(z.sizeInBytes()), np.uint8).reshape(H, z.bytesPerLine())[:, :W] / 255, clear=style == "clear")

def _glass(res, W, H, ink=None, soft=1.0, clear=False):
    """Стекло поверх готовой плитки: рисунок приподнят (тень под ним, свет на верхних гранях), сверху блик, по краю кромка, светлая там, откуда падает свет, и напротив.
    ink - где рисунок (0..1), soft - сила эффекта, clear - плитка прозрачная: блики кладём поверх в полную силу, иначе они тускнели вместе с ней."""
    if ink is not None:
        import numpy as np
        im = res.toImage().convertToFormat(QImage.Format.Format_ARGB32); a = np.frombuffer(im.constBits().asstring(im.sizeInBytes()), np.uint8).reshape(H, im.bytesPerLine() // 4, 4)[:, :W].astype(np.float32) / 255; rgb = a[..., :3]
        def down(m, n): o = np.zeros_like(m); o[n:] = m[:-n]; return o
        def up(m, n): o = np.zeros_like(m); o[:-n] = m[n:]; return o
        def blur(m, r):
            for ax in (0, 1):
                for _ in range(2): c = np.cumsum(np.pad(m, [(r + 1, r) if i == ax else (0, 0) for i in (0, 1)], mode="edge"), axis=ax); m = (np.take(c, range(2 * r + 1, c.shape[ax]), ax) - np.take(c, range(0, c.shape[ax] - 2 * r - 1), ax)) / (2 * r + 1)
            return m
        r = max(1, round(W / 80)); ink = np.clip(ink, 0, 1).astype(np.float32); sh = (blur(down(ink, max(1, round(W / 60))), max(1, round(W / 45))) * (1 - ink) * .34 * soft)[..., None]
        hl = (np.clip(ink - down(ink, r), 0, 1) * .60 * soft)[..., None]; lo = (np.clip(ink - up(ink, r), 0, 1) * .20 * soft)[..., None]
        rgb = rgb * (1 - sh); rgb = rgb + (1 - rgb) * hl; rgb = rgb * (1 - lo); o = a.copy(); o[..., :3] = rgb; q = (np.clip(o, 0, 1) * 255 + .5).astype(np.uint8).tobytes()
        res = QPixmap.fromImage(QImage(q, W, H, W * 4, QImage.Format.Format_ARGB32).copy())
    if clear: return _clear_glass(res, W, H)
    p = QPainter(res); p.setRenderHint(QPainter.RenderHint.Antialiasing); p.setCompositionMode(QPainter.CompositionMode.CompositionMode_SourceAtop); w = lambda k: QColor(255, 255, 255, int(255 * min(1, k * soft)))
    g = QLinearGradient(0, 0, 0, H); g.setColorAt(0, w(.24)); g.setColorAt(.30, w(.07)); g.setColorAt(.52, w(0)); p.fillRect(0, 0, W, H, g)
    g = QLinearGradient(0, H * .62, 0, H); g.setColorAt(0, QColor(0, 0, 0, 0)); g.setColorAt(1, QColor(0, 0, 0, int(34 * soft))); p.fillRect(0, 0, W, H, g); p.setBrush(Qt.BrushStyle.NoBrush)
    for wd, k in ((4.6, .26), (1.5, 1.0)):
        g = QLinearGradient(W * .12, 0, W * .88, H)
        for t, v in ((0, .88), (.26, .30), (.5, .07), (.76, .20), (1, .58)): g.setColorAt(t, w(v * k))
        mm = W * wd / 224; p.setPen(QPen(QBrush(g), W * wd / 112)); p.drawPath(squircle_path(QRectF(mm, mm, W - 2 * mm, H - 2 * mm)))
    p.end(); return res

def _clear_glass(res, W, H):
    """Толстое прозрачное стекло: свет собран у края, под кромкой тонкая тень. Середина чистая, без белой плёнки: само стекло рисует шейдер дока. Рисунок остаётся поверх."""
    out = QPixmap(W, H); out.fill(Qt.GlobalColor.transparent); p = QPainter(out); p.setRenderHint(QPainter.RenderHint.Antialiasing); k = W / 112; path = squircle_path(QRectF(0, 0, W, H)); w = lambda a: QColor(255, 255, 255, int(255 * a)); d = lambda a: QColor(6, 20, 44, int(255 * a))
    p.setPen(Qt.PenStyle.NoPen); g = QLinearGradient(0, 0, 0, H)
    for t, a in ((0, .05), (.45, .0), (1, .03)): g.setColorAt(t, w(a))
    p.setBrush(QBrush(g)); p.drawPath(path)
    def ring(m, wd, stops, col):
        g = QLinearGradient(W * .14, 0, W * .86, H)
        for t, a in stops: g.setColorAt(t, col(a))
        m = (m + wd / 2) * k; p.setBrush(Qt.BrushStyle.NoBrush); p.setPen(QPen(QBrush(g), wd * k)); p.drawPath(squircle_path(QRectF(m, m, W - 2 * m, H - 2 * m)))
    for i in range(7): ring(i * 1.5, 1.7, ((0, .16 * (1 - i / 7) ** 1.6), (.5, .04 * (1 - i / 7)), (1, .12 * (1 - i / 7) ** 1.6)), w)
    ring(2.0, 1.5, ((0, .05), (.35, .20), (.65, .22), (1, .07)), d)
    p.setPen(Qt.PenStyle.NoPen); c = QRadialGradient(W * .5, H * 1.02, W * .62); c.setColorAt(0, w(.05)); c.setColorAt(1, w(0)); p.setBrush(QBrush(c)); p.drawPath(path)
    p.drawPixmap(0, 0, res)
    ring(.25, 1.55, ((0, .98), (.22, .62), (.5, .26), (.78, .50), (1, .92)), w)
    p.end(); return out

def _two_tone(src, pm, style, tint):
    """Проводник: вся плитка одного цвета, на ней только глаза и улыбка. Берём тёмный вариант: в нём черты светлые."""
    import numpy as np
    img = QImage(str(src)).scaled(pm.width(), pm.height(), Qt.AspectRatioMode.IgnoreAspectRatio, Qt.TransformationMode.SmoothTransformation).convertToFormat(QImage.Format.Format_ARGB32); W, H = img.width(), img.height()
    a = np.frombuffer(img.constBits().asstring(img.sizeInBytes()), np.uint8).reshape(H, img.bytesPerLine() // 4, 4)[:, :W].astype(np.float32) / 255; rgb, al = a[..., 2::-1], a[..., 3:]
    ss = lambda x, lo, hi: (lambda t: t * t * (3 - 2 * t))(np.clip((x - lo) / (hi - lo), 0, 1)); lo = rgb.min(-1, keepdims=True); hi = rgb.max(-1, keepdims=True); y = np.linspace(0, 1, H, dtype=np.float32)[:, None, None]
    face = ss(lo, .50, .80)
    e = max(2, H // 14); face[:int(H * .2)] = face[-e:] = 0; face[:, :e] = face[:, -e:] = 0
    mark = face
    if style == "clear": out = np.ones_like(rgb); oa = al * np.clip(.02 + .96 * mark, 0, 1)
    else: t, b, _, _, top = (np.array(c, np.float32) for c in tint_ramp(tint)); out = (t * (1 - y) + b * y) * (1 - mark) + top * mark; oa = al
    o = np.empty((H, W, 4), np.float32); o[..., :3] = out[..., ::-1]; o[..., 3:] = oa; q = (np.clip(o, 0, 1) * 255 + .5).astype(np.uint8).tobytes()
    return _glass(QPixmap.fromImage(QImage(q, W, H, W * 4, QImage.Format.Format_ARGB32).copy()), W, H, mark[..., 0], clear=style == "clear")

def style_icon(pm: QPixmap, style: str, tint: str = "#0a84ff", name: str = "") -> QPixmap:
    """Стили значков: dark, clear (прозрачное стекло), tinted (свой цвет). default - без изменений.
    dark: плитка становится графитовой, а рисунок сохраняет цвет приложения: белый знак на цветной плитке (Music, App Store) светится её цветом,
    чёрный знак на светлой плитке (Calculator) становится светлым, цветной рисунок остаётся как есть."""
    if pm.isNull(): return pm
    if style not in ICON_STYLES[1:]: return _glass(QPixmap(pm), pm.width(), pm.height(), None, .62)
    own = OWN_ICONS / "variants" / style / f"{name}.png"
    if style in ("clear", "tinted") and not own.exists() and (OWN_ICONS / "variants/dark" / f"{name}.png").exists(): return _two_tone(OWN_ICONS / "variants/dark" / f"{name}.png", pm, style, tint)
    if name and own.exists():
        v = QPixmap(str(own))
        if not v.isNull(): return _glass(v.scaled(pm.size(), Qt.AspectRatioMode.IgnoreAspectRatio, Qt.TransformationMode.SmoothTransformation), pm.width(), pm.height(), None, .8, clear=style == "clear")
    try: import numpy as np
    except ImportError: return pm
    img = pm.toImage().convertToFormat(QImage.Format.Format_ARGB32); W, H = img.width(), img.height()
    shape = OWN_ICONS / "variants/mask" / f"{MASKED.get(name, ('', 0, 0))[0]}.png"
    if name in MASKED and shape.exists(): return _from_mask(QImage(str(shape)), img, style, tint, MASKED[name])
    a = np.frombuffer(img.constBits().asstring(img.sizeInBytes()), np.uint8).reshape(H, img.bytesPerLine() // 4, 4)[:, :W].astype(np.float32) / 255
    rgb, al = a[..., 2::-1], a[..., 3]; ss = lambda x, lo, hi: (lambda t: t * t * (3 - 2 * t))(np.clip((x - lo) / (hi - lo), 0, 1))
    y = np.linspace(0, 1, H, dtype=np.float32)[:, None, None]; rows = np.clip(np.arange(H), H // 5, H - 1 - H // 5)
    L, R = rgb[rows, int(W * .06)], rgb[rows, int(W * .94)]
    ref = ((L + R) / 2)[:, None, :]; two = float(np.abs(L[H // 2] - R[H // 2]).max()) > .22
    cov = ss(np.abs(rgb - ref).max(-1), .07, .30)[..., None]
    lum = (rgb @ np.array([.299, .587, .114], np.float32))[..., None]; hi = rgb.max(-1, keepdims=True); sat = (hi - rgb.min(-1, keepdims=True)) / np.maximum(hi, .02)
    ink_px = cov[..., 0] * al > .75; relief = None
    if ink_px.sum() > 60 and not two:
        l0, l1 = np.percentile(lum[ink_px], (3, 97)); hue = np.arctan2(1.7320508 * (rgb[..., 1] - rgb[..., 2]), 2 * rgb[..., 0] - rgb[..., 1] - rgb[..., 2])[..., None]
        s_ink = sat[ink_px]; hv = hue[ink_px][s_ink > .25]; multi = 0.0 if hv.size < 80 else float(np.clip((1 - np.hypot(np.cos(hv).mean(), np.sin(hv).mean())) * 1.5 - .12, 0, 1))
        span = float(l1 - l0); base_l = np.clip((lum - l0) / max(span, .02), 0, 1) if span > .10 else np.ones_like(lum)
        if multi > .05:
            w3 = .5 + .5 * np.sin(hue * 3 + .6); base_l = base_l * (1 - .62 * multi) + w3 * .62 * multi * ss(sat, .12, .35) + base_l * .62 * multi * (1 - ss(sat, .12, .35))
            gx = np.abs(np.roll(rgb, 1, 1) - np.roll(rgb, -1, 1)).max(-1, keepdims=True) + np.abs(np.roll(rgb, 1, 0) - np.roll(rgb, -1, 0)).max(-1, keepdims=True); base_l = base_l * (1 - .45 * multi * ss(gx, .16, .55) * cov)
        relief = np.clip(base_l, 0, 1); flat = span <= .10 and multi <= .05; dim = multi < .05 and float(np.median(lum[ink_px])) < .5
        if multi > .3: cov = cov * (1 - min(1.0, multi * 1.4) * (1 - ss(sat, .14, .34)))
    m = ref.mean((0, 1)); msat = float((m.max() - m.min()) / max(m.max(), .02)); mlum = float(m @ np.array([.299, .587, .114]))
    tc = QColor(tint if QColor(tint).isValid() else "#0a84ff"); T = np.array([tc.redF(), tc.greenF(), tc.blueF()], np.float32); out_a = al[..., None]
    if style == "dark":
        base = np.array([.235, .24, .265], np.float32) * (1 - y) + np.array([.085, .088, .105], np.float32) * y
        ink = rgb
        if two: out = rgb * np.array([.62, .66, .78], np.float32); cov = np.ones_like(cov)
        else:
            if msat > .35:
                g = np.clip(ref * 1.12 + .10 * (1 - y), 0, 1); glow = np.clip(g + (1 - g) * .10, 0, 1)
                white = ss(lum, .62, .88) * (1 - ss(sat, .18, .45)); ink = ink * (1 - white) + glow * np.clip(lum * 1.05, 0, 1.05) * white
            else:
                black = (1 - ss(lum, .30, .55)) * (1 - ss(sat, .30, .55)) * (1 if mlum > .45 else 0); ink = ink * (1 - black) + (.94 - .25 * lum) * black
            out = base * (1 - cov) + ink * cov
    elif style == "clear":
        v = .62 + .38 * lum
        if two: out = np.ones_like(rgb) * (.70 + .30 * lum); out_a = out_a * (.28 + .62 * ss(lum, .30, .92))
        else:
            if relief is not None and not flat:
                k = 1 - relief * .45 if mlum > .45 and dim else relief; out = np.ones_like(rgb) * (1 - cov) + (.80 + .20 * k) * cov; out_a = out_a * (.10 * (1 - cov) + (.74 + .24 * k) * cov)
            else:
                if mlum > .45: v = np.where(lum < .5, 1 - .3 * lum, v)
                out = np.ones_like(rgb) * (1 - cov) + v * cov; out_a = out_a * (.10 + .88 * cov)
    else:
        t, b, mid, up, top = (np.array(c, np.float32) for c in tint_ramp(tint)); base = t * (1 - y) + b * y
        k = relief if relief is not None and not flat else np.ones_like(lum)
        if relief is not None and mlum > .45 and dim and not flat: k = 1 - relief * .5
        ramp = lambda q: np.where(q < .5, mid + (up - mid) * (q * 2), up + (top - up) * (q * 2 - 1))
        out = base * (1 - lum) + ramp(.4 + .6 * lum) * lum if two else base * (1 - cov) + ramp(.18 + .82 * k) * cov
    o = np.empty((H, W, 4), np.float32); o[..., :3] = out[..., ::-1]; o[..., 3:] = out_a; b = (np.clip(o, 0, 1) * 255 + .5).astype(np.uint8).tobytes()
    res = QPixmap.fromImage(QImage(b, W, H, W * 4, QImage.Format.Format_ARGB32).copy())
    return _glass(res, W, H, None if two else cov[..., 0] * al, clear=style == "clear")

class IconStore:
    """Готовые значки на диске: форма и перекраска считаются один раз, а не при каждом запуске каждой программы."""
    VER = 13
    def __init__(self):
        self.dir = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "hyperos/icons"; n = 0
        for f in ("/usr/share/icons/hicolor/icon-theme.cache", "/usr/share/icons/hicolor", "/usr/share/icons/HyperOS/icon-theme.cache", "/usr/share/icons/HyperOS/variants/mask", str(Path.home() / ".local/share/icons/hicolor"), __file__):
            try: n = max(n, int(os.stat(f).st_mtime))
            except OSError: pass
        self.stamp = f"{self.VER}.{n}"
    def path(self, key, name):
        import hashlib
        t = ""
        if name.startswith("/"):
            try: t = str(os.stat(name).st_mtime_ns)
            except OSError: pass
        return self.dir / (hashlib.sha1(repr((self.stamp, key, t)).encode()).hexdigest()[:24] + ".png")
    def get(self, f):
        if not f.exists(): return None
        q = QPixmap(str(f)); return None if q.isNull() else q
    def put(self, f, pm):
        try:
            self.dir.mkdir(parents=True, exist_ok=True); t = f.with_suffix(f".{os.getpid()}"); pm.save(str(t), "PNG", 80); os.replace(t, f)
            if f.name[0] == "0":
                old = sorted(self.dir.glob("*.png"), key=lambda q: q.stat().st_mtime)
                for q in old[:-900]: q.unlink(missing_ok=True)
        except OSError: pass

class SquircleIcons(QQuickImageProvider):
    """image://theme/<имя иконки или путь>"""
    def __init__(self, auto=False):
        """auto: значкам без указанного стиля даём тот же стиль, что у дока (Launchpad, Spotlight)."""
        super().__init__(QQuickImageProvider.ImageType.Pixmap); self.cache = {}; self.auto = None; self.store = IconStore()
        if auto:
            try: d = json.loads((Path.home() / ".config/hyperdock.json").read_text()); d = d if isinstance(d, dict) else {}
            except Exception: d = {}
            st = d.get("iconStyle", "auto"); st = ("dark" if is_dark() else "default") if st == "auto" else st
            self.auto = (st, d.get("iconTint", "#0a84ff"), {k: v for k, v in (d.get("iconOverrides") or {}).items()})
    def requestPixmap(self, name, requested):
        s = requested.width() if requested.width() > 0 else 128
        name = unquote(name)
        name, _, q = name.partition("?")
        style, _, tint = q.partition("|"); tint = tint or "#0a84ff"
        if self.auto and not q: style, tint = self.auto[0], self.auto[1]
        key = (name, s, style, tint)
        if name.startswith(str(TRASH_DIR)):
            if key not in self.cache:
                pm = QPixmap(name)
                self.cache[key] = pm.scaled(s, s, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation) if not pm.isNull() else pm
            pm = self.cache[key]; return pm, pm.size()
        if key not in self.cache:
            keep = None if own_icon(name) and style not in ICON_STYLES[1:] else self.store.path(key, name); done = self.store.get(keep) if keep else None
            if done is not None: self.cache[key] = done; return done, done.size()
            ic = QIcon(name) if name.startswith("/") else QIcon.fromTheme(name, QIcon.fromTheme("application-x-executable"))
            src = ic.pixmap(QSize(s, s))
            if src.isNull(): src = QIcon.fromTheme("application-x-executable").pixmap(QSize(s, s))
            self.cache[key] = style_icon(src if own_icon(name) else squircle_icon(src, s), style, tint, name)
            if keep: self.store.put(keep, self.cache[key])
        pm = self.cache[key]; return pm, pm.size()

def wallpaper_path() -> str:
    """Реальные обои рабочего стола из конфигурации Plasma; иначе обои по умолчанию."""
    try:
        txt = (Path.home() / ".config/plasma-org.kde.plasma.desktop-appletsrc").read_text(errors="ignore")
        if re.search(r"^wallpaperplugin=org\.hyperos\.live$", txt, re.M):
            m = re.findall(r"^Poster=(.+)$", txt, re.M)
            if m and Path(m[-1]).is_file(): return m[-1]
        m = re.findall(r"^Image=(.+)$", txt, re.M)
        if m:
            p = m[-1].replace("file://", "").rstrip("/")
            pp = Path(p)
            if pp.is_dir():
                for c in sorted((pp / "contents/images").glob("3840x2160.*")) + sorted((pp / "contents/images").glob("*")): return str(c)
            elif pp.exists(): return str(pp)
    except Exception: pass
    return FALLBACK_WALLPAPER

JUNK_APPS = {"org.kde.kcalc", "org.kde.spectacle", "vim", "gvim", "winetricks", "slicksddm-customize", "software-properties-drivers-lxqt", "software-properties-drivers", "nvidia-settings",
             "im-config", "htop", "org.kde.kinfocenter", "org.kde.klipper", "xterm", "debian-xterm", "debian-uxterm", "system-config-printer"}

def app_name(e, default=""):
    """Имя программы на языке системы. Интерфейс русский, поэтому запасной язык тоже русский; английское имя только в английской системе."""
    l = (os.environ.get("LC_ALL") or os.environ.get("LC_MESSAGES") or os.environ.get("LANG") or "ru")[:2].lower()
    return e.get(f"Name[{l}]") or (e.get("Name[ru]") if l not in ("en", "uk", "kk") else "") or e.get("Name") or default

def list_apps():
    """Все приложения из .desktop: [{id, name, icon, exec, keywords}]"""
    seen, apps = set(), []
    for d in APP_DIRS:
        if not d.is_dir(): continue
        for f in sorted(d.glob("*.desktop")):
            if f.stem in seen: continue
            cp = configparser.RawConfigParser(strict=False, interpolation=None)
            try: cp.read(f, encoding="utf-8"); e = cp["Desktop Entry"]
            except Exception: continue
            if e.get("Type") != "Application" or e.get("NoDisplay", "").lower() == "true" or e.get("Hidden", "").lower() == "true": continue
            only = [x for x in e.get("OnlyShowIn", "").split(";") if x]
            if f.stem in JUNK_APPS or (only and "KDE" not in only) or "KDE" in e.get("NotShowIn", "").split(";"): seen.add(f.stem); continue
            seen.add(f.stem)
            apps.append({"id": f.stem, "name": app_name(e, f.stem), "icon": e.get("Icon", "application-x-executable"),
                         "exec": e.get("Exec", ""), "keywords": (e.get("Keywords", "") + " " + e.get("GenericName", "") + " " + e.get("Name", "") + " " + e.get("Keywords[ru]", "") + " " + os.path.basename((e.get("Exec", "") or " ").split(" ")[0])).lower()})
    return sorted(apps, key=lambda a: a["name"].lower())
