#!/usr/bin/env python3
"""pamtry.py СЕРВИС ПОЛЬЗОВАТЕЛЬ ПАРОЛЬ — код 0, если PAM auth УСПЕШЕН (то есть пароль принят)."""
import ctypes, ctypes.util, sys

class Msg(ctypes.Structure): _fields_ = [("msg_style", ctypes.c_int), ("msg", ctypes.c_char_p)]
class Resp(ctypes.Structure): _fields_ = [("resp", ctypes.c_void_p), ("resp_retcode", ctypes.c_int)]
CONV = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_int, ctypes.POINTER(ctypes.POINTER(Msg)), ctypes.POINTER(ctypes.POINTER(Resp)), ctypes.c_void_p)
class Conv(ctypes.Structure): _fields_ = [("conv", CONV), ("data", ctypes.c_void_p)]

svc, user, pw = sys.argv[1], sys.argv[2], sys.argv[3].encode()
libc = ctypes.CDLL(ctypes.util.find_library("c")); pam = ctypes.CDLL(ctypes.util.find_library("pam"))
libc.calloc.restype = ctypes.c_void_p; libc.calloc.argtypes = [ctypes.c_size_t, ctypes.c_size_t]
libc.strdup.restype = ctypes.c_void_p; libc.strdup.argtypes = [ctypes.c_char_p]

def conv(n, msgs, resp, _):
    arr = libc.calloc(n, ctypes.sizeof(Resp)); resp[0] = ctypes.cast(arr, ctypes.POINTER(Resp))
    for i in range(n):
        if msgs[i].contents.msg_style in (1, 2):      # PROMPT_ECHO_OFF / ECHO_ON
            resp[0][i].resp = libc.strdup(pw)
    return 0
cb = CONV(conv); c = Conv(cb, None); h = ctypes.c_void_p()
pam.pam_start.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.POINTER(Conv), ctypes.POINTER(ctypes.c_void_p)]
if pam.pam_start(svc.encode(), user.encode(), ctypes.byref(c), ctypes.byref(h)) != 0: sys.exit(2)
rc = pam.pam_authenticate(h, 0); pam.pam_end(h, rc)
sys.exit(0 if rc == 0 else 1)
