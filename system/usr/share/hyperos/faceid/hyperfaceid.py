#!/usr/bin/env python3
"""FaceID HyperOS.  hyperfaceid.py daemon | enroll | status | remove | enable | disable
daemon: пользовательская служба. Пока сеанс заблокирован - включает камеру, сверяет лицо, проверяет «живость» и вызывает
loginctl unlock-session. Состояние для анимации на экране блокировки пишет в $XDG_RUNTIME_DIR/hyperos-faceid/state.json.
Пароль на экране блокировки работает всегда как раньше; FaceID только дополнение и только если пароль учётной записи задан."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T
import fcntl, json, os, statistics, subprocess, sys, threading, time, traceback
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import faceid_core as fc

RUN = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")) / "hyperos-faceid"
STATE = RUN / "state.json"
_seq = 0
_snap = {"state": "off", "prompt": "", "layout": ""}
_bus = threading.Lock()
LOCKED = False
VENV = Path("/opt/hyperos/faceid-venv")
LOG = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "hyperos" / "faceid.log"
_lockfile = None

def log(*a):
    try:
        LOG.parent.mkdir(parents=True, exist_ok=True)
        with open(LOG, "a") as f: f.write(time.strftime("%F %T ") + " ".join(str(x) for x in a) + "\n")
    except Exception: pass

def locked():
    """Сеанс заблокирован? Значение держит поток watch() (опрос kscreenlocker по D-Bus)."""
    return LOCKED

def maybe_reexec():
    """Демон стартует при входе, а зависимости (venv) ставит служба hyper-faceid-setup и может не успеть:
    тогда мы запущены на системном python без cv2/mediapipe. Как только venv появился, перезапускаем себя в нём."""
    py = VENV / "bin" / "python"
    if py.exists() and os.path.realpath(sys.prefix) != os.path.realpath(str(VENV)) and os.environ.get("HYPERFID_NOEXEC") != "1":
        log("перезапуск в venv", py)
        os.execv(str(py), [str(py), os.path.abspath(__file__), *(sys.argv[1:] or ["daemon"])])

def single_instance():
    """Один демон на пользователя (автозапуск и ручной запуск не должны драться за камеру и каталог шины)."""
    global _lockfile
    RUN.mkdir(parents=True, exist_ok=True, mode=0o700)
    f = open(RUN / "daemon.lock", "w")
    try: fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError: return False
    f.write(str(os.getpid())); f.flush(); _lockfile = f
    return True

def _atomic(path, text):
    tmp = path.with_suffix(path.suffix + ".tmp"); tmp.write_text(text); os.replace(tmp, path)

def _emit():
    """Записать текущий снимок состояния (вызывать под _bus)."""
    global _seq
    _seq += 1
    RUN.mkdir(parents=True, exist_ok=True, mode=0o700)
    j = {**_snap, "seq": _seq}
    _atomic(STATE, json.dumps(j))
    q = lambda v: json.dumps(str(v))
    _atomic(RUN / f"m{_seq:06d}.qml", "import QtQuick\nItem { property string st: %s; property string pr: %s; property string lay: %s; property int sq: %d }\n"
            % (q(j["state"]), q(j["prompt"]), q(j["layout"]), _seq))

def put(state, prompt=""):
    """state: off | scanning | ok | fail. prompt: left | right | '' (задание для головы)."""
    with _bus:
        _snap["state"], _snap["prompt"] = state, prompt; _emit()

def bus_reset(layout=""):
    """Новая блокировка (или разблокировка): старые файлы сообщений удаляем, но НУМЕРАЦИЮ НЕ СБРАСЫВАЕМ.
    Qt кэширует компоненты по имени файла, поэтому повтор имени m000001.qml показал бы на экране старое содержимое."""
    with _bus:
        RUN.mkdir(parents=True, exist_ok=True, mode=0o700)
        for f in RUN.glob("m*.qml"):
            try: f.unlink()
            except OSError: pass
        _snap.update(state="off", prompt="", layout=layout)
        _atomic(RUN / "hello.qml", "import QtQuick\nItem { }\n")
        _emit()

def set_layout(code):
    with _bus:
        if _snap["layout"] != code: _snap["layout"] = code; _emit()

def _run(cmd, t=2):
    try: return subprocess.run(cmd, capture_output=True, text=True, timeout=t)
    except Exception: return None

def screen_locked():
    """Сначала спрашиваем kscreenlocker по D-Bus (не зависит от XDG_SESSION_ID, которого у автозапускаемой службы может не быть),
    потом loginctl."""
    r = _run(["busctl", "--user", "call", "org.freedesktop.ScreenSaver", "/ScreenSaver", "org.freedesktop.ScreenSaver", "GetActive"])
    if r is not None and r.returncode == 0: return r.stdout.strip().endswith("true")
    for sid in session_ids():
        r = _run(["loginctl", "show-session", sid, "-p", "LockedHint", "--value"])
        if r is not None and r.stdout.strip() == "yes": return True
    return False

def session_ids():
    ids = []
    if os.environ.get("XDG_SESSION_ID"): ids.append(os.environ["XDG_SESSION_ID"])
    r = _run(["loginctl", "list-sessions", "--no-legend"])
    if r is not None:
        for ln in r.stdout.splitlines():
            c = ln.split()
            if len(c) >= 2 and c[1] == str(os.getuid()) and c[0] not in ids: ids.append(c[0])
    return ids

def current_layout():
    """Код раскладки для плашки на экране блокировки: RU / EN ... Спрашиваем kded-модуль клавиатуры KDE."""
    r = _run(["busctl", "--user", "call", "org.kde.keyboard", "/Layouts", "org.kde.KeyboardLayouts", "getCurrentLayout"])
    if r is None or r.returncode != 0: return ""
    parts = r.stdout.split('"')
    code = parts[1].strip().lower() if len(parts) > 1 else ""
    code = code.split("(")[0].strip()
    return {"us": "EN", "gb": "EN", "en": "EN"}.get(code, code[:2].upper())

WAKE = threading.Event()
def set_locked(now):
    global LOCKED
    if now and not LOCKED: bus_reset(current_layout()); LOCKED = True; WAKE.set()
    elif not now and LOCKED: LOCKED = False; WAKE.clear(); bus_reset(_snap["layout"])

def watch():
    """Поток: ждёт сигнал ActiveChanged от службы блокировки. Раньше ради этого дважды в секунду запускалась отдельная программа."""
    import shutil
    while True:
        try:
            set_locked(screen_locked())
            if not shutil.which("gdbus"): time.sleep(0.35 if LOCKED else 0.5); continue
            p = subprocess.Popen(["gdbus", "monitor", "--session", "--dest", "org.freedesktop.ScreenSaver", "--object-path", "/ScreenSaver"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
            set_locked(screen_locked())
            for ln in p.stdout:
                if "ActiveChanged" in ln: set_locked("true" in ln)
            p.wait(); time.sleep(1)
        except Exception as e: print("faceid watch:", e, file=sys.stderr); time.sleep(1)

def watch_layout():
    while True:
        WAKE.wait()
        try: set_layout(current_layout())
        except Exception: pass
        time.sleep(0.9)

def has_password():
    return not Path(f"/var/lib/hyperos/lockflags/uid-{os.getuid()}.qml").exists()

def unlock():
    for sid in session_ids(): _run(["loginctl", "unlock-session", sid], 5)

def screen_on():
    """Экран светится? Погас - камеру не трогаем. Неизвестно (нет данных от драйвера) - считаем, что светится."""
    seen = False
    for c in Path("/sys/class/drm").glob("card*-*"):
        try:
            if (c / "status").read_text().strip() != "connected": continue
            seen = True
            if (c / "dpms").read_text().strip() == "On": return True
        except OSError: pass
    return not seen

def scan_once(S, cfg, tpl, quiet=False):
    """Одна попытка: True = свой, False = лицо есть, но не подтверждено, "none" = перед камерой никого, None = камера не открылась.
    quiet: плашка появляется только тогда, когда в кадре нашлось лицо."""
    box = {}
    def load():
        try: S["eng"] = fc.Engine()
        except Exception as e: box["err"] = e
    th = threading.Thread(target=load, daemon=True) if S["eng"] is None else None
    if th: th.start()
    cap = fc.open_camera()
    if th: th.join()
    if "err" in box:
        if cap is not None: cap.release()
        raise RuntimeError(box["err"])
    if cap is None: return None
    eng = S["eng"]
    live = fc.Liveness(strict=cfg["strict"]); sims = []; n = 0; last_prompt = None; t0 = time.monotonic(); limit = 4.0 if quiet else cfg["timeout"]
    try:
        while time.monotonic() - t0 < limit and locked():
            fr = fc.grab(cap)
            if fr is None: time.sleep(0.05); continue
            P = eng.mesh_points(fr)
            if P is None: continue
            if n == 0: t0 = time.monotonic(); limit = cfg["timeout"]
            yaw, pitch, _ = live.feed(P); n += 1
            if live.prompt() != last_prompt: last_prompt = live.prompt(); put("scanning", last_prompt)
            if n % 3 == 0 and abs(yaw) < 0.2 and abs(pitch) < 0.3:
                v = eng.embed(fr)
                if v is not None: sims.append(eng.similarity(v, tpl))
            if len(sims) >= 3 and statistics.median(sims) < cfg["threshold"] * 0.6: return False
            if live.passed and len(sims) >= 2 and statistics.median(sims) >= cfg["threshold"] and max(sims) >= cfg["threshold"]: return True
            if len(sims) >= 3 and statistics.median(sims) >= cfg["threshold"]: limit = cfg["timeout"] * 2.2
        log("скан: кадров с лицом", n, "сравнений", len(sims), "сходство", round(statistics.median(sims), 2) if sims else "-", "поворот", live.turned, "объём", live.three_d)
        return False if n >= 5 else "none"
    finally: cap.release()

def _step(S):
    """Один проход главного цикла. Любое исключение ловит daemon() и пишет в лог, демон не умирает."""
    if not locked():
        if S["active"]: put("off"); log("разблокировано"); S["active"] = False
        if WAKE.wait(60 if S["eng"] is not None else None): return
        if S["eng"] is not None: os.execv(sys.executable, [sys.executable, os.path.abspath(__file__), "daemon"])
        return
    if not S["active"]:
        S.update(active=True, done=False, tries=0, empty=0, nocam=0, on=True); log("блокировка: начало")
        maybe_reexec()
    if S["done"]: time.sleep(0.7); return
    on = screen_on()
    if on != S["on"]:
        S["on"] = on
        if on: S.update(empty=0, nocam=0); log("экран включился: ищем лицо снова")
        else: put("off")
    if not on: time.sleep(0.4); return
    cfg = fc.load_cfg()
    for ok, why in ((cfg["enabled"], "выключен в настройках"), (fc.enrolled(), "лицо не записано"), (has_password(), "у аккаунта нет пароля"),
                    (not Path("/run/hyperos/start-locked").exists(), "первый вход после включения только по паролю")):
        if not ok: log("FaceID не запускается:", why); put("off"); S["done"] = True; return
    if not fc.has_camera(): return _no_camera(S, "нет камеры /dev/video*")
    first = S["empty"] == 0
    if first: put("scanning")
    try: tpl = fc.load_templates(); res = scan_once(S, cfg, tpl, quiet=not first)
    except (RuntimeError, ImportError) as e:
        log("faceid: недоступен (зависимости не установлены?):", repr(e)); put("off"); S["done"] = True; return
    except Exception:
        log("ошибка скана:\n" + traceback.format_exc()); return _no_camera(S, "скан прервался")
    if not locked(): return
    if res is None: return _no_camera(S, "камера не открылась")
    S["nocam"] = 0
    if res == "none":
        S["empty"] += 1; put("off"); _pause(1.0 if S["empty"] < 20 else 6.0); return
    if res: log("лицо распознано, разблокировка"); put("ok"); time.sleep(0.85); unlock(); S["done"] = True; return
    S["tries"] += 1; S["empty"] = 0; log("лицо не распознано, попытка", S["tries"]); put("fail"); time.sleep(1.6)
    if S["tries"] >= cfg["max_tries"]: put("off"); S["done"] = True

def _pause(sec):
    t = time.monotonic()
    while time.monotonic() - t < sec and locked(): time.sleep(0.2)

def _no_camera(S, why):
    """После сна камера появляется через несколько секунд: пробуем ещё, а не сдаёмся до следующей блокировки."""
    S["nocam"] += 1; put("off")
    if S["nocam"] == 1: log(why + ", пробуем ещё")
    _pause(1.5 if S["nocam"] < 20 else 10.0)

def daemon():
    maybe_reexec()
    if not single_instance(): print("faceid: демон уже запущен"); return
    log("демон запущен, python", sys.executable)
    S = dict(eng=None, active=False, done=False, tries=0, empty=0, nocam=0, on=True)
    bus_reset()
    threading.Thread(target=watch, daemon=True).start(); threading.Thread(target=watch_layout, daemon=True).start()
    while True:
        try: _step(S)
        except Exception:
            log("ошибка в главном цикле:\n" + traceback.format_exc()); time.sleep(2)

def verify():
    """Разовая проверка для замка программ и разделов Настроек: пишет состояние в stdout. Код 0 - хозяин.
    Запускает служба hyper-applockd под отдельным пользователем, лица приходят через стандартный ввод (--stdin)."""
    global LOCKED, put
    put = lambda st, pr="": print(st, pr, flush=True)
    if "--stdin" in sys.argv:
        import base64; d = json.loads(sys.stdin.read()); cfg = {**fc.DEFAULTS, "strict": bool(d.get("strict", True))}; tpl = fc.unpack(base64.b64decode(d["faces"]))
    else:
        cfg = fc.load_cfg(); tpl = fc.load_templates() if cfg["enabled"] and has_password() else ()
    if not len(tpl) or not fc.has_camera(): put("off"); return 2
    LOCKED = True; S = {"eng": None}; put("scanning")
    for _ in range(3):
        r = scan_once(S, cfg, tpl)
        if r is True: put("ok"); return 0
        if r is None: put("off"); return 2
        if r is False: put("fail"); time.sleep(.9); put("scanning")
    put("off"); return 1

def doctor():
    """Диагностика: почему HyperID не появляется на экране блокировки."""
    def line(ok, t): print(("[ ok ] " if ok else "[FAIL] ") + t)
    py = VENV / "bin" / "python"
    line(py.exists(), f"venv {VENV}: " + ("есть" if py.exists() else "НЕТ (sudo hyper-faceid-setup)"))
    try: fc.import_mediapipe(); import cv2; line(True, "cv2 + mediapipe импортируются")
    except Exception as e: line(False, f"cv2/mediapipe не импортируются в этом python ({sys.executable}): {e!r}")
    c = fc.load_cfg(); line(c["enabled"], "HyperID включён в настройках"); line(fc.enrolled(), "лицо записано")
    line(fc.has_camera(), "есть /dev/video*"); line(has_password(), "у аккаунта есть пароль (без пароля HyperID выключен)")
    try: open(RUN / "daemon.lock", "a"); g = open(RUN / "daemon.lock", "w"); fcntl.flock(g, fcntl.LOCK_EX | fcntl.LOCK_NB); line(False, "демон НЕ запущен"); g.close()
    except OSError: line(True, "демон запущен")
    r = _run(["busctl", "--user", "call", "org.freedesktop.ScreenSaver", "/ScreenSaver", "org.freedesktop.ScreenSaver", "GetActive"])
    line(r is not None and r.returncode == 0, "kscreenlocker отвечает по D-Bus (GetActive): " + (r.stdout.strip() if r else "нет busctl"))
    for f in ("/usr/share/hyperos/lockscreen/LockScreen.qml", "/usr/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/LockScreen.qml",
              "/usr/share/plasma/look-and-feel/org.hyperos.shasta/contents/lockscreen/LockScreen.qml"):
        try: line("FidBus" in Path(f).read_text(), "экран блокировки с HyperID: " + f)
        except Exception: line(False, "нет файла " + f)
    line(Path("/usr/share/hyperos/lockscreen/FidBus.qml").exists(), "FidBus.qml на месте")
    line(any(Path(d).glob("Qt/labs/folderlistmodel") ) if (d := "/usr/lib/x86_64-linux-gnu/qt6/qml") else False, "модуль Qt.labs.folderlistmodel (qml6-module-qt-labs-folderlistmodel)")
    print("лог демона:", LOG)

def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "status"
    if cmd == "daemon": daemon()
    elif cmd == "verify": maybe_reexec(); sys.exit(verify())
    elif cmd == "enroll":
        if not has_password(): print(_T("Сначала задайте пароль учётной записи"), file=sys.stderr); sys.exit(2)
        import enroll; sys.exit(enroll.run())
    elif cmd == "doctor": doctor()
    elif cmd == "status":
        c = fc.load_cfg()
        print(json.dumps({"camera": fc.has_camera(), "enrolled": fc.enrolled(), "enabled": c["enabled"], "strict": c["strict"], "password": has_password()}))
    elif cmd == "remove": print(_T("Лицо удалено")) if fc.remove_templates() else sys.exit(1)
    elif cmd in ("enable", "disable"):
        c = fc.load_cfg(); c["enabled"] = cmd == "enable"; fc.save_cfg(c)
    else: print(__doc__); sys.exit(1)

if __name__ == "__main__": main()
