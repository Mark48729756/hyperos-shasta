"""Язык интерфейса HyperOS. Исходные строки русские; переводы лежат в l10n/<язык>.json.
_T("строка") переводит в Python, qsTr("строка") в QML: для него install(app) подключает тот же каталог. В русской системе ничего не загружается."""
import json, os
from pathlib import Path

LANGS = ("ru", "uk", "en", "kk")
def lang():
    for k in ("LC_ALL", "LC_MESSAGES", "LANG"):
        v = os.environ.get(k, "")
        if v and v not in ("C", "C.UTF-8", "POSIX"): return v[:2].lower() if v[:2].lower() in LANGS else "en"
    return "ru"
LANG = lang(); CAT = {}
if LANG != "ru":
    try: CAT = json.loads((Path(__file__).resolve().parent / "l10n" / (LANG + ".json")).read_text(encoding="utf-8"))
    except Exception: CAT = {}

def _T(s): return CAT.get(s, s)

def install(app):
    """Подключает переводы к QML программы и возвращает её же: app = install(QGuiApplication(sys.argv))."""
    if CAT:
        from PyQt6.QtCore import QTranslator
        class Tr(QTranslator):
            def isEmpty(self): return False
            def translate(self, context, text, disambiguation=None, n=-1): return CAT.get(text, "")
        app._tr = Tr(app); app.installTranslator(app._tr)
    return app
