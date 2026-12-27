"""Разбор .deb для HyperDeb (без Qt, чтобы можно было тестировать отдельно): метаданные, иконка, пароль администратора, статус apt."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T
import configparser, getpass, hashlib, os, re, shutil, subprocess, pwd
from pathlib import Path

ENV = {**os.environ, "LC_ALL": "C", "LANG": "C"}

def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, env=ENV, **kw)

def read_control(deb):
    r = run(["dpkg-deb", "-f", str(deb)])
    if r.returncode: raise ValueError(_T("Это не пакет .deb или файл повреждён"))
    c, last = {}, None
    for ln in r.stdout.splitlines():
        if ln[:1] in " \t" and last: c[last] += "\n" + ln.strip()
        elif ":" in ln: last, v = ln.split(":", 1); last = last.strip(); c[last] = v.strip()
    if "Package" not in c: raise ValueError(_T("В пакете нет поля Package"))
    return c

def arch_ok(control):
    a = control.get("Architecture", "all")
    if a == "all": return True
    have = {run(["dpkg", "--print-architecture"]).stdout.strip(), *run(["dpkg", "--print-foreign-architectures"]).stdout.split()}
    return a in have

def installed_version(pkg):
    r = run(["dpkg-query", "-W", "-f=${db:Status-Abbrev}|${Version}", pkg])
    if r.returncode == 0 and "|" in r.stdout:
        st, v = r.stdout.split("|", 1)
        if st.strip().startswith("ii"): return v.strip()
    return None

def version_gt(a, b):
    return run(["dpkg", "--compare-versions", a, "gt", b]).returncode == 0

def _untar(deb, cache, patterns):
    p = subprocess.Popen(["dpkg-deb", "--fsys-tarfile", str(deb)], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    try: subprocess.run(["tar", "-x", "--wildcards", "-C", str(cache), "-f", "-", *patterns], stdin=p.stdout,
                        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=120)
    except Exception: pass
    finally:
        try: p.stdout.close(); p.kill(); p.wait()
        except Exception: pass

def _esc(s): return re.sub(r"([\[\]*?\\])", r"\\\1", s)

def extract_ui(deb, cache):
    """-> (имя приложения | None, путь к иконке | None, имя .desktop | None). Достаём из пакета только .desktop и одну иконку."""
    cache = Path(cache); shutil.rmtree(cache, ignore_errors=True); cache.mkdir(parents=True, exist_ok=True)
    _untar(deb, cache, ["./usr/share/applications/*.desktop"])
    best = None
    for f in sorted((cache / "usr/share/applications").glob("*.desktop")):
        cp = configparser.RawConfigParser(strict=False, interpolation=None, delimiters=("=",)); cp.optionxform = str
        try: cp.read_string(f.read_text("utf-8", "ignore"))
        except Exception: continue
        if "Desktop Entry" not in cp: continue
        e = cp["Desktop Entry"]
        if e.get("Type", "Application") != "Application": continue
        cand = (e.get("Name[ru]") or e.get("Name"), e.get("Icon"), f.name, e.get("NoDisplay", "").lower() == "true")
        if best is None or (best[3] and not cand[3]): best = cand
    if not best: return None, None, None
    name, icon, desk, _ = best
    return name, (find_icon(deb, cache, icon) if icon else None), desk

def find_icon(deb, cache, icon):
    if icon.startswith("/"): pats = ["." + _esc(icon)]
    else:
        n = _esc(icon); pats = []
        for ext in ("svg", "png"):
            pats += [f"./usr/share/icons/*/*/apps/{n}.{ext}", f"./usr/share/pixmaps/{n}.{ext}", f"./usr/share/{n}/*/{n}.{ext}"]
    _untar(deb, cache, pats)
    cands = []
    for f in cache.rglob("*"):
        if f.is_file() and f.suffix in (".svg", ".png") and (icon.startswith("/") or f.stem == icon):
            m = re.search(r"/(\d+)x\d+/", str(f))
            cands.append((10 ** 6 if f.suffix == ".svg" else (int(m.group(1)) if m else f.stat().st_size // 1000), str(f)))
    return max(cands)[1] if cands else None

def user_info():
    u = getpass.getuser()
    try: real = pwd.getpwnam(u).pw_gecos.split(",")[0] or u
    except KeyError: real = u
    return u, real

def _sudo_v(pw):
    r = run(["sudo", "-S", "-k", "-p", "", "-v"], input=pw + "\n", timeout=30)
    return r.returncode == 0, r.stderr

def needs_password():
    """Нужен ли пароль: нет, если sudo без пароля или у учётной записи пароля вообще нет (NP)."""
    if run(["sudo", "-n", "true"]).returncode == 0: return False
    st = run(["passwd", "-S", getpass.getuser()]).stdout.split()
    if len(st) > 1 and st[1] == "NP": return not _sudo_v("")[0]
    return True

def check_password(pw):
    """-> (ok, причина). Причина 'admin' = пользователь не администратор."""
    ok, err = _sudo_v(pw)
    if ok: return True, ""
    if "not in the sudoers" in err or "is not allowed" in err or "may not run sudo" in err: return False, "admin"
    return False, "pw"

RU = [("Preparing", _T("Подготовка")), ("Unpacking", _T("Распаковка")), ("Installing", _T("Установка")), ("Setting up", _T("Настройка")),
      ("Processing triggers for", _T("Завершение:")), ("Running post-installation trigger", _T("Завершение")), ("Configuring", _T("Настройка"))]
def ru_msg(m):
    for en, ru in RU:
        if m.startswith(en): return ru + m[len(en):]
    return m

class Progress:
    """Разбор APT::Status-Fd: 'dlstatus:i:pct:msg' (загрузка зависимостей) и 'pmstatus:pkg:pct:msg' (установка dpkg) -> (0..1, текст)."""
    def __init__(self): self.dl = False
    def feed(self, line):
        p = line.split(":", 3)
        if len(p) < 4 or p[0] not in ("pmstatus", "dlstatus"): return None
        try: pct = float(p[2]) / 100
        except ValueError: return None
        if p[0] == "dlstatus": self.dl = True; return pct * 0.4, _T("Загрузка зависимостей…")
        return (0.4 + pct * 0.6 if self.dl else pct), ru_msg(p[3])
