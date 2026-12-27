"""Яркость экрана HyperOS: одна точка для Пункта управления и Системных настроек.
Сначала то, чем пользуется сам KDE (PowerDevil), потому что оно работает на реальном железе:
  1) org.kde.ScreenBrightness (PowerDevil 6.2+): подсветка ноутбука и внешние мониторы по DDC/CI, все экраны сразу;
  2) org.kde.Solid.PowerManagement.Actions.BrightnessControl (старый D-Bus PowerDevil);
  3) brightnessctl -c backlight (/sys/class/backlight);
  4) программное затемнение: hyperdim.py рисует прозрачное чёрное окно (виртуалка, монитор без DDC).
Значение везде 0.0..1.0. Если способ ответил ошибкой, берётся следующий; всё пишется в ~/.cache/hyperos/brightness.log."""
import json, re, subprocess, time
from pathlib import Path

DIM_FILE = Path.home() / ".config/hyperos/dim.json"
LOG = Path.home() / ".cache/hyperos/brightness.log"
BUS = ("busctl", "--user", "--timeout=3")
SB, SB_ROOT = "org.kde.ScreenBrightness", "/org/kde/ScreenBrightness"
PM, PM_PATH, PM_IF = "org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement/Actions/BrightnessControl", "org.kde.Solid.PowerManagement.Actions.BrightnessControl"
MIN_SOFT = 0.12
_iface_cache = {}

def log(msg):
    try:
        LOG.parent.mkdir(parents=True, exist_ok=True)
        if LOG.exists() and LOG.stat().st_size > 200000: LOG.write_text("")
        with LOG.open("a") as f: f.write(time.strftime("%H:%M:%S ") + msg + "\n")
    except OSError: pass

def _run(*a, t=3.0):
    try:
        r = subprocess.run(a, capture_output=True, text=True, timeout=t)
        return r.returncode, r.stdout.strip(), r.stderr.strip()
    except Exception as e: return 1, "", str(e)

def _displays():
    rc, out, _ = _run(*BUS, "get-property", SB, SB_ROOT, SB, "DisplaysDBusNames")      # as 2 "display0" "display1"
    if rc != 0 or not out.startswith("as"): return []
    return re.findall(r'"([^"]+)"', out)

def _iface(path):
    """Имя интерфейса экрана ищем по самому объекту (там, где есть SetBrightness): не зависим от точного названия в версии KDE."""
    if path in _iface_cache: return _iface_cache[path]
    rc, out, _ = _run(*BUS, "introspect", SB, path, "--no-pager")
    cur = None
    for l in out.splitlines():
        if l.startswith("org.") and " interface " in l: cur = l.split()[0]
        elif cur and ".SetBrightness " in l.replace("\t", " ") + " " and "method" in l: _iface_cache[path] = cur; return cur
    _iface_cache[path] = SB + ".Display"; return _iface_cache[path]

def _prop(name, prop):
    path = f"{SB_ROOT}/{name}"
    rc, out, _ = _run(*BUS, "get-property", SB, path, _iface(path), prop)
    try: return int(out.split()[1]) if rc == 0 else None
    except (IndexError, ValueError): return None

def _legacy_max():
    rc, out, _ = _run(*BUS, "call", PM, PM_PATH, PM_IF, "brightnessMax")
    try: return int(out.split()[1]) if rc == 0 else 0
    except (IndexError, ValueError): return 0

def _backlight_dirs():
    try: return [d for d in Path("/sys/class/backlight").iterdir() if (d / "max_brightness").exists()]
    except OSError: return []

def _soft_get():
    try: return max(MIN_SOFT, min(1.0, float(json.loads(DIM_FILE.read_text()).get("level", 1.0))))
    except Exception: return 1.0

def _soft_set(v):
    try:
        DIM_FILE.parent.mkdir(parents=True, exist_ok=True)
        tmp = DIM_FILE.with_suffix(".tmp"); tmp.write_text(json.dumps({"level": round(v, 3)})); tmp.replace(DIM_FILE)
    except OSError: pass

def mode():
    if _displays(): return "plasma"
    if _legacy_max(): return "legacy"
    if _backlight_dirs(): return "backlight"
    return "soft"

def get():
    m = mode()
    if m == "plasma":
        vals = []
        for n in _displays():
            b, mx = _prop(n, "Brightness"), _prop(n, "MaxBrightness")
            if b is not None and mx: vals.append(b / mx)
        if vals: return sum(vals) / len(vals)
    if m == "legacy":
        rc, out, _ = _run(*BUS, "call", PM, PM_PATH, PM_IF, "brightness")
        mx = _legacy_max()
        try:
            if rc == 0 and mx: return min(1.0, int(out.split()[1]) / mx)
        except (IndexError, ValueError): pass
    if m == "backlight":
        d = _backlight_dirs()[0]
        try: return int((d / "brightness").read_text()) / int((d / "max_brightness").read_text())
        except (OSError, ValueError, ZeroDivisionError): pass
    return _soft_get()

import threading as _th
_lock = _th.Lock(); _last = [None]

def set(v):
    """Команды идут строго по очереди, и выполняется только самая свежая: иначе они обгоняли друг друга и яркость прыгала."""
    v = 1.0 if v > 0.985 else v; _last[0] = v
    with _lock:
        return _apply(v) if _last[0] == v else None

_quick = {"t": 0.0, "to": []}

def _apply(v):
    if time.monotonic() - _quick["t"] < 8 and _quick["to"]:
        if all(_run(*BUS, "call", SB, p, i, "SetBrightness", "iu", str(max(1, int(round(v * mx)))), "1")[0] == 0 for p, i, mx in _quick["to"]):
            _quick["t"] = time.monotonic(); return "plasma"
        _quick["to"] = []
    """Выставить яркость. Возвращает способ, которым получилось."""
    v = max(0.0, min(1.0, float(v)))
    m = mode(); ok = False
    if m == "plasma":
        to = []
        for n in _displays():
            mx = _prop(n, "MaxBrightness")
            if not mx: continue
            path = f"{SB_ROOT}/{n}"; to.append((path, _iface(path), mx))
            rc, _, err = _run(*BUS, "call", SB, path, _iface(path), "SetBrightness", "iu", str(max(1, int(round(v * mx)))), "1")
            if rc != 0: log(f"plasma {n}: ошибка {err}")
            ok = ok or rc == 0
        if ok:
            if _soft_get() < 1.0: _soft_set(1.0)
            _quick.update(t=time.monotonic(), to=to); return "plasma"
        log("plasma не сработал, пробую дальше"); m = "legacy" if _legacy_max() else ("backlight" if _backlight_dirs() else "soft")
    if m == "legacy":
        mx = _legacy_max()
        rc, _, err = _run(*BUS, "call", PM, PM_PATH, PM_IF, "setBrightnessSilent", "i", str(max(1, int(round(v * mx)))))
        if rc == 0: _soft_set(1.0); return "legacy"
        log(f"legacy: ошибка {err}"); m = "backlight" if _backlight_dirs() else "soft"
    if m == "backlight":
        rc, _, err = _run("brightnessctl", "-c", "backlight", "set", f"{max(1, int(round(v * 100)))}%")
        if rc == 0: _soft_set(1.0); return "backlight"
        log(f"brightnessctl: ошибка {err}")
    _soft_set(max(MIN_SOFT, v)); return "soft"
