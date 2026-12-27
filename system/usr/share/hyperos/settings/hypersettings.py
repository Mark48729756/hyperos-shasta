#!/usr/bin/env python3
"""Системные настройки HyperOS. `hypersettings.py [панель]`.
Никакого shell: все команды списком аргументов; привилегированные действия через pkexec."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T, install
from concurrent.futures import ThreadPoolExecutor
import hashlib, json, os, platform, pty, queue, re, select, shutil, subprocess, sys, threading, time
from pathlib import Path
from PyQt6.QtCore import QFileSystemWatcher, QLocale, QObject, QSettings, Qt, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication, QImage
from PyQt6.QtQml import QQmlApplicationEngine
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "faceid")); sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "gate"))
import brightness, livewall
from common import app_name, list_apps, Blur, SquircleIcons, is_dark, play_sound, setup_icons, wallpaper_path

SCALE_FILE = Path.home() / ".config/hyperos/scale.json"
NO_SCROLL = Path.home() / ".config/hyperos/no-autoscroll"

DOCK = Path.home() / ".config/hyperdock.json"
USER_WALLS = Path.home() / ".local/share/wallpapers"
LOCK_WALL = "/usr/share/wallpapers/HyperWave-Ember/contents/images/3840x2160.jpg"
def lock_rc():
    """Настройки службы блокировки: сначала системный файл, поверх него пользовательский."""
    d = {}
    for f in (Path("/etc/xdg/kscreenlockerrc"), Path.home() / ".config/kscreenlockerrc"):
        sec = ""
        try: lines = f.read_text().splitlines()
        except OSError: continue
        for l in lines:
            if l.startswith("["): sec = l
            elif sec == "[Daemon]" and "=" in l: k, v = l.split("=", 1); d[k.strip()] = v.strip()
    return d
IMG_EXT = {".jpg", ".jpeg", ".png", ".webp", ".bmp"}
def run(*a, t=3):
    try: return subprocess.run(a, capture_output=True, text=True, timeout=t).stdout.strip()
    except Exception: return ""
def fire(*a):
    try: subprocess.Popen(a, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception: pass

CACHE = Path.home() / ".cache/hyperos/settings.json"
def slow(default, ttl=4.0):
    """Чтение, которое запускает внешние программы. Интерфейс сразу получает последнее известное значение (в том числе с прошлого запуска),
    а свежее читается в фоне; если оно другое, меняется backend.rev и привязки обновляются. Раньше каждый раздел ждал программы по очереди."""
    def deco(fn):
        def wrap(self, *a): return self._cached(fn, a, default, ttl)
        wrap.__name__ = fn.__name__; wrap.__doc__ = fn.__doc__; return wrap
    return deco

SBIN = "/usr/local/sbin/"
class Backend(QObject):
    densityDone = pyqtSignal(float)
    darkChanged = pyqtSignal()
    def _theme(self, *_):
        d = is_dark()
        if d != self._dk: self._dk = d; self.darkChanged.emit()
    @pyqtProperty(bool, notify=darkChanged)
    def darkNow(self): return self._dk
    changed = pyqtSignal()
    secResult = pyqtSignal(str)
    passResult = pyqtSignal(bool, str)
    def __init__(self, pane):
        super().__init__(); self.pane = pane; self._wifi = []; self._wall = []
        self._dk = is_dark(); self._dw = QFileSystemWatcher([str(Path.home() / ".config")], self); self._dw.directoryChanged.connect(self._theme)
        self.densityDone.connect(lambda v: self.setDock("density", v))
        self._rev = 0; self._c = {}; self._busy = set(); self._pool = ThreadPoolExecutor(6); self._dirty = False
        try: self._c = {k: (v, 0.0) for k, v in json.loads(CACHE.read_text()).items()}
        except Exception: pass
        self._loaded.connect(self._bump); self._lkDone.connect(self._lockDone); self._lkRev = 0; self._lkJob = 0; self._lkBusy = False
        self._lk = QSettings(str(Path.home() / ".config/hyperos/lock.ini"), QSettings.Format.IniFormat)
        self._jobDone.connect(self._on_job); self._picked.connect(self._on_picked); self._jobStep.connect(self._on_step); self._job = {}; self._stop = False
        if self._lk.value("lock/same", "0") == "1" and self._lk.value("lock/wall") != wallpaper_path(): self._lockApply(wall=wallpaper_path(), video=livewall.video_of(wallpaper_path()))
        for sig in (self.secResult, self.wifiResult, self.btResult, self.btChanged): sig.connect(self._expire)
    _loaded = pyqtSignal()
    revChanged = pyqtSignal()
    @pyqtProperty(int, notify=revChanged)
    def rev(self): return self._rev
    def _bump(self): self._rev += 1; self.revChanged.emit()
    def _expire(self, *_): self._c = {k: (v, 0.0) for k, (v, _t) in self._c.items()}; self._rev += 1; self.revChanged.emit()
    def _cached(self, fn, a, default, ttl):
        if threading.current_thread() is not threading.main_thread(): return fn(self, *a)
        key = fn.__name__ + (json.dumps(a) if a else ""); v, t = self._c.get(key, (None, 0.0)); known = key in self._c
        if key not in self._busy and time.monotonic() - t > ttl:
            self._busy.add(key)
            def work():
                try: new = fn(self, *a)
                except Exception: new = v if known else default
                old = self._c.get(key, (None, 0.0))[0]; self._c[key] = (new, time.monotonic()); self._busy.discard(key)
                if new != old or not known: self._loaded.emit(); self._save()
            self._pool.submit(work)
        return v if known else default
    def _save(self):
        try:
            CACHE.parent.mkdir(parents=True, exist_ok=True); tmp = CACHE.with_suffix(f".{threading.get_ident()}")
            tmp.write_text(json.dumps({k: v for k, (v, _t) in list(self._c.items())}, ensure_ascii=False)); tmp.replace(CACHE)
        except Exception: pass
    @pyqtProperty(str, constant=True)
    def startPane(self): return self.pane
    @pyqtProperty(str, constant=True)
    def wallpaper(self): return wallpaper_path()
    # --- Wi-Fi
    @pyqtSlot(result=bool)
    @slow(False)
    def wifiOn(self): return run("nmcli", "radio", "wifi") == "enabled"
    @pyqtSlot(bool)
    def setWifi(self, on): fire("nmcli", "radio", "wifi", "on" if on else "off")
    @pyqtSlot(result="QVariantList")
    @slow([])
    def wifiList(self):
        out = []
        for l in run("nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", t=6).splitlines():
            p = re.split(r"(?<!\\):", l)
            if len(p) >= 4 and p[1]: out.append({"use": p[0] == "*", "ssid": p[1].replace("\\:", ":"), "sig": int(p[2] or 0), "sec": p[3]})
        return out
    wifiResult = pyqtSignal(str)
    @pyqtSlot(result=str)
    @slow("")
    def wifiStatus(self):
        """Пустая строка = всё в порядке, иначе понятная причина, почему списка сетей нет."""
        devs = [l.split(":") for l in run("nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device").splitlines()]
        wifi = [d for d in devs if len(d) >= 3 and d[1] == "wifi"]
        if not run("nmcli", "-t", "general", "status"): return _T("NetworkManager не запущен: sudo systemctl enable --now NetworkManager")
        if not wifi:
            return _T("Wi-Fi адаптер не найден. В виртуальной машине Wi-Fi хоста не виден (интернет идёт через виртуальный сетевой адаптер).")
        if "unavailable" in wifi[0][2]:
            return _T("Wi-Fi выключен или заблокирован (rfkill list; sudo rfkill unblock wifi)")
        return ""
    @pyqtSlot()
    def wifiRescan(self): fire("nmcli", "dev", "wifi", "rescan")
    def _saved(self, ssid):
        for l in run("nmcli", "-t", "-f", "NAME,TYPE", "connection", "show").splitlines():
            p = re.split(r"(?<!\\):", l)
            if len(p) >= 2 and p[1] == "802-11-wireless" and p[0].replace("\\:", ":") == ssid: return True
        return False
    @pyqtSlot(str, result=bool)
    @slow(False)
    def wifiSaved(self, ssid): return self._saved(ssid)
    @pyqtSlot(str, str)
    def wifiConnect(self, ssid, pw):
        """Подключение в фоне; результат приходит сигналом wifiResult. Сохранённая сеть подключается без пароля;
        если пароль введён заново, старый профиль заменяется (иначе nmcli молча берёт прежний неверный пароль)."""
        def work():
            try:
                if not pw and self._saved(ssid):
                    a = ["nmcli", "--wait", "25", "connection", "up", "id", ssid]
                else:
                    if pw and self._saved(ssid): subprocess.run(["nmcli", "connection", "delete", "id", ssid], capture_output=True, timeout=10)
                    a = ["nmcli", "--wait", "25", "dev", "wifi", "connect", ssid] + (["password", pw] if pw else [])
                r = subprocess.run(a, capture_output=True, text=True, timeout=40)
                if r.returncode == 0: self.wifiResult.emit("ok"); return
                err = (r.stderr.strip() or r.stdout.strip() or _T("ошибка подключения"))
                if "Secrets were required" in err or "password" in err.lower():
                    subprocess.run(["nmcli", "connection", "delete", "id", ssid], capture_output=True, timeout=10)
                    err = _T("Неверный пароль или сеть не приняла подключение")
                self.wifiResult.emit(err)
            except Exception as e: self.wifiResult.emit(str(e))
        threading.Thread(target=work, daemon=True).start()
    @pyqtSlot(str, str)
    def wifiConnectHidden(self, ssid, pw):
        """Скрытая сеть (SSID не виден в списке): имя и пароль вводятся вручную."""
        ssid = ssid.strip()
        if not ssid: self.wifiResult.emit(_T("Введите имя сети")); return
        def work():
            try:
                if self._saved(ssid): subprocess.run(["nmcli", "connection", "delete", "id", ssid], capture_output=True, timeout=10)
                a = ["nmcli", "--wait", "25", "dev", "wifi", "connect", ssid, "hidden", "yes"] + (["password", pw] if pw else [])
                r = subprocess.run(a, capture_output=True, text=True, timeout=40)
                if r.returncode == 0: self.wifiResult.emit("ok"); return
                err = r.stderr.strip() or r.stdout.strip() or _T("ошибка подключения")
                if "Secrets were required" in err or "password" in err.lower():
                    subprocess.run(["nmcli", "connection", "delete", "id", ssid], capture_output=True, timeout=10); err = _T("Неверный пароль или сеть не приняла подключение")
                self.wifiResult.emit(err)
            except Exception as e: self.wifiResult.emit(str(e))
        threading.Thread(target=work, daemon=True).start()
    @pyqtSlot(str)
    def wifiForget(self, ssid):
        def work():
            subprocess.run(["nmcli", "connection", "delete", "id", ssid], capture_output=True, timeout=10); self.wifiResult.emit(_T("Сеть забыта"))
        threading.Thread(target=work, daemon=True).start()
    @pyqtSlot()
    def wifiDisconnect(self):
        def work():
            dev = [l.split(":")[0] for l in run("nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device").splitlines() if ":wifi:connected" in l]
            if dev: subprocess.run(["nmcli", "device", "disconnect", dev[0]], capture_output=True, timeout=10)
            self.wifiResult.emit(_T("Отключено"))
        threading.Thread(target=work, daemon=True).start()
    # --- Bluetooth
    btResult = pyqtSignal(str)
    btChanged = pyqtSignal()
    @pyqtSlot(result=bool)
    @slow(False)
    def btOn(self): return "Powered: yes" in run("bluetoothctl", "show")
    @pyqtSlot(bool)
    def setBt(self, on):
        if on: fire("rfkill", "unblock", "bluetooth")
        fire("bluetoothctl", "power", "on" if on else "off")
    @pyqtSlot(result=str)
    @slow("")
    def btStatus(self):
        """Пустая строка = всё в порядке, иначе понятная причина."""
        if not run("bluetoothctl", "list"): return _T("Bluetooth-адаптер не найден (в виртуальной машине его обычно нет). Если он есть: sudo systemctl enable --now bluetooth; sudo rfkill unblock bluetooth")
        return ""
    def _btinfo(self, mac):
        info = run("bluetoothctl", "info", mac)
        g = lambda k: (k + ": yes") in info
        return g("Paired"), g("Connected")
    @pyqtSlot(result="QVariantList")
    @slow([])
    def btDevices(self):
        """Все известные адаптеру устройства: сопряжённые (paired) и найденные рядом. Подключённые идут первыми."""
        out = []
        for l in run("bluetoothctl", "devices").splitlines():
            p = l.split()
            if len(p) < 3 or p[0] != "Device": continue
            mac = p[1]; name = " ".join(p[2:]); paired, conn = self._btinfo(mac)
            if name.replace("-", ":") == mac and not paired: continue
            out.append({"mac": mac, "name": name, "paired": paired, "connected": conn})
        out.sort(key=lambda d: (not d["connected"], not d["paired"], d["name"].lower()))
        return out
    def _bt(self, *args, t=30):
        r = subprocess.run(["bluetoothctl", "--agent", "NoInputNoOutput", *args], capture_output=True, text=True, timeout=t)
        out = r.stdout + r.stderr
        return r.returncode == 0 and "Failed" not in out, out
    @pyqtSlot()
    def btScan(self):
        """Поиск устройств рядом (8 секунд), затем список обновляется."""
        def work():
            try: subprocess.run(["bluetoothctl", "--timeout", "8", "scan", "on"], capture_output=True, timeout=20)
            except Exception: pass
            self.btChanged.emit(); self.btResult.emit(_T("Поиск завершён"))
        threading.Thread(target=work, daemon=True).start()
    btPrompt = pyqtSignal(str, str, str)
    btPromptClose = pyqtSignal()
    _btq = None
    @pyqtSlot(str)
    def btAnswer(self, text):
        """Ответ на запрос: PIN/passkey, либо yes/no для подтверждения. Пустая строка = отмена."""
        if self._btq is not None: self._btq.put(text)
    def _pairInteractive(self, mac, name):
        """bluetoothctl в pty с агентом KeyboardDisplay. Возвращает (успех, текст ошибки)."""
        ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]|\r")
        master, slave = pty.openpty()
        proc = subprocess.Popen(["bluetoothctl"], stdin=slave, stdout=slave, stderr=slave, close_fds=True, start_new_session=True)
        os.close(slave)
        def send(t): os.write(master, (t + "\n").encode())
        self._btq = queue.Queue()
        buf = ""; ok = False; err = _T("Не удалось сопрячь. Переведите устройство в режим сопряжения и попробуйте снова."); end = time.time() + 120
        try:
            for c in ("agent KeyboardDisplay", "default-agent", "pair " + mac): send(c); time.sleep(0.3)
            while time.time() < end and proc.poll() is None:
                if not select.select([master], [], [], 0.4)[0]: continue
                try: buf += ANSI.sub("", os.read(master, 4096).decode("utf-8", "replace"))
                except OSError: break
                while "\n" in buf or re.search(r"(PIN code|passkey|\(yes/no\)|\(yes/no/paired/bonded\)):\s*$", buf, re.I):
                    if "\n" in buf: line, buf = buf.split("\n", 1)
                    else: line, buf = buf, ""
                    line = line.strip()
                    if not line: continue
                    m = re.search(r"Confirm passkey (\d+)", line)
                    if m:
                        self.btPrompt.emit("confirm", name, m.group(1)); a = self._waitAnswer(end); send("yes" if a.lower() == "yes" else "no"); continue
                    if re.search(r"(Request PIN code|Enter PIN code)", line, re.I):
                        self.btPrompt.emit("pin", name, ""); a = self._waitAnswer(end)
                        if a == "": send("no"); err = _T("Отменено"); break
                        send(a); continue
                    if re.search(r"(Request passkey|Enter passkey)", line, re.I):
                        self.btPrompt.emit("passkey", name, ""); a = self._waitAnswer(end)
                        if a == "": send("no"); err = _T("Отменено"); break
                        send(a); continue
                    m = re.search(r"(?:PIN code|Passkey):\s*(\d{4,8})", line)
                    if m: self.btPrompt.emit("display", name, m.group(1)); continue
                    if re.search(r"(Authorize service|Request authorization)", line, re.I): send("yes"); continue
                    if "Pairing successful" in line: ok = True; break
                    if "Failed to pair" in line:
                        err = _T("Неверный PIN-код или устройство отклонило сопряжение") if "Authentication" in line else (_T("Устройство не отвечает") if "Timeout" in line or "NotReady" in line or "Page" in line else err)
                        if "AlreadyExists" in line: ok = True
                        break
                else:
                    continue
                break
        finally:
            self.btPromptClose.emit()
            try: send("quit")
            except Exception: pass
            try: proc.wait(timeout=2)
            except Exception: proc.kill()
            try: os.close(master)
            except Exception: pass
            self._btq = None
        return ok, err
    def _waitAnswer(self, end):
        try: return self._btq.get(timeout=max(1, end - time.time()))
        except Exception: return ""
    @pyqtSlot(str)
    def btConnect(self, mac):
        """Подключение; если устройство ещё не сопряжено, сначала сопрягаем (с запросом PIN-кода) и доверяем ему."""
        def work():
            try:
                paired, _ = self._btinfo(mac)
                if not paired:
                    self.btResult.emit(_T("Сопряжение…"))
                    name = next((d["name"] for d in self.btDevices() if d["mac"] == mac), mac)
                    ok, err = self._pairInteractive(mac, name)
                    if not ok:
                        self.btResult.emit(err); self.btChanged.emit(); return
                    self._bt("trust", mac, t=10)
                ok, out = self._bt("connect", mac)
                self.btResult.emit(_T("Подключено") if ok else _T("Не удалось подключиться. Проверьте, что устройство включено и рядом."))
            except Exception as e: self.btResult.emit(str(e))
            self.btChanged.emit()
        threading.Thread(target=work, daemon=True).start()
    @pyqtSlot(str)
    def btDisconnect(self, mac):
        def work():
            self._bt("disconnect", mac, t=15); self.btResult.emit(_T("Отключено")); self.btChanged.emit()
        threading.Thread(target=work, daemon=True).start()
    @pyqtSlot(str)
    def btForget(self, mac):
        def work():
            self._bt("remove", mac, t=15); self.btResult.emit(_T("Устройство удалено")); self.btChanged.emit()
        threading.Thread(target=work, daemon=True).start()
    @pyqtSlot(result=float)
    @slow(0.5)
    def volume(self):
        try: return min(1.0, float(run("wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@").split()[1]))
        except Exception: return 0.5
    @pyqtSlot(float)
    def setVolume(self, v): fire("wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", f"{max(0, min(1, v)):.2f}"); play_sound("volume", 0.25)
    @pyqtSlot(result=float)
    @slow(0.7)
    def brightness(self):
        try: return brightness.get()
        except Exception: return 0.7
    @pyqtSlot(float)
    def setBrightness(self, v): import threading; threading.Thread(target=brightness.set, args=(v,), daemon=True).start()
    @pyqtSlot(result=str)
    @slow(_T("Читаю…"))
    def displays(self): return re.sub(r"\x1b\[[0-9;]*m", "", run("kscreen-doctor", "-o")) or _T("Информация о дисплеях недоступна")
    @pyqtSlot(str)
    def openDisplayTool(self, _=""): fire("kcmshell6", "kcm_kscreen")
    @pyqtSlot(result=str)
    @slow("flag")
    def layoutIndicator(self):
        return "flag" if run("kreadconfig6", "--file", "kxkbrc", "--group", "Layout", "--key", "ShowFlag") == "true" else "text"
    @pyqtSlot(result=bool)
    def wheelDrag(self): return not NO_SCROLL.exists()
    @pyqtSlot(bool)
    def setWheelDrag(self, on):
        if on: NO_SCROLL.unlink(missing_ok=True)
        else: NO_SCROLL.parent.mkdir(parents=True, exist_ok=True); NO_SCROLL.touch()
    @pyqtSlot(str)
    def setLayoutIndicator(self, mode):
        flag = mode == "flag"
        for key, val in (("ShowFlag", flag), ("ShowLabel", not flag)):
            run("kwriteconfig6", "--file", "kxkbrc", "--group", "Layout", "--key", key, "true" if val else "false")
        js = ("var ps=panels();for(var i=0;i<ps.length;i++){var ws=ps[i].widgets();for(var j=0;j<ws.length;j++){"
              "if(ws[j].type=='org.kde.plasma.keyboardlayout'){ws[j].currentConfigGroup=['General'];ws[j].writeConfig('displayStyle',%d);}}}" % (1 if flag else 0))
        fire("qdbus6", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell.evaluateScript", js)
        fire("qdbus6", "org.kde.keyboard", "/Layouts", "org.kde.KeyboardLayouts.setLayout", "0")
    @pyqtSlot(result=bool)
    def isDark(self): return is_dark()
    @pyqtSlot(bool)
    def setDark(self, d): fire("hyper-appearance", "dark" if d else "light")
    @pyqtSlot(result=str)
    def windowStyle(self):
        try: v = (Path.home() / ".config/hyperos/windowstyle").read_text().strip()
        except Exception: v = "traffic"
        return v if v in ("breeze", "traffic") else "traffic"
    @pyqtSlot(str)
    def setWindowStyle(self, v):
        if v in ("breeze", "traffic"): fire("hyper-window-style", v)
    @pyqtSlot(result="QVariantList")
    @slow([])
    def fonts(self):
        """Семейства шрифтов, установленные в системе."""
        fams = sorted({f for l in run("fc-list", ":lang=ru", "family", t=5).splitlines() if (f := l.split(",")[0].strip()) and not f.startswith("HyperClock")})
        return fams or ["Inter"]
    @pyqtSlot(result=str)
    @slow("Inter")
    def currentFont(self):
        v = run("kreadconfig6", "--file", "kdeglobals", "--group", "General", "--key", "font")
        fam = v.split(",")[0].strip() if v else ""
        return fam or "Inter"
    @pyqtSlot(str)
    def setFont(self, fam): fire("hyper-setfont", fam)
    @pyqtSlot(result="QVariantList")
    def wallpapers(self):
        """Живые обои пользователя, его картинки, встроенные картинки."""
        out = [{**x, "dir": "", "own": True} for x in livewall.items()]
        for root in (USER_WALLS, Path("/usr/share/wallpapers")):
            if not root.is_dir(): continue
            for d in sorted(root.glob("*")):
                if d.is_dir():
                    for f in sorted((d / "contents/images").glob("*")): out.append({"name": d.name.replace("HyperWave-", ""), "path": str(f), "dir": str(d), "live": "", "own": False}); break
                elif d.suffix.lower() in IMG_EXT:
                    out.append({"name": d.stem, "path": str(d), "dir": "", "live": "", "own": root == USER_WALLS})
        return out
    @pyqtSlot(result=str)
    def currentWallpaper(self): return wallpaper_path()
    wallsChanged = pyqtSignal(); wallReady = pyqtSignal("QVariantMap"); wallMsg = pyqtSignal(str); jobChanged = pyqtSignal()
    _jobDone = pyqtSignal(object); _jobStep = pyqtSignal(float); _picked = pyqtSignal(str, str)
    @pyqtSlot(str, str, str)
    def applyWall(self, path, live, where):
        """where: desktop, lock или both."""
        if where in ("desktop", "both"):
            def work():
                try: ok = livewall.set_desktop(path, live)
                except Exception: ok = False
                self.wallMsg.emit("" if ok else _T("Не удалось поменять обои"))
            threading.Thread(target=work, daemon=True).start()
        self._lk.setValue("lock/same", "1" if where == "both" else "0")
        if where in ("lock", "both"): self._lockApply(wall=path, video=live)
        self._lkRev += 1; self.lockChanged.emit()
    @pyqtSlot(str, str, result=bool)
    def removeWall(self, path, live):
        """Свои обои уходят в Корзину. Те, что сейчас стоят, не удаляем."""
        p = Path(live).parent if live else Path(path)
        if p.parent not in (livewall.DIR, USER_WALLS): return False
        if path in (wallpaper_path(), str(self._lk.value("lock/wall", ""))): self.wallMsg.emit(_T("Эти обои сейчас стоят. Сначала выберите другие.")); return False
        ok = subprocess.run(["gio", "trash", str(p)], capture_output=True, timeout=30).returncode == 0
        self.wallMsg.emit("" if ok else _T("Не удалось удалить")); self.wallsChanged.emit(); return ok
    @pyqtSlot()
    def addWall(self): self._pick("wall", _T("Картинка или видео для обоев"), [[_T("Картинки и видео"), ["image/jpeg", "image/png", "image/webp", "image/bmp", "image/gif", "video/*"]], [_T("Видео"), ["image/gif", "video/*"]], [_T("Картинки"), ["image/*"]]], "PICTURES")
    def _pick(self, what, title, filters, folder):
        """Файл выбирают в нашем Проводнике, окно Настроек при этом не замирает."""
        if self._job.get("pick"): return
        self._job["pick"] = True
        def work():
            d = run("xdg-user-dir", folder); q = {"mode": "open", "title": title, "folder": d if d and Path(d).is_dir() else "", "filters": [{"name": n, "rules": [[1, m] for m in l]} for n, l in filters]}
            try: r = json.loads(subprocess.run([sys.executable, str(Path(__file__).resolve().parent.parent / "apps/finder/hyperfinder.py"), "--pick"], input=json.dumps(q), capture_output=True, text=True, timeout=1800).stdout or "[]")
            except Exception: r = []
            self._picked.emit(what, r[0] if r else "")
        threading.Thread(target=work, daemon=True).start()
    def _on_picked(self, what, p):
        self._job.pop("pick", None)
        if not p: return
        if what == "avatar": self.setAvatar(p)
        else: self.takeWall(p)
    @pyqtSlot(str)
    def takeWall(self, p):
        """Готовит выбранный файл: картинку копирует к обоям, из видео делает лёгкую петлю. Потом спрашивает, куда поставить."""
        p = Path(p)
        if p.suffix.lower() in livewall.EXT:
            if self._job.get("on"): return
            self._job.update(on=True, p=0.0, name=p.name); self._stop = False; self.jobChanged.emit()
            def work():
                try: r = livewall.add(p, self._jobStep.emit, lambda: self._stop)
                except livewall.Bad: r = _T("Это видео не открывается. Попробуйте другой файл.")
                except Exception as e: r = str(e)
                self._jobDone.emit(r)
            threading.Thread(target=work, daemon=True).start(); return
        if p.suffix.lower() not in IMG_EXT or QImage(str(p)).isNull(): self.wallMsg.emit(_T("Не удалось открыть картинку.")); return
        if not str(p).startswith(("/usr/share/wallpapers/", str(USER_WALLS) + "/")):
            USER_WALLS.mkdir(parents=True, exist_ok=True); dst = USER_WALLS / p.name
            if dst.exists() and not (dst.stat().st_size == p.stat().st_size and dst.read_bytes() == p.read_bytes()): dst = USER_WALLS / f"{p.stem}-{int(time.time())}{p.suffix}"
            if not dst.exists(): shutil.copy2(p, dst)
            p = dst; self.wallsChanged.emit()
        self.wallReady.emit({"name": p.stem, "path": str(p), "live": "", "own": True})
    def _on_step(self, p):
        if self._job.get("on") and p - self._job["p"] > .01: self._job["p"] = p; self.jobChanged.emit()
    def _on_job(self, r):
        self._job["on"] = False; self.jobChanged.emit()
        if isinstance(r, dict): self.wallsChanged.emit(); self.wallReady.emit({**r, "own": True})
        elif r: self.wallMsg.emit(r)
    @pyqtProperty("QVariantMap", notify=jobChanged)
    def wallJob(self): return {"on": bool(self._job.get("on")), "p": self._job.get("p", 0), "name": self._job.get("name", "")}
    @pyqtSlot()
    def cancelJob(self): self._stop = True
    @pyqtProperty(str, constant=True)
    def startFile(self): return sys.argv[2] if len(sys.argv) > 2 and Path(sys.argv[2]).is_file() else ""
    LOCK_DIR = Path(__file__).resolve().parent.parent / "lockscreen"
    lockChanged = pyqtSignal()
    @pyqtProperty(int, notify=lockChanged)
    def lockRev(self): return self._lkRev
    @pyqtProperty(str, constant=True)
    def lang(self): return QLocale().name()[:2]
    @pyqtSlot(result="QVariantMap")
    def lockInfo(self):
        g = lambda k, d: self._lk.value("lock/" + k, d)
        rc = lock_rc(); auto = rc.get("Autolock", "true") == "true"; t = rc.get("Timeout", "10")
        return {"type": self._clock()[0], "glass": self._clock()[1], "wall": g("wall", LOCK_WALL), "video": g("video", ""), "front": g("front", ""), "crop": g("crop", ""), "dy": float(g("dy", 0) or 0), "same": g("same", "0") == "1", "want": g("want", "1") == "1", "state": "busy" if self._lkBusy else g("state", "apart"),
                "idle": int(t) if auto and t.isdigit() else 0, "resume": rc.get("LockOnResume", "true") == "true"}
    CLOCKS = ("helv", "round", "space", "book", "neon", "two")
    def _clock(self):
        old = str(self._lk.value("lock/style", "") or ""); g = str(self._lk.value("lock/glass", "") or "")
        t = str(self._lk.value("lock/type", "") or ""); return t if t in self.CLOCKS else "two" if old == "stack" else "helv", g != "0" if g else old not in ("bold", "thin")
    @pyqtSlot(str, str)
    def setLock(self, k, v):
        if k in ("idle", "resume"):
            w = lambda key, val: run("kwriteconfig6", "--file", "kscreenlockerrc", "--group", "Daemon", "--key", key, val)
            if k == "resume": w("LockOnResume", "true" if v == "1" else "false")
            else:
                w("Autolock", "false" if v == "0" else "true")
                if v != "0": w("Timeout", v)
            fire("qdbus6", "org.kde.screensaver", "/ScreenSaver", "org.kde.screensaver.configure"); self._lkRev += 1; self.lockChanged.emit()
        elif k == "type" and v in self.CLOCKS: self._lockApply(type=v)
        elif k == "glass": self._lk.setValue("lock/glass", v); self._lk.sync(); self._lkRev += 1; self.lockChanged.emit()
        elif k == "want": self._lk.setValue("lock/want", v); self._lockApply()
    def _lockApply(self, **kw):
        """Сохраняет выбор и в фоне решает, можно ли включить эффект глубины. Передний план каждой картинки вырезается один раз."""
        for k, v in kw.items(): self._lk.setValue("lock/" + k, v)
        if "wall" in kw: self._lk.setValue("lock/front", ""); self._lk.setValue("lock/crop", ""); self._lk.setValue("lock/dy", 0)
        self._lk.sync(); self._lkJob += 1; job = self._lkJob; self._lkBusy = True; self._lkRev += 1; self.lockChanged.emit()
        wall, style, want, live = self._lk.value("lock/wall", LOCK_WALL), self._clock()[0], self._lk.value("lock/want", "1") == "1", bool(self._lk.value("lock/video", ""))
        def work():
            front, crop, dy, state = "", "", 0, "none"
            if live: state = "live"
            elif want:
                try: front, crop, dy, state = self._depth(wall, style)
                except Exception: pass
            self._lkDone.emit(job, front, crop, dy, state)
        threading.Thread(target=work, daemon=True).start()
    _lkDone = pyqtSignal(int, str, str, float, str)
    def _lockDone(self, job, front, crop, dy, state):
        if job != self._lkJob: return
        self._lkBusy = False
        for k, v in (("front", front), ("crop", crop), ("dy", dy), ("state", state)): self._lk.setValue("lock/" + k, v)
        self._lk.sync(); self._lkRev += 1; self.lockChanged.emit()
        threading.Thread(target=lambda: __import__("lockclient").call(cmd="look"), daemon=True).start()
    def _depth(self, wall, style):
        p = Path(wall); ready = self.LOCK_DIR / "depth" / (p.parents[2].name + ".png") if len(p.parents) > 2 else Path()
        def tool(*a): return json.loads(subprocess.run([str(self.FID_PY) if self.FID_PY.exists() else "python3", str(self.LOCK_DIR / "lockdepth.py"), *a], capture_output=True, text=True, timeout=90).stdout)
        crop = ""
        if str(p).startswith("/usr/share/wallpapers/") and ready.is_file(): png = ready
        else:
            st = p.stat(); d = Path.home() / ".cache/hyperos/lock"; d.mkdir(parents=True, exist_ok=True); png = d / (hashlib.sha1(f"2|{p}|{st.st_mtime_ns}|{st.st_size}".encode()).hexdigest()[:20] + ".png"); jpg = png.with_suffix(".jpg")
            if not png.is_file():
                tmp = d / f"tmp{os.getpid()}-{threading.get_ident()}"; r = tool("cut", str(p), f"{tmp}.png", f"{tmp}.jpg")
                if not r["ok"]: return "", "", 0, "split"
                if Path(f"{tmp}.jpg").is_file(): Path(f"{tmp}.jpg").replace(jpg)
                Path(f"{tmp}.png").replace(png)
                for old in sorted(d.glob("*.png"), key=lambda f: f.stat().st_mtime)[:-6]: old.unlink(missing_ok=True); old.with_suffix(".jpg").unlink(missing_ok=True)
            if jpg.is_file(): crop = str(jpg)
        r = tool("fit", str(png), style)
        if not r["ok"]: return "", crop, 0, r["why"] if r["why"] == "cover" else "none"
        return (str(png), crop, float(r["dy"]), "on") if r["why"] == "" else ("", crop, 0, "apart")
    ICON = Path("/var/lib/AccountsService/icons")
    @pyqtProperty(str, notify=lockChanged)
    def avatar(self):
        for f in (self.ICON / self.userName(), Path.home() / ".face.icon"):
            if f.is_file(): return f"file://{f}?{f.stat().st_mtime_ns}"
        return ""
    @pyqtSlot(result=str)
    def fullName(self):
        import pwd; return pwd.getpwuid(os.getuid()).pw_gecos.split(",")[0].strip() or self.userName()
    @pyqtSlot(result="QVariantList")
    def avatars(self): return [str(p) for d in (Path(__file__).resolve().parent.parent / "avatars", Path("/usr/share/plasma/avatars/photos")) for p in sorted((q for q in d.glob("*") if q.suffix in (".svg", ".png")), key=lambda q: (q.stem != "person", q.stem))]
    @pyqtSlot()
    def pickAvatar(self): self._pick("avatar", _T("Картинка учётной записи"), [[_T("Картинки"), ["image/*"]]], "PICTURES")
    @pyqtSlot(str)
    def setAvatar(self, path):
        im = QImage(path)
        if im.isNull(): self.secResult.emit(_T("Не удалось открыть картинку.")); return
        n = min(im.width(), im.height()); im = im.copy((im.width() - n) // 2, (im.height() - n) // 3 if im.height() > n else 0, n, n).scaled(512, 512, transformMode=Qt.TransformationMode.SmoothTransformation)
        out = Path.home() / ".face"; tmp = out.with_suffix(".tmp"); im.save(str(tmp), "PNG"); tmp.replace(out); shutil.copyfile(out, Path.home() / ".face.icon"); self._account("SetIconFile", str(out))
    @pyqtSlot(str)
    def setFullName(self, n):
        n = re.sub(r"[:,\n]", " ", n).strip()[:60]
        if n: self._account("SetRealName", n)
    def _account(self, method, value):
        def work():
            r = subprocess.run(["busctl", "call", "org.freedesktop.Accounts", f"/org/freedesktop/Accounts/User{os.getuid()}", "org.freedesktop.Accounts.User", method, "s", value], capture_output=True, text=True, timeout=60)
            if r.returncode: self.secResult.emit(_T("Не удалось сохранить"))
            self._lkRev += 1; self.lockChanged.emit()
        threading.Thread(target=work, daemon=True).start()
    LANGS = {"ru": ("ru_RU.UTF-8", "ru"), "uk": ("uk_UA.UTF-8", "uk"), "en": ("en_US.UTF-8", "en_US"), "kk": ("kk_KZ.UTF-8", "kk:ru")}
    @pyqtSlot(result=str)
    def curLang(self):
        v = run("kreadconfig6", "--file", "plasma-localerc", "--group", "Formats", "--key", "LANG")[:2]; return v if v in self.LANGS else QLocale().name()[:2]
    @pyqtSlot(str)
    def setLang(self, code):
        if code not in self.LANGS: return
        loc, lst = self.LANGS[code]
        run("kwriteconfig6", "--file", "plasma-localerc", "--group", "Formats", "--key", "LANG", loc); run("kwriteconfig6", "--file", "plasma-localerc", "--group", "Translations", "--key", "LANGUAGE", lst)
        self._priv("hyper-lang", loc, ok=_T("Язык сменится после повторного входа в систему"))
    @pyqtSlot(result="QVariantMap")
    @slow({"live": False, "entries": [], "menu": True, "timeout": 5, "default": "", "other": False})
    def bootInfo(self):
        try: return json.loads(run(SBIN + "hyper-boot", "get"))
        except Exception: return {"live": True, "entries": [], "menu": True, "timeout": 5, "default": "", "other": False}
    @pyqtSlot(bool, int, str, bool)
    def setBoot(self, menu, timeout, default, other): self._priv("hyper-boot", "set", "1" if menu else "0", str(timeout), default or "0", "1" if other else "0", ok=_T("Меню загрузки изменено"))
    gateChanged = pyqtSignal()
    @pyqtProperty(bool, notify=gateChanged)
    def gateOpen(self): return not self.hasPassword() or time.monotonic() < self._gate_till
    _gate_till = 0.0
    @pyqtSlot()
    def gatePassed(self): self._gate_till = time.monotonic() + 300; self.gateChanged.emit()
    @pyqtSlot(result="QVariantList")
    def lockApps(self):
        import applock; return [{"id": a["id"], "name": a["name"], "icon": a["icon"], "on": applock.locked(a["id"])} for a in sorted(list_apps(), key=lambda a: a["name"].lower()) if a["id"] not in ("hypersettings", "hyperos-install")]
    @pyqtSlot(str, bool)
    def setAppLock(self, app_id, on):
        import applock; (applock.lock if on else applock.unlock)(app_id)
    @pyqtSlot()
    def lockNow(self): fire("loginctl", "lock-session")
    @pyqtSlot()
    def openWallpaperFolder(self): USER_WALLS.mkdir(parents=True, exist_ok=True); fire("xdg-open", str(USER_WALLS))
    @pyqtSlot(result="QVariantMap")
    def dock(self):
        d = {"autohide": False, "smartHide": False, "magnification": True, "size": 80, "magStrength": 0.7, "speed": 1.0, "showRunning": True,
             "iconStyle": "auto", "iconTint": "#0a84ff", "iconOverrides": {}, "autoSize": True, "wobbly": True, "glass": 2, "density": 0.5}
        try: d.update(json.loads(DOCK.read_text()))
        except Exception: pass
        return d
    @pyqtSlot(float)
    def setGlassDensity(self, v):
        """Ползунок «Жидкое стекло». Пишет фоновый поток и всегда только последнее значение: окно не ждёт, KWin не завален командами."""
        self._dens = round(max(0.0, min(1.0, v)), 3)
        if getattr(self, "_densbusy", False): return
        self._densbusy = True
        def work():
            done = None
            while done != self._dens:
                done = self._dens
                run("kwriteconfig6", "--file", "kwinrc", "--group", "Effect-hyperdockglass", "--key", "Density", str(done))
                run("qdbus6", "org.kde.KWin", "/Effects", "reconfigureEffect", "hyperdockglass")
                if done == self._dens: time.sleep(0.12)
            self._densbusy = False; self.densityDone.emit(done)
        threading.Thread(target=work, daemon=True).start()
    @pyqtSlot(str, "QVariant")
    def setDock(self, k, v):
        try: cur = json.loads(DOCK.read_text()); cur = {"pins": cur} if isinstance(cur, list) else cur
        except Exception: cur = {}
        cur[k] = int(v) if k == "glass" else v
        run = lambda *c: shutil.which(c[0]) and subprocess.run(c, check=False)
        if k == "paper":
            run("kwriteconfig6", "--file", "kwinrc", "--group", "TabBox", "--key", "LayoutName", "hyperpaper" if v else "hyperflip")
            run("qdbus6", "org.kde.KWin", "/KWin", "reconfigure")
        if k == "glass":
            run("kwriteconfig6", "--file", "kwinrc", "--group", "Effect-hyperdockglass", "--key", "Quality", str(int(v)))
            run("qdbus6", "org.kde.KWin", "/Effects", "reconfigureEffect", "hyperdockglass")
        if k == "wobbly":
            run("kwriteconfig6", "--file", "kwinrc", "--group", "Plugins", "--key", "wobblywindowsEnabled", "true" if v else "false")
            run("qdbus6", "org.kde.KWin", "/Effects", "loadEffect" if v else "unloadEffect", "wobblywindows")
        if k == "size": cur["autoSize"] = False
        DOCK.parent.mkdir(parents=True, exist_ok=True)
        tmp = DOCK.with_suffix(".tmp"); tmp.write_text(json.dumps(cur)); tmp.replace(DOCK)
    @pyqtSlot(result=str)
    def scaleInfo(self):
        """Текст для панели Dock: что в последний раз обнаружил hyper-autoscale."""
        try:
            d = json.loads(SCALE_FILE.read_text())
        except Exception:
            return _T("Ещё не определено: войдите в систему заново или нажмите «Обновить».")
        dpi = f"{d['dpi']} DPI" if d.get("dpi") else _T("физический DPI недоступен (виртуальный дисплей) — масштаб подобран по ширине в пикселях")
        return _T("{0}×{1}, {2}, масштаб {3}%").format(d.get('width', '?'), d.get('height', '?'), dpi, round(d.get('scale', 1.0) * 100))
    @pyqtSlot()
    def rescanScale(self): fire("/usr/local/bin/hyper-autoscale")
    @pyqtSlot(result="QVariantList")
    def dockApps(self):
        """Закреплённые в доке приложения (для выбора стиля значка отдельно)."""
        pins = ["hyperfinder", "hyperlaunchpad", "firefox", "org.kde.kmail2", "hyperphotos", "hypernotes",
                "hypermusic", "hyperstore", "hypersettings", "org.kde.konsole"]
        try:
            d = json.loads(DOCK.read_text()); pins = ["hypernotes" if p in ("org.kde.kate", "kate") else p for p in (d if isinstance(d, list) else d.get("pins", pins))]
        except Exception: pass
        out = []
        for i in pins:
            for base in (Path.home() / ".local/share/applications", Path("/usr/share/applications")):
                f = base / f"{i}.desktop"
                if f.exists():
                    kv = {}
                    for line in f.read_text(errors="ignore").splitlines():
                        if line.startswith("[") and kv: break
                        if "=" in line: k, v = line.split("=", 1); kv.setdefault(k, v)
                    out.append({"id": i, "name": app_name(kv, i), "icon": kv.get("Icon", i)}); break
        return out
    @pyqtSlot(str, str)
    def setIconOverride(self, app_id, style):
        """style = '' -> убрать своё, использовать общий стиль."""
        try: cur = json.loads(DOCK.read_text()); cur = {"pins": cur} if isinstance(cur, list) else cur
        except Exception: cur = {}
        ov = dict(cur.get("iconOverrides") or {})
        if style: ov[app_id] = style
        else: ov.pop(app_id, None)
        self.setDock("iconOverrides", ov)
    def _priv(self, tool, *args, stdin=None, ok="", t=180):
        """Привилегированный помощник через pkexec (пароль администратора спрашивает polkit), в фоне.
        Результат приходит сигналом secResult: понятный текст успеха или ошибки."""
        def work():
            try:
                r = subprocess.run(["pkexec", SBIN + tool, *args], input=stdin, capture_output=True, text=True, timeout=t)
                if r.returncode == 0: self.secResult.emit(ok or _T("Готово"))
                elif r.returncode in (126, 127): self.secResult.emit(_T("Действие отменено"))
                else: self.secResult.emit(_T((r.stderr.strip() or r.stdout.strip() or _T("Ошибка")).splitlines()[-1]))
            except Exception as e: self.secResult.emit(str(e))
        threading.Thread(target=work, daemon=True).start()
    @pyqtSlot(result=str)
    def userName(self): return os.environ.get("USER") or Path.home().name
    @pyqtProperty(bool, constant=True)
    def live(self): from gatecore import live; return live()
    @pyqtSlot(result=bool)
    def hasPassword(self):
        """Флаг /var/lib/hyperos/lockflags/uid-N.qml кладёт root-служба hyper-lockflags аккаунтам с пустым паролем (passwd -S = NP);
        читать /etc/shadow без root нельзя. Нет флага = пароль задан. Служба обслуживает uid 1000-1009."""
        from gatecore import has_password; return has_password()
    @pyqtSlot(str)
    def setPassword(self, pw):
        """Новый пароль идёт в hyper-passwd через stdin (не в аргументах и не в журнале); polkit просит ТЕКУЩИЙ пароль пользователя.
        Хеш считает chpasswd (соль и алгоритм из login.defs), открытого пароля нигде не хранится."""
        if len(pw) < 4: self.passResult.emit(False, _T("Пароль слишком короткий: минимум 4 символа")); return
        if "\n" in pw or "\r" in pw: self.passResult.emit(False, _T("Пароль не должен содержать переводы строки")); return
        def work():
            try:
                r = subprocess.run(["pkexec", SBIN + "hyper-passwd"], input=pw + "\n", capture_output=True, text=True, timeout=120)
                if r.returncode == 0: self.passResult.emit(True, _T("Пароль установлен. Теперь он запрашивается на экране блокировки."))
                elif r.returncode in (126, 127): self.passResult.emit(False, _T("Действие отменено"))
                else: self.passResult.emit(False, (r.stderr.strip() or r.stdout.strip() or _T("Ошибка смены пароля")).splitlines()[-1])
            except Exception as e: self.passResult.emit(False, str(e))
        threading.Thread(target=work, daemon=True).start()
    FID_PY = Path("/opt/hyperos/faceid-venv/bin/python")
    @pyqtSlot(result="QVariantMap")
    @slow({"camera": False, "enrolled": False, "enabled": True, "strict": True, "ready": False})
    def faceIdInfo(self):
        d = {"camera": False, "enrolled": False, "enabled": True, "strict": True, "ready": self.FID_PY.exists()}
        try:
            import faceid_core as fc; c = fc.load_cfg()
            d.update(camera=fc.has_camera(), enrolled=fc.enrolled(), enabled=bool(c["enabled"]), strict=bool(c["strict"]))
        except Exception: pass
        return d
    @pyqtSlot()
    def faceIdEnroll(self):
        """Окно записи лица (плашка падает сверху). Без пароля учётной записи запись не стартует (проверяет сам hyperfaceid)."""
        fire(str(self.FID_PY) if self.FID_PY.exists() else "python3", str(Path(__file__).resolve().parent.parent / "faceid" / "hyperfaceid.py"), "enroll")
    @pyqtSlot(str, bool)
    def faceIdSet(self, key, v):
        if key not in ("enabled", "strict"): return
        try: import faceid_core as fc; c = fc.load_cfg(); c[key] = bool(v); fc.save_cfg(c)
        except Exception: pass
    @pyqtSlot()
    def faceIdRemove(self):
        try: import faceid_core as fc; fc.remove_templates()
        except Exception: pass
    @staticmethod
    def _aa_mode():
        try: return "complain" if "complain" in Path("/etc/apparmor.d/usr.share.hyperos.browser").read_text() else "enforce"
        except Exception: return _T("нет профиля")
    @pyqtSlot(result="QVariantList")
    @slow([])
    def security(self):
        def st(ok, on, off): return {"ok": ok, "text": on if ok else off}
        enc = "crypt" in run("lsblk", "-o", "TYPE", "-n")
        imm = run(SBIN + "hyper-immutable", "status")
        aa = self._aa_mode()
        return [{"name": _T("Брандмауэр"), **st(self.firewallOn(), _T("Включён"), _T("Выключен"))},
                {"name": _T("Учётная запись root"), **st(self.rootOn(), _T("Включена (пароль задан)"), _T("Отключена"))},
                {"name": _T("Изоляция программ (AppArmor)"), **st(run("aa-enabled") == "Yes", _T("Работает"), _T("Не работает"))},
                {"name": _T("Пароли закрыты от чужих программ"), **st(Path("/etc/apparmor.d/hyperos.firefox").exists() and run("aa-enabled") == "Yes", _T("Да"), _T("Нет"))},
                {"name": _T("Неизменяемая система"), **st(imm == "active", _T("Включена"), _T("Включится после перезагрузки") if imm == "pending-on" else _T("Выключена"))},
                {"name": _T("Антивирус для загрузок"), **st(subprocess.run(["systemctl", "--user", "is-active", "--quiet", "hyper-scan.path"]).returncode == 0, _T("Работает"), _T("Не работает"))},
                {"name": _T("Шифрование диска (LUKS)"), **st(enc, _T("Включено"), _T("Не включено: sudo hyper-seal-disk"))},
                {"name": _T("Безопасная загрузка"), **st("enabled" in run("mokutil", "--sb-state").lower(), _T("Включена"), _T("Выключена/не поддерживается"))}]
    @pyqtSlot(result=bool)
    @slow(False)
    def firewallOn(self): return run(SBIN + "hyper-firewall", "status") == "enabled"
    @pyqtSlot(bool)
    def setFirewall(self, on): self._priv("hyper-firewall", "enable" if on else "disable", ok=_T("Брандмауэр включён") if on else _T("Брандмауэр выключен"))
    @pyqtSlot(result=bool)
    def rootOn(self): return Path("/var/lib/hyperos/root-enabled").exists()
    @pyqtSlot(bool, str)
    def setRoot(self, on, pw):
        """Включение root требует пароль (минимум 4 символа); выключение стирает пароль."""
        if on:
            if len(pw) < 4: self.secResult.emit(_T("Пароль root обязателен: минимум 4 символа")); return
            self._priv("hyper-root", "enable", stdin=pw + "\n", ok=_T("Root включён"))
        else: self._priv("hyper-root", "disable", ok=_T("Root отключён"))
    @pyqtSlot(result=str)
    @slow("off")
    def immutableState(self): return run(SBIN + "hyper-immutable", "status") or "off"
    @pyqtSlot(bool)
    def setImmutable(self, on): self._priv("hyper-immutable", "on" if on else "off", ok=_T("Изменение вступит в силу после перезагрузки"))
    @pyqtSlot()
    def immutableUpdate(self): self._priv("hyper-immutable", "update", ok=_T("Обновления установлены (после перезагрузки вступят в силу)"), t=3600)
    @pyqtSlot(result=str)
    def apparmorMode(self): return self._aa_mode()
    @pyqtSlot(str)
    def setApparmor(self, mode):
        if mode in ("complain", "enforce"): self._priv("hyper-apparmor", mode, ok=_T("Режим браузера: ") + mode)
    @pyqtSlot(result=str)
    @slow(_T("Проверяю…"), 120)
    def updates(self):
        n = [l for l in run("apt", "list", "--upgradable", t=20).splitlines() if "/" in l]
        return _T("Доступно обновлений: {0}").format(len(n)) if n else _T("У вас установлена последняя версия ПО")
    @pyqtSlot()
    def installUpdates(self): fire("konsole", "-e", "pkexec", SBIN + "hyper-immutable", "update")
    @pyqtSlot(result="QVariantList")
    def about(self):
        cpu = next((l.split(":", 1)[1].strip() for l in Path("/proc/cpuinfo").read_text().splitlines() if l.startswith("model name")), platform.processor())
        mem = int(re.search(r"MemTotal:\s+(\d+)", Path("/proc/meminfo").read_text()).group(1)) // 1024 // 1024 + 1
        free = shutil.disk_usage("/").free // 10**9
        ver = Path("/usr/share/hyperos/version"); ver = ver.read_text().strip() if ver.exists() else "Shasta"
        return [{"k": _T("Разработчик"), "v": "Embededly Inc."}, {"k": _T("Имя"), "v": platform.node()}, {"k": _T("Процессор"), "v": cpu}, {"k": _T("Память"), "v": _T("{0} ГБ").format(mem)},
                {"k": _T("Ядро"), "v": platform.release()}, {"k": "HyperOS", "v": ver}, {"k": _T("Свободно на диске"), "v": _T("{0} ГБ").format(free)}]

if __name__ == "__main__":
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hypersettings"); setup_icons()
    eng = QQmlApplicationEngine(); eng.addImageProvider("theme", SquircleIcons())
    be = Backend(sys.argv[1] if len(sys.argv) > 1 else "wifi"); eng.rootContext().setContextProperty("backend", be); from gatecore import Gate; gt = Gate(); gt.opened.connect(be.gatePassed); eng.rootContext().setContextProperty("gate", gt); app.aboutToQuit.connect(gt.stop); app.aboutToQuit.connect(lambda: __import__("lockclient").call(1, cmd="forget", app="settings")); bl = Blur("hypersettings"); eng.rootContext().setContextProperty("blur", bl)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Settings.qml"))))
    if eng.rootObjects(): bl.win = eng.rootObjects()[0]
    sys.exit(app.exec() if eng.rootObjects() else 1)
