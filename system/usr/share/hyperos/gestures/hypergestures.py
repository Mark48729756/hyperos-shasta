#!/usr/bin/env python3
"""HyperOS: жесты тачпада, поверх встроенных жестов KWin.

Встроенные жесты KWin 6.6 (их НЕ дублируем):
  3/4 пальца влево-вправо  -> переключение рабочих столов (Spaces)
  4 пальца вверх / вниз    -> Overview / сетка рабочих столов
  3 пальца щипок           -> Zoom (если включён эффект)
Добавляем здесь (см. DEFAULTS, можно менять в ~/.config/hypergestures.json):
  3 пальца вверх           -> Mission Control (Overview)
  3 пальца вниз            -> App Exposé (окна текущего приложения)
  4 пальца щипок внутрь    -> Launchpad
  4 пальца щипок наружу    -> показать рабочий стол
Источник событий: `libinput debug-events` (пакет libinput-tools).
"""
import json, os, re, shlex, subprocess, sys, time
from pathlib import Path

DEFAULTS = {
    "swipe_threshold": 45.0,
    "swipe_dominance": 1.5,
    "pinch_in": 0.82,
    "pinch_out": 1.22,
    "cooldown": 0.45,
    "swipe": {
        "3": {"up": "kwin:Overview", "down": "kwin:ExposeClass"},
    },
    "pinch": {
        "4": {"in": "run:python3 /usr/share/hyperos/spotlight/hyperspotlight.py --apps",
              "out": "kwin:Show Desktop"},
    },
}

LINE = re.compile(
    r"GESTURE_(SWIPE|PINCH|HOLD)_(BEGIN|UPDATE|END)\s+(?:\d+\s+)?[+-]?\d+\.\d+s\s+(\d+)(\s+cancelled)?"
    r"(?:\s+(-?\d+\.\d+)\s*/\s*(-?\d+\.\d+)\s*\(\s*(-?\d+\.\d+)\s*/\s*(-?\d+\.\d+)\s+unaccelerated\)"
    r"(?:\s+(-?\d+\.\d+)\s*@\s*(-?\d+\.\d+))?)?")


def load_config():
    cfg = json.loads(json.dumps(DEFAULTS))
    for p in (Path("/etc/hyperos/gestures.json"), Path.home() / ".config/hypergestures.json"):
        try:
            user = json.loads(p.read_text())
        except (OSError, ValueError):
            continue
        for k, v in user.items():
            if isinstance(v, dict) and isinstance(cfg.get(k), dict):
                for kk, vv in v.items():
                    cfg[k][kk] = vv
            else:
                cfg[k] = v
    return cfg


def run_action(action, dry=False):
    kind, _, arg = action.partition(":")
    if dry:
        print("ACTION", kind, arg, flush=True)
        return
    if kind == "kwin":
        subprocess.Popen(["busctl", "--user", "call", "org.kde.kglobalaccel", "/component/kwin",
                          "org.kde.kglobalaccel.Component", "invokeShortcut", "s", arg],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    elif kind == "run":
        subprocess.Popen(shlex.split(arg), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)


class Recognizer:
    def __init__(self, cfg, dry=False):
        self.cfg, self.dry = cfg, dry
        self.kind = None
        self.fingers = 0
        self.dx = self.dy = 0.0
        self.scale = 1.0
        self.last = 0.0

    def feed(self, line):
        m = LINE.search(line)
        if not m:
            return
        kind, phase, fingers = m.group(1).lower(), m.group(2), int(m.group(3))
        cancelled = bool(m.group(4))
        if phase == "BEGIN":
            self.kind, self.fingers = kind, fingers
            self.dx = self.dy = 0.0
            self.scale = 1.0
        elif phase == "UPDATE" and self.kind == kind:
            if m.group(7) is not None:
                self.dx += float(m.group(7))
                self.dy += float(m.group(8))
            if m.group(9) is not None:
                self.scale = float(m.group(9))
        elif phase == "END" and self.kind == kind:
            self.kind = None
            if not cancelled:
                self.finish(kind)

    def finish(self, kind):
        c = self.cfg
        now = time.monotonic()
        if now - self.last < c["cooldown"]:
            return
        action = None
        if kind == "swipe":
            ax, ay = abs(self.dx), abs(self.dy)
            if max(ax, ay) < c["swipe_threshold"]:
                return
            if ax >= ay * c["swipe_dominance"]:
                d = "right" if self.dx > 0 else "left"
            elif ay >= ax * c["swipe_dominance"]:
                d = "down" if self.dy > 0 else "up"
            else:
                return
            action = c["swipe"].get(str(self.fingers), {}).get(d)
        elif kind == "pinch":
            if self.scale <= c["pinch_in"]:
                d = "in"
            elif self.scale >= c["pinch_out"]:
                d = "out"
            else:
                return
            action = c["pinch"].get(str(self.fingers), {}).get(d)
        if action:
            self.last = now
            run_action(action, self.dry)


def main():
    cfg = load_config()
    if "--selftest" in sys.argv:
        rec = Recognizer(cfg, dry=True)
        for ln in sys.stdin:
            rec.feed(ln)
        return
    delay = 1
    while True:
        rec = Recognizer(cfg)
        started = time.monotonic()
        try:
            p = subprocess.Popen(["libinput", "debug-events"], stdout=subprocess.PIPE,
                                 stderr=subprocess.DEVNULL, text=True, bufsize=1)
            for ln in p.stdout:
                rec.feed(ln)
        except FileNotFoundError:
            print("hypergestures: нет libinput-tools", file=sys.stderr)
            return 1
        delay = 1 if time.monotonic() - started > 60 else min(delay * 2, 60)
        time.sleep(delay)


if __name__ == "__main__":
    sys.exit(main() or 0)
