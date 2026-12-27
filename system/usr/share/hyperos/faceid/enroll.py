"""Окно записи лица FaceID: плашка медленно «падает» сверху по центру внутри камера, кольцо из 24
секторов (как в HyperID: водите головой по кругу), сетка лица (3D-маска) и подсказки. Живость проверяется в процессе:
моргание + объёмность (не плоская картинка). Только Qt/QML, всё тяжёлое в отдельном потоке."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T, install
import sys, threading, time
from pathlib import Path
from PyQt6.QtCore import QObject, QSize, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication, QImage
from PyQt6.QtQml import QQmlApplicationEngine
from PyQt6.QtQuick import QQuickImageProvider
import faceid_core as fc

class Cam(QQuickImageProvider):
    def __init__(self):
        super().__init__(QQuickImageProvider.ImageType.Image); self.img = QImage(8, 8, QImage.Format.Format_ARGB32_Premultiplied); self.img.fill(0)
    def requestImage(self, name, requested): return self.img, self.img.size()

class Backend(QObject):
    upd = pyqtSignal(object)
    changed = pyqtSignal()
    def __init__(self, cam):
        super().__init__(); self.cam = cam; self.run = True
        self._status, self._hint, self._filled, self._mesh, self._n = "loading", _T("Запуск камеры…"), [False] * fc.SECTORS, [], 0; self._step = 0
        self.upd.connect(self._apply)
        threading.Thread(target=self.work, daemon=True).start()
    def _apply(self, d):
        if "img" in d: self.cam.img = d["img"]; self._n += 1
        for k in ("status", "hint", "filled", "mesh", "step"):
            if k in d: setattr(self, "_" + k, d[k])
        self.changed.emit()
    status = pyqtProperty(str, lambda s: s._status, notify=changed)
    hint = pyqtProperty(str, lambda s: s._hint, notify=changed)
    filled = pyqtProperty("QVariantList", lambda s: s._filled, notify=changed)
    mesh = pyqtProperty("QVariantList", lambda s: s._mesh, notify=changed)
    frameN = pyqtProperty(int, lambda s: s._n, notify=changed)
    @pyqtSlot()
    def stop(self): self.run = False
    step = pyqtProperty(int, lambda s: s._step, notify=changed)
    def work(self):
        import cv2, numpy as np
        box = {}
        def load():
            try: box["eng"] = fc.Engine()
            except Exception as e: box["err"] = str(e)
        threading.Thread(target=load, daemon=True).start(); cap = fc.open_camera()
        if cap is None: self.upd.emit({"status": "error", "hint": _T("Камера не найдена или занята")}); return
        en = fc.Enroller(); n = 0; mask = ring = None; self.upd.emit({"status": "scan", "hint": en.hint})
        try:
            while self.run:
                if "err" in box: self.upd.emit({"status": "error", "hint": box["err"]}); return
                fr = fc.grab(cap)
                if fr is None: time.sleep(0.03); continue
                h, w = fr.shape[:2]; side = min(h, w); x0 = (w - side) // 2; eng = box.get("eng")
                crop = fr[:, x0:x0 + side].copy(); d = {}
                if mask is None: mask = np.zeros((side, side), np.uint8); cv2.circle(mask, (side // 2, side // 2), side // 2 - 2, 255, -1, cv2.LINE_AA)
                if eng is not None:
                    P = eng.mesh_points(fr)
                    if P is None: d["hint"] = _T("Лицо не найдено: встаньте перед камерой")
                    else:
                        n += 1; vec = eng.embed(fr) if n % 2 == 0 else None; en.feed(P, vec)
                        dots = crop.copy()
                        for i in range(0, len(P), 3): cv2.circle(dots, (int(P[i][0] - x0), int(P[i][1])), 1, (255, 240, 225), -1, cv2.LINE_AA)
                        crop = cv2.addWeighted(dots, 0.55, crop, 0.45, 0); d.update(hint=en.hint, filled=list(en.filled), step=en.step)
                bgra = cv2.cvtColor(crop, cv2.COLOR_BGR2BGRA); bgra = cv2.multiply(bgra, cv2.merge([mask] * 4), scale=1 / 255); bgra[:, :, 3] = mask      # premultiplied
                d["img"] = QImage(bgra.data, side, side, side * 4, QImage.Format.Format_ARGB32_Premultiplied).copy()
                self.upd.emit(d)
                if en.done:
                    if not fc.save_templates(en.templates()): self.upd.emit({"status": "error", "hint": _T("Не сохранено: откройте Настройки и введите пароль ещё раз")}); return
                    self.upd.emit({"status": "done", "hint": _T("HyperID настроен"), "step": 3}); return
        finally: cap.release()

def run():
    import os
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QGuiApplication(sys.argv[:1])); app.setApplicationName("hyperfaceid")
    cam = Cam(); eng = QQmlApplicationEngine(); eng.addImageProvider("cam", cam)
    be = Backend(cam); eng.rootContext().setContextProperty("backend", be)
    eng.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Enroll.qml"))))
    if not eng.rootObjects(): return 1
    rc = app.exec(); be.stop(); return rc
