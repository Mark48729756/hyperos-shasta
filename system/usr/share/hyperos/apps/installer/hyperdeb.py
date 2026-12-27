#!/usr/bin/env python3
"""HyperDeb: открывает .deb - тащишь иконку в «Приложения», вводишь пароль учётной записи (если он есть), apt ставит пакет.
Вместо Discover. Пароль живёт только в памяти: в argv и на диск не попадает, уходит в sudo -S через stdin."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T, install
import hashlib, os, shutil, subprocess, sys, threading
from pathlib import Path
from urllib.parse import unquote
sys.path.insert(0, str(Path(__file__).resolve().parent))
import debinfo as di
from PyQt6.QtCore import QObject, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine

HERE = Path(__file__).resolve().parent

class Backend(QObject):
    progress = pyqtSignal(float, str)
    authFailed = pyqtSignal(str)
    finished = pyqtSignal(bool, str)

    def __init__(self, deb):
        super().__init__(); self.deb = Path(deb).resolve()
        self.ctl = di.read_control(self.deb)
        self.pkg = self.ctl["Package"]
        self.cache = Path.home() / ".cache" / "hyperdeb" / hashlib.md5(str(self.deb).encode()).hexdigest()[:10]
        name, icon, self.desk = di.extract_ui(self.deb, self.cache)
        self._name = name or self.pkg.replace("-", " ").title()
        self._icon = icon or str(HERE.parent / "assets" / "debbox.svg")
        self.arch_ok = di.arch_ok(self.ctl)
        self.old = di.installed_version(self.pkg); self.new = self.ctl.get("Version", "")
        self.login, self.real = di.user_info()
        self.need_pw = di.needs_password() if self.arch_ok else False

    def _status(self):
        if not self.arch_ok: return _T("Пакет для другой архитектуры (%s): здесь он не заработает") % self.ctl.get("Architecture")
        if self.old is None: return _T("Версия %s") % self.new
        if self.old == self.new: return _T("Уже установлена версия %s: будет переустановлена") % self.new
        if di.version_gt(self.new, self.old): return _T("Обновление: %s → %s") % (self.old, self.new)
        return _T("Установлена более новая версия %s: будет заменена на %s") % (self.old, self.new)

    @pyqtProperty(str, constant=True)
    def name(self): return self._name
    @pyqtProperty(str, constant=True)
    def statusLine(self): return self._status()
    @pyqtProperty(str, constant=True)
    def descr(self): return self.ctl.get("Description", "").split("\n")[0]
    @pyqtProperty(str, constant=True)
    def sizeText(self):
        try: return _T("Займёт около %d МБ") % max(1, round(int(self.ctl.get("Installed-Size", "0")) / 1024))
        except ValueError: return ""
    @pyqtProperty(str, constant=True)
    def iconUrl(self): return QUrl.fromLocalFile(self._icon).toString()
    @pyqtProperty(bool, constant=True)
    def allowed(self): return self.arch_ok
    @pyqtProperty(bool, constant=True)
    def needsPassword(self): return self.need_pw
    @pyqtProperty(str, constant=True)
    def userName(self): return self.real
    @pyqtProperty(str, constant=True)
    def userLetter(self): return (self.real[:1] or "?").upper()
    @pyqtProperty(bool, constant=True)
    def canOpen(self): return bool(self.desk)

    @pyqtSlot(str)
    def start(self, pw):
        threading.Thread(target=self._run, args=(pw,), daemon=True).start()

    def _run(self, pw):
        try:
            if self.need_pw:
                ok, why = di.check_password(pw)
                if not ok:
                    self.authFailed.emit(_T("Эта учётная запись не администратор: установка недоступна") if why == "admin" else _T("Неверный пароль")); return
            self.progress.emit(0.0, _T("Подготовка…"))
            cmd = ["sudo", "-S", "-k", "-p", "", "env", "LC_ALL=C", "DEBIAN_FRONTEND=noninteractive", "apt-get", "install", "-y", "--allow-downgrades",
                   "-o", "APT::Status-Fd=1", "-o", "Dpkg::Progress-Fancy=0", "-o", "APT::Sandbox::User=root",
                   "-o", "Dpkg::Options::=--force-confdef", "-o", "Dpkg::Options::=--force-confold", str(self.deb)]
            p = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, env=di.ENV)
            try: p.stdin.write(pw + "\n"); p.stdin.close()
            except OSError: pass
            pr, tail = di.Progress(), []
            for ln in p.stdout:
                ln = ln.rstrip("\n"); r = pr.feed(ln)
                if r: self.progress.emit(min(r[0], 0.99), r[1])
                elif ln.strip(): tail.append(ln.strip()); tail = tail[-8:]
            code = p.wait()
            if code == 0: self.progress.emit(1.0, _T("Готово")); self.finished.emit(True, "")
            else:
                errs = [t for t in tail if t.startswith(("E:", "dpkg:", "Err"))] or tail[-4:]
                hint = _T("\nНе найдены зависимости пакета: проверьте подключение к интернету.") if any("Unable to locate" in t or "Depends:" in t or "unmet" in t for t in tail) else ""
                self.finished.emit(False, "\n".join(errs[-4:]) + hint)
        except Exception as e: self.finished.emit(False, str(e))
        finally: pw = None

    @pyqtSlot()
    def openApp(self):
        if not self.desk: return
        path = "/usr/share/applications/" + self.desk
        for cmd in (["gio", "launch", path], ["gtk-launch", self.desk[:-8]], ["kioclient6", "exec", path]):
            if shutil.which(cmd[0]):
                subprocess.Popen(cmd, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); return

if __name__ == "__main__":
    if len(sys.argv) < 2: sys.exit("Использование: hyperdeb.py пакет.deb")
    arg = sys.argv[1]; arg = unquote(arg[7:]) if arg.startswith("file://") else arg
    if not os.path.isfile(arg): sys.exit(_T("Нет файла: ") + arg)
    app = install(QGuiApplication(sys.argv)); app.setDesktopFileName("hyperdeb")
    try: be = Backend(arg)
    except ValueError as e:
        subprocess.run(["notify-send", _T("Установка не удалась"), str(e)]); sys.exit(str(e))
    app.aboutToQuit.connect(lambda: shutil.rmtree(be.cache, ignore_errors=True))
    eng = QQmlApplicationEngine(); ctx = eng.rootContext()
    sys.path.insert(0, str(Path(__file__).resolve().parents[2])); from common import Blur
    bl = Blur("hyperdeb"); ctx.setContextProperty("blur", bl); ctx.setContextProperty("backend", be)
    ctx.setContextProperty("assets", QUrl.fromLocalFile(str(HERE.parent / "assets")).toString())
    eng.load(QUrl.fromLocalFile(str(HERE / "DebInstaller.qml")))
    if not eng.rootObjects(): sys.exit(1)
    bl.win = eng.rootObjects()[0]
    sys.exit(app.exec())
