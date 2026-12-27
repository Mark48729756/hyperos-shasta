"""Программы под замком. Для выбранной программы в ~/.local/share/applications кладётся её же ярлык, который сначала спрашивает лицо или пароль.
Это удобная часть замка: окно с паролем появляется сразу. Настоящий запрет держит служба hyper-applockd: она закрывает саму программу,
поэтому запуск мимо ярлыка (значок с рабочего стола, терминал) тоже спросит пароль. Свой ярлык пользователя сохраняется и потом возвращается."""
import lockclient
import re, shutil
from pathlib import Path
USER = Path.home() / ".local/share/applications"; KEEP = Path.home() / ".config/hyperos/applock"
DIRS = [Path("/usr/local/share/applications"), Path("/usr/share/applications"), Path("/var/lib/flatpak/exports/share/applications"), Path.home() / ".local/share/flatpak/exports/share/applications", Path("/var/lib/snapd/desktop/applications")]
MARK = "X-HyperOS-Lock=1"
def locked(app_id):
    f = USER / f"{app_id}.desktop"
    try: return MARK in f.read_text(errors="ignore")
    except OSError: return False
def lock(app_id):
    if "/" not in app_id: lockclient.call(cmd="set", app=app_id, on=True)
    if "/" in app_id or locked(app_id): return
    own = USER / f"{app_id}.desktop"; src = own if own.is_file() else next((d / f"{app_id}.desktop" for d in DIRS if (d / f"{app_id}.desktop").is_file()), None)
    if src is None: return
    if src == own: KEEP.mkdir(parents=True, exist_ok=True); shutil.copy2(own, KEEP / own.name)
    out = []
    for l in src.read_text(errors="ignore").splitlines():
        if l.startswith("Exec="): l = f"Exec=python3 /usr/share/hyperos/gate/hypergate.py {app_id} -- {l[5:]}"
        elif re.match(r"(DBusActivatable|X-HyperOS-Lock)=", l): continue
        out.append(l)
        if l.strip() == "[Desktop Entry]": out.append(MARK)
    USER.mkdir(parents=True, exist_ok=True); own.write_text("\n".join(out) + "\n")
def unlock(app_id):
    if (lockclient.call(cmd="set", app=app_id, on=False) or {"ok": True}).get("ok") is False: return
    if not locked(app_id): return
    own, old = USER / f"{app_id}.desktop", KEEP / f"{app_id}.desktop"
    if old.is_file(): shutil.move(str(old), str(own))
    else: own.unlink(missing_ok=True)
