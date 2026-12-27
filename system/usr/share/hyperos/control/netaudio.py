"""Wi-Fi и звуковые устройства для Пункта управления. Все функции блокирующие: вызывать из фонового потока."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T
import json, re, subprocess

def run(*a, t=4):
    try: return subprocess.run(a, capture_output=True, text=True, timeout=t).stdout.strip()
    except Exception: return ""
def _split(l): return [x.replace("\\:", ":").replace("\\\\", "\\") for x in re.split(r"(?<!\\):", l)]

def saved():
    return {p[0] for p in map(_split, run("nmcli", "-t", "-f", "NAME,TYPE", "connection", "show").splitlines()) if len(p) >= 2 and p[1] == "802-11-wireless"}

def networks():
    """(список сетей, причина, почему он пуст). Одна сеть с нескольких точек доступа показывается один раз, с лучшим сигналом."""
    dev = [p for p in map(_split, run("nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device").splitlines()) if len(p) >= 3 and p[1] == "wifi"]
    if not dev: return [], _T("Адаптер Wi-Fi не найден")
    if run("nmcli", "radio", "wifi") != "enabled": return [], ""
    known = saved(); best = {}
    for p in map(_split, run("nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "no", t=6).splitlines()):
        if len(p) < 4 or not p[1]: continue
        n = {"ssid": p[1], "use": p[0] == "*", "sig": int(p[2] or 0), "sec": p[3] not in ("", "--"), "saved": p[1] in known}
        o = best.get(p[1])
        if o is None or (n["use"], n["sig"]) > (o["use"], o["sig"]): best[p[1]] = n
    return sorted(best.values(), key=lambda n: (not n["use"], not n["saved"], -n["sig"])), ""

def connect(ssid, pw):
    """'' = подключились, иначе понятная ошибка. Профиль с неверным паролем не остаётся."""
    try:
        have = ssid in saved()
        if have and not pw: a = ["nmcli", "--wait", "25", "connection", "up", "id", ssid]
        else:
            if have: subprocess.run(["nmcli", "connection", "delete", "id", ssid], capture_output=True, timeout=10)
            a = ["nmcli", "--wait", "25", "dev", "wifi", "connect", ssid] + (["password", pw] if pw else [])
        r = subprocess.run(a, capture_output=True, text=True, timeout=40)
        if r.returncode == 0: return ""
        err = r.stderr.strip() or r.stdout.strip()
        if "ecrets were required" in err or "password" in err.lower() or "psk" in err.lower():
            if pw: subprocess.run(["nmcli", "connection", "delete", "id", ssid], capture_output=True, timeout=10)
            return _T("Неверный пароль")
        if "No network with SSID" in err: return _T("Сеть пропала из виду")
        return _T("Не удалось подключиться")
    except Exception: return _T("Не удалось подключиться")

def disconnect():
    for p in map(_split, run("nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device").splitlines()):
        if len(p) >= 3 and p[1] == "wifi" and p[2] == "connected": run("nmcli", "device", "disconnect", p[0], t=10)

def _icon(x):
    s = (x.get("name", "") + " " + x.get("description", "") + " " + str(x.get("active_port", ""))).lower()
    if "bluez" in s or "headphone" in s or "headset" in s or "науш" in s: return "headphones"
    return "display" if "hdmi" in s or "displayport" in s else ""

def audio():
    """{'out': [...], 'in': [...]}: устройства вывода и микрофоны, текущее отмечено."""
    res = {}
    for kind, what, key in (("out", "sinks", "get-default-sink"), ("in", "sources", "get-default-source")):
        cur = run("pactl", key); lst = []
        try: data = json.loads(run("pactl", "-f", "json", "list", what) or "[]")
        except ValueError: data = []
        for x in data:
            n = x.get("name", "")
            if not n or n.endswith(".monitor") or n == "auto_null": continue
            lst.append({"id": n, "name": x.get("description") or n, "on": n == cur, "icon": _icon(x) or ("mic" if kind == "in" else "speaker")})
        res[kind] = lst
    return res

def set_audio(kind, name):
    """Сделать устройство основным и перевести на него то, что уже звучит (или пишет)."""
    run("pactl", "set-default-sink" if kind == "out" else "set-default-source", name)
    st, mv = ("sink-inputs", "move-sink-input") if kind == "out" else ("source-outputs", "move-source-output")
    for l in run("pactl", "list", "short", st).splitlines(): run("pactl", mv, l.split("\t")[0], name)
