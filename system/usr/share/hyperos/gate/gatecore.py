"""Замок: пускает по лицу (HyperID) или по паролю учётной записи. Это защита от того, кто сел за открытый компьютер, а не шифрование."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T
import ctypes, ctypes.util, json, os, pwd, subprocess, sys, threading
from pathlib import Path
from PyQt6.QtCore import QObject, pyqtProperty, pyqtSignal, pyqtSlot

BASE = Path(__file__).resolve().parent.parent
FID_PY = Path("/opt/hyperos/faceid-venv/bin/python")

class _Msg(ctypes.Structure): _fields_ = [("style", ctypes.c_int), ("msg", ctypes.c_char_p)]
class _Resp(ctypes.Structure): _fields_ = [("resp", ctypes.c_void_p), ("rc", ctypes.c_int)]
_CONV = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_int, ctypes.POINTER(ctypes.POINTER(_Msg)), ctypes.POINTER(ctypes.POINTER(_Resp)), ctypes.c_void_p)
class _Conv(ctypes.Structure): _fields_ = [("conv", _CONV), ("data", ctypes.c_void_p)]

def pam_ok(password, service="hyper-gate"):
    """Пароль проверяет PAM, как при входе. Пароль не попадает ни в аргументы программ, ни на диск."""
    libc = ctypes.CDLL(ctypes.util.find_library("c")); pam = ctypes.CDLL(ctypes.util.find_library("pam")); raw = password.encode()
    libc.calloc.restype = ctypes.c_void_p; libc.calloc.argtypes = [ctypes.c_size_t, ctypes.c_size_t]; libc.strdup.restype = ctypes.c_void_p; libc.strdup.argtypes = [ctypes.c_char_p]
    def conv(n, msgs, resp, _):
        resp[0] = ctypes.cast(libc.calloc(n, ctypes.sizeof(_Resp)), ctypes.POINTER(_Resp))
        for i in range(n):
            if msgs[i].contents.style in (1, 2): resp[0][i].resp = libc.strdup(raw)
        return 0
    cb = _CONV(conv); c = _Conv(cb, None); h = ctypes.c_void_p()
    pam.pam_start.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.POINTER(_Conv), ctypes.POINTER(ctypes.c_void_p)]
    if pam.pam_start(service.encode(), pwd.getpwuid(os.getuid()).pw_name.encode(), ctypes.byref(c), ctypes.byref(h)): return False
    rc = pam.pam_authenticate(h, 0); pam.pam_end(h, rc); return rc == 0

def live():
    """Пробный режим с флешки: пароля нет, спрашивать нечего."""
    try: return "boot=casper" in Path("/proc/cmdline").read_text()
    except OSError: return False
def has_password(): return not live() and not Path(f"/var/lib/hyperos/lockflags/uid-{os.getuid()}.qml").exists()

class Gate(QObject):
    changed = pyqtSignal(); opened = pyqtSignal(); _face = pyqtSignal(str, str); _pw = pyqtSignal(bool)
    def __init__(self, app="settings"):
        super().__init__(); self.app = app; self._st = "idle"; self._hint = ""; self._busy = False; self._p = None; self._face.connect(self._on_face); self._pw.connect(self._on_pw)
    @pyqtProperty(str, notify=changed)
    def state(self): return self._st                              # idle, scan, ok, fail
    @pyqtProperty(str, notify=changed)
    def hint(self): return self._hint
    @pyqtProperty(bool, notify=changed)
    def busy(self): return self._busy
    @pyqtProperty(bool, constant=True)
    def face(self):
        try:
            sys.path.insert(0, str(BASE / "faceid")); import faceid_core as fc; return FID_PY.exists() and fc.has_camera() and fc.enrolled() and bool(fc.load_cfg()["enabled"])
        except Exception: return False
    def _set(self, st=None, hint=None, busy=None):
        if st is not None: self._st = st
        if hint is not None: self._hint = hint
        if busy is not None: self._busy = busy
        self.changed.emit()
    @pyqtSlot()
    def start(self):
        """Включает камеру, если лицо записано. Пароль при этом можно вводить сразу."""
        if self._p is not None or not self.face: return
        self._set("scan", "")
        import lockclient; s = lockclient.connect(120)
        if s is not None:
            self._p = s
            def far():
                try:
                    with s.makefile("rw") as f:
                        f.write(json.dumps({"cmd": "face", "app": self.app}) + "\n"); f.flush()
                        for ln in f:
                            a = json.loads(ln); self._face.emit(str(a.get("state", "end")), str(a.get("hint", "")))
                            if a.get("state", "end") == "end": break
                except (OSError, ValueError): self._face.emit("end", "")
            threading.Thread(target=far, daemon=True).start(); return
        self._set("idle", "")
    def _on_face(self, st, pr):
        if st == "scanning": self._set("scan", {"left": _T("Поверните голову влево"), "right": _T("Поверните голову вправо")}.get(pr, ""))
        elif st == "ok": self._set("ok", ""); self.opened.emit()
        elif st == "fail": self._set("fail", _T("Лицо не распознано"))
        elif st in ("off", "end"):
            self._p = None
            if self._st == "scan": self._set("idle", "")
    @pyqtSlot()
    def stop(self):
        if self._p is not None:
            try: self._p.shutdown(2); self._p.close()
            except OSError: pass
        self._p = None; self._set("idle", "")
    @pyqtSlot(str)
    def password(self, pw):
        if self._busy or not pw: return
        self._set(hint=_T("Проверяю…"), busy=True); threading.Thread(target=lambda: self._pw.emit(self._check(pw)), daemon=True).start()
    def _check(self, pw):
        import lockclient; r = lockclient.call(30, cmd="auth", app=self.app, password=pw)
        return pam_ok(pw) if r is None else bool(r.get("ok"))
    def _on_pw(self, ok):
        self._set("ok" if ok else "fail", "" if ok else _T("Неверный пароль"), False)
        if ok: self.opened.emit()
