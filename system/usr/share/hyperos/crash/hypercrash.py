#!/usr/bin/env python3
"""Экран сбоя HyperOS. Рисует прямо в кадровый буфер, без рабочего стола и видеоускорения: hypercrash.py <desktop|login|boot|panic> <файл с подробностями>.
Код выхода: 10 - перезагрузить, 11 - продолжить (вход, терминал), другое - экран не показался."""
import os, sys
os.environ.setdefault("QT_QPA_PLATFORM", "linuxfb"); os.environ["QT_QUICK_BACKEND"] = "software"
from pathlib import Path
from PyQt6.QtCore import QObject, QTimer, QUrl, pyqtProperty, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
KIND = sys.argv[1] if len(sys.argv) > 1 else "desktop"
def lang():
    v = os.environ.get("HYPER_LANG", "")
    if not v:
        try: v = next((l.split("=", 1)[1] for l in Path("/etc/default/locale").read_text().splitlines() if l.startswith("LANG=")), "")
        except OSError: pass
    v = v.strip('"')[:2]; return v if v in T else "en"
T = {
 "ru": {"oops": "Ой", "desktop": ["Рабочий стол остановился", "Он несколько раз подряд не смог запуститься. Файлы на диске целы, но несохранённое в открытых программах могло пропасть."],
  "login": ["Экран входа не запустился", "Чаще всего помогает перезагрузка. Файлы на диске не тронуты."], "boot": ["HyperOS не смогла загрузиться", "Не открылся один из дисков или не запустилась важная служба. Попробуйте перезагрузить компьютер."],
  "panic": ["Компьютер перезапустился из-за сбоя", "В прошлый раз остановилось ядро системы. Сейчас всё работает, отчёт сохранён."], "reboot": "Перезагрузить", "enter": "Ко входу", "shell": "Терминал", "go": "Продолжить", "more": "Подробности", "why": "Причина"},
 "uk": {"oops": "Ой", "desktop": ["Робочий стіл зупинився", "Він кілька разів поспіль не зміг запуститися. Файли на диску цілі, але незбережене у відкритих програмах могло зникнути."],
  "login": ["Екран входу не запустився", "Найчастіше допомагає перезавантаження. Файли на диску не зачеплено."], "boot": ["HyperOS не змогла завантажитися", "Не відкрився один із дисків або не запустилася важлива служба. Спробуйте перезавантажити комп’ютер."],
  "panic": ["Комп’ютер перезапустився через збій", "Минулого разу зупинилося ядро системи. Зараз усе працює, звіт збережено."], "reboot": "Перезавантажити", "enter": "До входу", "shell": "Термінал", "go": "Продовжити", "more": "Подробиці", "why": "Причина"},
 "en": {"oops": "Oops", "desktop": ["The desktop stopped", "It failed to start several times in a row. Files on the disk are safe, but unsaved work in open apps may be lost."],
  "login": ["The login screen did not start", "Restarting usually helps. Files on the disk were not touched."], "boot": ["HyperOS could not start", "A disk did not open or an important service failed. Try restarting the computer."],
  "panic": ["The computer restarted because of a crash", "Last time the system kernel stopped. Everything works now, the report is saved."], "reboot": "Restart", "enter": "Go to login", "shell": "Terminal", "go": "Continue", "more": "Details", "why": "Cause"},
 "kk": {"oops": "Ойбай", "desktop": ["Жұмыс үстелі тоқтады", "Ол қатарынан бірнеше рет іске қосыла алмады. Дискідегі файлдар аман, бірақ ашық бағдарламаларда сақталмағаны жоғалуы мүмкін."],
  "login": ["Кіру экраны іске қосылмады", "Көбіне қайта жүктеу көмектеседі. Дискідегі файлдарға тиіскен жоқ."], "boot": ["HyperOS жүктеле алмады", "Дискілердің бірі ашылмады немесе маңызды қызмет іске қосылмады. Компьютерді қайта жүктеп көріңіз."],
  "panic": ["Компьютер ақаудан қайта іске қосылды", "Өткен жолы жүйе ядросы тоқтады. Қазір бәрі жұмыс істейді, есеп сақталды."], "reboot": "Қайта жүктеу", "enter": "Кіруге", "shell": "Терминал", "go": "Жалғастыру", "more": "Толығырақ", "why": "Себебі"}}

class Backend(QObject):
    def __init__(self):
        super().__init__(); t = T[lang()]; k = KIND if KIND in ("desktop", "login", "boot", "panic") else "desktop"
        try: log = Path(sys.argv[2]).read_text(errors="replace").splitlines()
        except (OSError, IndexError): log = []
        self._d = {"kind": k, "oops": t["oops"], "title": t[k][0], "text": t[k][1], "why": t["why"], "cause": log[0][:90] if log else "", "log": "\n".join(x[:150] for x in log[1:19]), "more": t["more"],
                   "main": t["go"] if k == "panic" else t["reboot"], "other": "" if k == "panic" else t["shell"] if k == "boot" else t["enter"]}
    data = pyqtProperty("QVariantMap", lambda s: s._d, constant=True)
    @pyqtSlot(bool)
    def done(self, main): QGuiApplication.exit(11 if KIND == "panic" or not main else 10)

app = QGuiApplication(sys.argv[:1]); app.setOverrideCursor(__import__("PyQt6.QtGui", fromlist=["QCursor"]).QCursor(__import__("PyQt6.QtCore", fromlist=["Qt"]).Qt.CursorShape.BlankCursor)); b = Backend(); e = QQmlApplicationEngine()
e.rootContext().setContextProperty("backend", b); e.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Crash.qml"))))
if not e.rootObjects(): sys.exit(1)
if KIND == "panic": QTimer.singleShot(12000, lambda: b.done(True))
sys.exit(app.exec())