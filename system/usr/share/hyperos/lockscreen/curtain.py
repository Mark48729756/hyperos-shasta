#!/usr/bin/env python3
"""Пока рабочий стол грузится, его не видно. Поверх всего стоит «Добро пожаловать» - то же, что показывает экран блокировки, поэтому
передача незаметна. Уходит оно один раз, когда панель, док и обои уже нарисованы."""
import os, re, subprocess, sys, threading, time
from pathlib import Path
FLAG = Path("/run/hyperos/start-locked"); RUN = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")); DONE = RUN / "hyperos-ready"; DOCK = RUN / "hyperdock.ready"
SHOWN = threading.Event(); SHEER = 0.996

def panels():
    """Панель Plasma загрузилась? Спрашиваем саму оболочку."""
    try: r = subprocess.run(["busctl", "--user", "--auto-start=no", "--timeout=3", "call", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell", "evaluateScript", "s", "print(panels().length)"], capture_output=True, text=True, timeout=5)
    except (OSError, subprocess.SubprocessError): return False
    return bool(re.search(r'"[1-9]', r.stdout))
def wait_desk():
    end = time.monotonic() + 45; shell = False
    while time.monotonic() < end:
        shell = shell or panels()
        if shell and DOCK.exists(): break
        time.sleep(.15)
    SHOWN.wait(6); time.sleep(.3); DONE.touch()

def shell_work():
    """(потрачено процессора и прочитано с диска, ждёт ли кто-то диск). Затихла и не ждёт - значит, всё нарисовала."""
    n = 0; stuck = False
    for p in Path("/proc").iterdir():
        if not p.name.isdigit(): continue
        try:
            who = (p / "comm").read_text().strip()
            if who not in ("plasmashell", "kwin_wayland"): continue
            for th in (p / "task").iterdir(): stuck = stuck or (th / "stat").read_text().rsplit(")", 1)[1].split()[0] == "D"
            if who == "plasmashell": a = (p / "stat").read_text().rsplit(")", 1)[1].split(); n += int(a[11]) + int(a[12]) + (int(re.search(r"^read_bytes: (\d+)", (p / "io").read_text(), re.M)[1]) >> 15)
        except (OSError, ValueError, TypeError, IndexError): pass
    return n, stuck

if __name__ == "__main__":
    locked = FLAG.exists()
    if DONE.exists(): sys.exit(0)
    threading.Thread(target=wait_desk, daemon=True).start()
    os.environ["QT_QPA_PLATFORM"] = "xcb"
    from PyQt6.QtCore import QTimer, QUrl
    from PyQt6.QtGui import QGuiApplication, QSurfaceFormat
    from PyQt6.QtQml import QQmlComponent, QQmlEngine
    fmt = QSurfaceFormat.defaultFormat(); fmt.setSwapInterval(0); QSurfaceFormat.setDefaultFormat(fmt)
    app = QGuiApplication(["ksplashqml"]); app.setApplicationName("ksplashqml"); app.setDesktopFileName("ksplashqml"); app.setQuitOnLastWindowClosed(False)
    e = QQmlEngine(); c = QQmlComponent(e, QUrl.fromLocalFile(str(Path(__file__).with_name("Curtain.qml")))); W = []
    for s in app.screens():
        w = c.createWithInitialProperties({"spin": not locked})
        if w is None: print(c.errorString(), file=sys.stderr); break
        w.setScreen(s); w.setGeometry(s.geometry()); w.setOpacity(SHEER); app.processEvents(); w.show(); W.append(w)
    QTimer.singleShot(1300, SHOWN.set); st = {"n": 0, "open": None if locked else time.time(), "ready": 0.0, "quiet": 0, "last": 0}; t = QTimer(); t.setInterval(100)
    def look():
        st["n"] += 1; now = time.time()
        if st["n"] % 5 == 0 and st["n"] < 1200: [w.raise_() for w in W]
        if st["open"] is None:
            if FLAG.exists(): return
            st["open"] = now; [w.setProperty("spin", True) for w in W]
        if not DONE.exists(): return
        st["ready"] = st["ready"] or now; since = now - max(st["ready"], st["open"]); v, stuck = shell_work()
        st["quiet"] = 0 if stuck or v - st["last"] > 4 else st["quiet"] + 1; st["last"] = v
        if since > 1.0 and st["quiet"] >= 7 or since > 15: t.stop(); [w.setProperty("closing", True) for w in W]; QTimer.singleShot(380, app.quit)
    t.timeout.connect(look); t.start(); app.exec()
    while not DONE.exists(): time.sleep(.2)
