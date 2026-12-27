#!/usr/bin/env python3
"""Калькулятор HyperOS: обычный и научный, корпус из жидкого стекла (преломление рисует эффект KWin hyperdockglass)."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T, install
import json, math, os, sys
from decimal import Decimal, InvalidOperation, localcontext
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from PyQt6.QtCore import QObject, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
from common import Blur, is_dark, setup_icons

STATE = Path.home() / ".config/hypercalc.json"
OPS = "+−×÷^"
FUNCS = {"sin", "cos", "tan", "asin", "acos", "atan", "sinh", "cosh", "tanh", "asinh", "acosh", "atanh", "ln", "log", "√", "∛", "exp"}
CONST = {"π": Decimal("3.14159265358979323846264338328"), "e": Decimal("2.71828182845904523536028747135")}
POST = {"%", "!", "²", "³", "⁻¹"}

class CalcError(Exception): pass

DIG = "0123456789"
def is_num(t): return bool(t) and (t[0] in DIG or t[0] == "." or (t[0] == "−" and len(t) > 1))
def num(t):
    m, _, x = t.partition("E"); m = m.replace("−", "-").rstrip(".")
    x = x.replace("−", "-").replace("+", "")
    return Decimal((m if m not in ("", "-") else m + "0") + ("E" + x if x not in ("", "-") else ""))
def dec(f):
    if isinstance(f, complex) or math.isnan(f) or math.isinf(f): raise CalcError
    return Decimal(0) if abs(f) < 1e-15 else Decimal(repr(f))

def evaluate(tokens, deg=True):
    """Рекурсивный разбор: + −, затем × ÷ (и умножение без знака: 2π, 3(4)), степень справа налево, функции, постфиксы.
    Процент: 200+10% = 220, а 200×10% = 20."""
    t = list(tokens); t += [")"] * (t.count("(") - t.count(")")); i = 0
    def peek(): return t[i] if i < len(t) else None
    def expr():
        nonlocal i
        v, _ = term()
        while peek() in ("+", "−"):
            op = t[i]; i += 1; r, pct = term()
            if pct: r = v * r
            v = v + r if op == "+" else v - r
        return v
    def term():
        nonlocal i
        v, pct = power()
        while True:
            p = peek()
            if p in ("×", "÷"):
                i += 1; r, _ = power(); pct = False
                if p == "÷" and r == 0: raise CalcError
                v = v * r if p == "×" else v / r
            elif p is not None and (is_num(p) and p[0] != "−" or p in CONST or p in FUNCS or p == "("): r, _ = power(); v *= r; pct = False
            else: return v, pct
    def power():
        nonlocal i
        v, pct = unary()
        if peek() == "^": i += 1; r, _ = power(); return pw(v, r), False
        return v, pct
    def unary():
        nonlocal i
        if peek() == "−": i += 1; v, p = power(); return -v, p
        if peek() == "+": i += 1; return unary()
        return postfix()
    def postfix():
        nonlocal i
        p = peek(); pct = False
        if p is None: raise CalcError
        if p in FUNCS:
            i += 1
            if peek() == "(": i += 1; a = expr(); close()
            else: a, _ = unary()
            v = func(p, a)
        elif p == "(": i += 1; v = expr(); close()
        elif p in CONST: i += 1; v = CONST[p]
        elif is_num(p): i += 1; v = num(p)
        else: raise CalcError
        while peek() in POST:
            q = t[i]; i += 1
            if q == "%": v /= 100; pct = True
            elif q == "!": v = fact(v); pct = False
            elif q == "⁻¹":
                if v == 0: raise CalcError
                v = 1 / v; pct = False
            else: v = v ** (2 if q == "²" else 3); pct = False
        return v, pct
    def close():
        nonlocal i
        if peek() != ")": raise CalcError
        i += 1
    def pw(a, b):
        if a == 0 and b < 0: raise CalcError
        if b == b.to_integral_value() and abs(b) < 100000: return a ** int(b)
        return dec(float(a) ** float(b))
    def fact(a):
        if a < 0 or a != a.to_integral_value() or a > 3000: raise CalcError
        return Decimal(math.factorial(int(a)))
    def func(n, a):
        x = float(a); rad = math.radians(x) if deg else x
        if n == "√":
            if a < 0: raise CalcError
            return a.sqrt()
        if n == "∛": r = math.copysign(abs(x) ** (1 / 3), x); return Decimal(round(r)) if round(r) ** 3 == a else dec(r)
        if n in ("ln", "log"):
            if a <= 0: raise CalcError
            return a.ln() if n == "ln" else a.log10()
        if n == "exp": return a.exp()
        if n == "tan" and abs(math.cos(rad)) < 1e-15: raise CalcError
        if n in ("sin", "cos", "tan"): return dec(round(getattr(math, n)(rad), 15))
        r = getattr(math, n)(x); return dec(round(math.degrees(r), 13) if deg and n in ("asin", "acos", "atan") else r)
    with localcontext() as c:
        c.prec = 34; c.Emax = 99999; c.Emin = -99999
        try: v = expr()
        except (InvalidOperation, OverflowError, ValueError, ZeroDivisionError, ArithmeticError): raise CalcError
        if i != len(t) or not v.is_finite(): raise CalcError
        return +v

def group(s):
    neg = s.startswith("−"); s = s.lstrip("−"); a, dot, b = s.partition(".")
    a = "".join(("\u202f" if k and (len(a) - k) % 3 == 0 else "") + ch for k, ch in enumerate(a))
    return ("−" if neg else "") + a + ("," + b if dot else "")
def plain(v, digits=15):
    """Число -> строка токена (точка, без пробелов); длинные и крошечные - с порядком."""
    if v == 0: return "0"
    with localcontext() as c: c.prec = digits; v = +v
    ex = v.adjusted()
    if ex > 15 or ex < -9:
        with localcontext() as c: c.prec = 10; v = +v
        m = v.scaleb(-v.adjusted()).normalize(); return (format(m, "f") + "E" + str(v.adjusted())).replace("-", "−")
    s = format(v, "f"); s = s.rstrip("0").rstrip(".") if "." in s else s
    return s.replace("-", "−")
def show(tok):
    if is_num(tok):
        m, x, p = tok.partition("E"); return group(m) + ("e" + p if x else "")
    return {"+": " + ", "−": " − ", "×": " × ", "÷": " ÷ "}.get(tok, tok)

class Calc(QObject):
    changed = pyqtSignal(); stateChanged = pyqtSignal()
    def __init__(self):
        super().__init__(); self.t = ["0"]; self.prev = ""; self.done = False; self.err = False; self.mem = Decimal(0); self.last = []
        self.s = {"sci": False, "deg": True, "history": []}
        try: self.s.update(json.loads(STATE.read_text()))
        except Exception: pass
    def save(self):
        try: STATE.parent.mkdir(parents=True, exist_ok=True); STATE.write_text(json.dumps(self.s, ensure_ascii=False))
        except OSError: pass
    @pyqtProperty(str, notify=changed)
    def text(self): return _T("Ошибка") if self.err else "".join(show(x) for x in self.t).strip()
    @pyqtProperty(str, notify=changed)
    def above(self): return self.prev
    @pyqtProperty(str, notify=changed)
    def clearLabel(self): return "AC" if self.done or self.err or self.t == ["0"] else "⌫"
    @pyqtProperty(bool, notify=changed)
    def hasMem(self): return self.mem != 0
    @pyqtProperty(bool, notify=stateChanged)
    def sci(self): return bool(self.s["sci"])
    @pyqtProperty(bool, notify=stateChanged)
    def deg(self): return bool(self.s["deg"])
    @pyqtProperty("QVariantList", notify=stateChanged)
    def history(self): return self.s["history"]
    @pyqtProperty(bool, constant=True)
    def dark(self): return is_dark()
    @pyqtSlot(bool)
    def setSci(self, on): self.s["sci"] = bool(on); self.save(); self.stateChanged.emit()
    @pyqtSlot()
    def toggleDeg(self): self.s["deg"] = not self.s["deg"]; self.save(); self.stateChanged.emit()
    @pyqtSlot()
    def clearHistory(self): self.s["history"] = []; self.save(); self.stateChanged.emit()
    @pyqtSlot(str)
    def recall(self, v): self.t = [v]; self.prev = ""; self.done = True; self.err = False; self.changed.emit()
    @pyqtSlot()
    def copy(self): QGuiApplication.clipboard().setText(self.text.replace("\u202f", ""))
    @pyqtSlot()
    def paste(self):
        s = QGuiApplication.clipboard().text().strip()
        for ch in s[:200].replace("\u202f", "").replace("\u00a0", "").replace(" ", ""):
            k = {"*": "×", "/": "÷", "-": "−", ".": ","}.get(ch, ch)
            if k in DIG or k in ",()%!π" or k in OPS: self.key(k)
    @pyqtSlot(str)
    def key(self, k): self._key(k); self.changed.emit()
    def _value(self):
        t = list(self.t)
        while t and t[-1] in OPS: t.pop()
        return evaluate(t or ["0"], self.deg)
    def _key(self, k):
        t = self.t
        if k == "AC" or (self.err and k != "="): self.t = t = ["0"]; self.prev = ""; self.done = self.err = False; self.last = []
        if k == "AC": return
        if k == "⌫":
            if self.done: return self._key("AC")
            if is_num(t[-1]) and len(t[-1]) > 1 and t[-1] != "−": t[-1] = t[-1][:-1]; t[-1] = "" if t[-1] == "−" else t[-1]
            else: t.pop()
            if t and t[-1] == "(" and len(t) > 1 and t[-2] in FUNCS and k == "": t.pop()
            self.t = [x for x in t if x] or ["0"]; return
        if k in ("mc", "m+", "m-", "mr"):
            if k == "mc": self.mem = Decimal(0)
            elif k == "mr": self._put(plain(self.mem))
            else:
                try: v = self._value(); self.mem += v if k == "m+" else -v
                except CalcError: self.err = True
            return
        if k == "=":
            if self.err: return
            try:
                if self.done and self.last: t = self.t = t + self.last
                elif len(t) >= 3 and t[-2] in "+−×÷" and is_num(t[-1]): self.last = t[-2:]
                else: self.last = []
                src = list(t)
                while src and src[-1] in OPS: src.pop()
                v = evaluate(src or ["0"], self.deg); r = plain(v)
                self.prev = "".join(show(x) for x in src).strip(); self.t = [r]
                if len(src) > 1:
                    self.s["history"] = ([{"e": self.prev, "r": show(r), "v": r}] + self.s["history"])[:60]; self.save(); self.stateChanged.emit()
                self.done = True
            except CalcError: self.prev = "".join(show(x) for x in t).strip(); self.err = True
            return
        if k == "±":
            if is_num(t[-1]): t[-1] = t[-1][1:] if t[-1][0] == "−" else ("−" + t[-1] if t[-1] != "0" else "0")
            elif t[-1] in (")", "π", "e") or t[-1] in POST: self.t = ["−", "("] + t + [")"]
            self.done = False; return
        if k in DIG or k == ",":
            if self.done: self.t = t = ["0"]; self.prev = ""; self.done = False
            if not is_num(t[-1]): 
                if t[-1] in (")", "π", "e") or t[-1] in POST: t.append("×")
                t.append("0")
            c = t[-1]
            if k == ",": t[-1] = c if "." in c or "E" in c else c + "."
            elif len(c.replace("−", "").replace(".", "")) < 16 or "E" in c: t[-1] = k if c == "0" else ("−" + k if c == "−0" else c + k)
            return
        if k == "EE":
            if is_num(t[-1]) and "E" not in t[-1]: t[-1] += "E"; self.done = False
            return
        if k in OPS:
            self.done = False
            if is_num(t[-1]) and t[-1].endswith("E") and k == "−": t[-1] += "−"; return
            if t[-1] in OPS:
                if k == "−" and t[-1] in "×÷^": t.append(k); return
                while t and t[-1] in OPS: t.pop()
                t = self.t = t or ["0"]
            if t[-1] == "(":
                if k == "−": t.append(k)
                return
            t.append(k); return
        if k in POST:
            self.done = False
            if t[-1] not in OPS and t[-1] != "(": t.append(k)
            return
        if k == ")":
            if t.count("(") > t.count(")") and t[-1] not in OPS and t[-1] != "(": t.append(k)
            return
        if k == "Rand":
            import random; return self._put(plain(Decimal(repr(random.random()))))
        if k in ("10^", "2^", "e^"): self._put(k[:-1]); self.t.append("^"); return
        if k == "(" or k in FUNCS:
            if self.t == ["0"] or self.done: self.t = []; self.prev = ""
            self.done = False; self.t += [k] if k == "(" else [k, "("]; return
        if k in CONST: self._put(k)
    def _put(self, v):
        """Готовое число (константа, память): заменяет ввод или встаёт после знака."""
        if self.done or self.t == ["0"]: self.t = [v]; self.prev = ""
        elif is_num(self.t[-1]) and is_num(v): self.t[-1] = v
        else: self.t.append(v)
        self.done = False

if __name__ == "__main__":
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QGuiApplication(sys.argv)); app.setApplicationName("hypercalc"); app.setDesktopFileName("hypercalc"); setup_icons()
    eng = QQmlApplicationEngine(); c = Calc(); bl = Blur("hypercalc")
    eng.rootContext().setContextProperty("calc", c); eng.rootContext().setContextProperty("blur", bl)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Calc.qml"))))
    if eng.rootObjects(): bl.win = eng.rootObjects()[0]
    sys.exit(app.exec() if eng.rootObjects() else 1)