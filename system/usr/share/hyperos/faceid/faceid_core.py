"""Ядро FaceID HyperOS: камера, распознавание лица, живость (не фото/не экран телефона), хранилище шаблонов.

Только обычная RGB-камера (ИК-проектора нет), поэтому защита программная:
  * личность: YuNet (поиск лица) + SFace (вектор 128) из OpenCV, шаблоны хранит служба hyper-applockd в /var/lib/hyperos/faceid: читать своё можно, менять только после пароля;
  * «3D-маска»: сетка лица MediaPipe (478 точек) + проверка ПЛОСКОСТИ: у фото/экрана все точки при повороте головы
    двигаются как одна плоскость (гомография), у живого лица нос/скулы/лоб сдвигаются по-разному;
  * живость: моргание и случайное задание (повернуть голову влево/вправо), которое заранее записанное видео знать не может.
Зависимости ставит hyper-faceid-setup в /opt/hyperos/faceid-venv (opencv-python-headless, mediapipe, numpy)."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), ".."))); from i18n import _T
import base64, glob, json, math, os, random, time
from pathlib import Path

HERE = Path(__file__).resolve().parent
MODELS = HERE / "models"
DATA = Path("/var/lib/hyperos/faceid") / str(os.getuid())
CFG_FILE, TPL_FILE = DATA / "config.json", DATA / "templates.bin"
DEFAULTS = {"enabled": True, "strict": True, "threshold": 0.42, "timeout": 9.0, "max_tries": 5}

PLANAR_RES = 0.009
TURN = 0.12
EAR_CLOSED, EAR_OPEN = 0.19, 0.24
RIGHT_EYE, LEFT_EYE = (33, 160, 158, 133, 153, 144), (362, 385, 387, 263, 373, 380)
STABLE = [10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288, 397, 365, 379, 378, 400, 377, 152, 148, 176, 149,
          150, 136, 172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109, 1, 2, 4, 5, 6, 19, 94, 168, 195, 197,
          33, 133, 362, 263, 61, 291, 0, 17, 105, 66, 334, 296]

def load_cfg():
    """Порог и время попытки зашиты в программу; из настроек берём только включение и строгость."""
    c = dict(DEFAULTS)
    try: d = json.loads(CFG_FILE.read_text()); c.update({k: bool(d[k]) for k in ("enabled", "strict") if k in d})
    except Exception: pass
    return c

def ask(**q):
    """Изменить что-то может только служба, и для записи лица ей нужен недавно введённый пароль (раздел Настроек)."""
    p = str(HERE.parent / "gate"); sys.path.insert(0, p) if p not in sys.path else None
    import lockclient; return bool((lockclient.call(10, cmd="face-set", app="settings", **q) or {}).get("ok"))

def save_cfg(c): return ask(enabled=bool(c["enabled"]), strict=bool(c["strict"]))

def enrolled():
    try: return TPL_FILE.stat().st_size > 0
    except OSError: return False

def unpack(b):
    import numpy as np
    a = np.frombuffer(b, "<f4"); a = a[:len(a) // 128 * 128].reshape(-1, 128); return a[np.isfinite(a).all(axis=1)]

def load_templates():
    try: return unpack(TPL_FILE.read_bytes())
    except OSError: return unpack(b"")

def save_templates(arr): return ask(faces=base64.b64encode(arr.astype("<f4").tobytes()).decode(), enabled=True)

def remove_templates(): return ask(remove=True)

def has_camera():
    return bool(glob.glob("/dev/video*"))

CAM_FILE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "hyperos" / "camera"

def open_camera():
    """Первая камера, которая реально отдаёт кадры (часть /dev/video* - служебные узлы). Какая сработала, запоминаем: в следующий раз начинаем с неё.
    Сжатый поток MJPG и очередь из одного кадра: камера отвечает быстрее, а кадр всегда свежий."""
    import cv2
    nums = sorted(int("".join(c for c in p if c.isdigit()) or 0) for p in glob.glob("/dev/video*"))
    try: last = int(CAM_FILE.read_text())
    except Exception: last = -1
    for idx in sorted(nums, key=lambda i: (i != last, i)):
        cap = cv2.VideoCapture(idx, cv2.CAP_V4L2)
        if cap.isOpened():
            cap.set(cv2.CAP_PROP_FOURCC, cv2.VideoWriter_fourcc(*"MJPG")); cap.set(cv2.CAP_PROP_FRAME_WIDTH, 640); cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 480)
            cap.set(cv2.CAP_PROP_FPS, 30); cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
            ok, fr = cap.read()
            if ok and fr is not None:
                if idx != last:
                    try: CAM_FILE.parent.mkdir(parents=True, exist_ok=True); CAM_FILE.write_text(str(idx))
                    except OSError: pass
                return cap
        cap.release()
    return None

def yaw_pitch(P):
    """P: (N,2) пиксели зеркального кадра. yaw>0 = нос уехал вправо на экране, pitch>0 = вниз. В долях лица (~ -0.5..0.5)."""
    import numpy as np
    l, r, n, t, b = P[234], P[454], P[1], P[10], P[152]
    w = float(np.linalg.norm(r - l)) + 1e-6; h = float(np.linalg.norm(b - t)) + 1e-6
    return float((n[0] - (l[0] + r[0]) / 2) / w), float((n[1] - (t[1] + b[1]) / 2) / h)

def ear(P):
    import numpy as np
    def one(ix):
        a = [P[i] for i in ix]
        return (np.linalg.norm(a[1] - a[5]) + np.linalg.norm(a[2] - a[4])) / (2 * np.linalg.norm(a[0] - a[3]) + 1e-6)
    return float((one(RIGHT_EYE) + one(LEFT_EYE)) / 2)

def face_width(P):
    import numpy as np
    return float(np.linalg.norm(P[454] - P[234])) + 1e-6

def planarity_residual(A, B):
    """Подгоняем гомографию A->B по опорным точкам и возвращаем RMS остатка в долях ширины лица.
    Плоский предмет (фото, экран телефона) даёт ~шум сетки (<0.5%), живая голова при повороте - заметно больше."""
    import cv2, numpy as np
    a = A[STABLE].astype("float32"); b = B[STABLE].astype("float32")
    H, _ = cv2.findHomography(a, b, 0)
    if H is None: return 0.0
    q = cv2.perspectiveTransform(a.reshape(-1, 1, 2), H).reshape(-1, 2)
    return float(np.sqrt(np.mean(np.sum((q - b) ** 2, axis=1))) / face_width(B))

class Liveness:
    """Копит кадры сетки лица и решает, живой ли это человек. feed() вызывается на каждом кадре."""
    def __init__(self, strict=True, rng=None):
        self.strict = strict; self.t0 = time.monotonic(); rng = rng or random
        self.direction = rng.choice((-1, 1))
        self.poses = []
        self.blinked = False; self._open = False; self.turned = False; self.planar_max = 0.0
        self.base_yaw = None

    def feed(self, P):
        yaw, pitch = yaw_pitch(P); e = ear(P)
        if self.base_yaw is None: self.base_yaw = yaw
        if e > EAR_OPEN: self._open = True
        elif e < EAR_CLOSED and self._open: self.blinked = True; self._open = False
        if (yaw - self.base_yaw) * self.direction >= TURN: self.turned = True
        if not self.poses or abs(yaw - self.poses[-1][0]) + abs(pitch - self.poses[-1][1]) > 0.02:
            self.poses.append((yaw, pitch, P.copy()))
            self.poses = self.poses[-40:]
        if len(self.poses) >= 2:
            ref = min(self.poses, key=lambda s: s[0] + s[1] * 0.3)
            far = max(self.poses, key=lambda s: abs(s[0] - ref[0]) + abs(s[1] - ref[1]))
            if abs(far[0] - ref[0]) + abs(far[1] - ref[1]) >= 0.07:
                self.planar_max = max(self.planar_max, planarity_residual(ref[2], far[2]))
        return yaw, pitch, e

    @property
    def three_d(self): return self.planar_max >= PLANAR_RES
    @property
    def passed(self):
        if self.strict: return self.turned and self.three_d
        return self.blinked and (self.three_d or self.planar_max == 0.0)
    def prompt(self):
        if self.strict and not self.turned: return "left" if self.direction < 0 else "right"
        return ""

def import_mediapipe():
    """Импорт mediapipe, устойчивый к отсутствию звукового сервера.
    mediapipe.tasks.python.audio при импорте тянет sounddevice, а тот сразу вызывает Pa_Initialize().
    Без PulseAudio/PipeWire (chroot при сборке образа, экран входа до старта звуковой сессии, голый tty)
    это падает PortAudioError, хотя HyperID звук не нужен вообще: используется только vision.
    Если импорт упал именно из-за sounddevice, ставим на его место модуль, который честно бросает
    ошибку при ЛЮБОМ обращении к аудио (звук недоступен), и импортируем mediapipe повторно.
    Любая другая ошибка пробрасывается как есть."""
    import sys, traceback, types
    try:
        import mediapipe
        return mediapipe
    except Exception as e:
        if not any(os.path.basename(f.filename).startswith("sounddevice") for f in traceback.extract_tb(e.__traceback__)):
            raise
    for name in [m for m in sys.modules if m == "mediapipe" or m.startswith("mediapipe.") or m == "sounddevice"]:
        del sys.modules[name]
    class _NoAudio(types.ModuleType):
        def __getattr__(self, name):
            if name.startswith("__"): raise AttributeError(name)
            raise RuntimeError("звук недоступен (PortAudio не инициализирован): sounddevice.%s" % name)
    sys.modules["sounddevice"] = _NoAudio("sounddevice")
    import mediapipe
    return mediapipe

class Engine:
    def __init__(self):
        import cv2, numpy as np
        self.cv2, self.np = cv2, np
        det, rec = MODELS / "face_detection_yunet_2023mar.onnx", MODELS / "face_recognition_sface_2021dec.onnx"
        if not (det.exists() and rec.exists()): raise RuntimeError("Нет моделей лица: запустите hyper-faceid-setup")
        self.det = cv2.FaceDetectorYN.create(str(det), "", (640, 480), 0.8, 0.3, 5000)
        self.rec = cv2.FaceRecognizerSF.create(str(rec), "")
        self.mesh = self.landmarker = None
        try:
            mp = import_mediapipe()
            self.mp = mp
            try:
                self.mesh = mp.solutions.face_mesh.FaceMesh(max_num_faces=1, refine_landmarks=True, min_detection_confidence=0.6, min_tracking_confidence=0.6)
            except Exception:
                from mediapipe.tasks import python as mpt
                from mediapipe.tasks.python import vision as mpv
                task = MODELS / "face_landmarker.task"
                if not task.exists(): raise RuntimeError("нет модели face_landmarker.task")
                self.landmarker = mpv.FaceLandmarker.create_from_options(mpv.FaceLandmarkerOptions(
                    base_options=mpt.BaseOptions(model_asset_path=str(task)), running_mode=mpv.RunningMode.VIDEO,
                    num_faces=1, min_face_detection_confidence=0.6, min_face_presence_confidence=0.6, min_tracking_confidence=0.6))
        except Exception as e: raise RuntimeError("Нет MediaPipe: запустите hyper-faceid-setup (%s)" % e)

    def mesh_points(self, frame):
        h, w = frame.shape[:2]
        rgb = self.cv2.cvtColor(frame, self.cv2.COLOR_BGR2RGB)
        if self.landmarker is not None:
            self.ts = max(getattr(self, "ts", 0) + 1, int(time.monotonic() * 1000))
            r = self.landmarker.detect_for_video(self.mp.Image(image_format=self.mp.ImageFormat.SRGB, data=self.np.ascontiguousarray(rgb)), self.ts)
            if not r.face_landmarks: return None
            lm = r.face_landmarks[0]
        else:
            r = self.mesh.process(rgb)
            if not r.multi_face_landmarks: return None
            lm = r.multi_face_landmarks[0].landmark
        return self.np.array([(p.x * w, p.y * h) for p in lm], "float32")

    def embed(self, frame):
        """Вектор лица самого крупного лица или None."""
        h, w = frame.shape[:2]; self.det.setInputSize((w, h))
        _, faces = self.det.detect(frame)
        if faces is None or len(faces) == 0: return None
        f = max(faces, key=lambda r: r[2] * r[3])
        if f[2] < 70: return None
        v = self.rec.feature(self.rec.alignCrop(frame, f))[0]
        return v / (self.np.linalg.norm(v) + 1e-9)

    def similarity(self, v, templates):
        if len(templates) == 0: return 0.0
        s = templates @ v
        return float(self.np.mean(self.np.sort(s)[-3:]))

def grab(cap):
    ok, fr = cap.read()
    return self_flip(fr) if ok and fr is not None else None

def self_flip(fr):
    import cv2
    return cv2.flip(fr, 1)

SECTORS = 24
class Enroller:
    """Фаза 1: смотрим прямо. Фаза 2: водим головой по кругу (как в HyperID), сектора кольца загораются.
    Итог: нужно >= 16 из 24 секторов, моргание и подтверждённая «объёмность» (не плоская картинка)."""
    def __init__(self):
        self.centre = []; self.sector = {}; self.live = Liveness(strict=False); self.done = False; self.step = 0
        self.hint = _T("Посмотрите прямо в камеру"); self.filled = [False] * SECTORS
    def feed(self, P, vec):
        yaw, pitch, e = self.live.feed(P)
        if vec is not None:
            if abs(yaw) < 0.06 and abs(pitch) < 0.08 and len(self.centre) < 8: self.centre.append(vec)
            elif math.hypot(yaw, pitch) >= 0.07:
                s = int(((math.atan2(pitch, yaw) + math.pi) / (2 * math.pi)) * SECTORS) % SECTORS
                if s not in self.sector: self.sector[s] = vec; self.filled[s] = True
        n = sum(self.filled)
        self.step = 0 if len(self.centre) < 8 else 1 if n < 16 else 2
        if len(self.centre) < 8: self.hint = _T("Посмотрите прямо в камеру")
        elif n < 16: self.hint = _T("Медленно ведите головой по кругу")
        elif not self.live.blinked: self.hint = _T("Моргните")
        elif not self.live.three_d: self.hint = _T("Чуть сильнее поворачивайте голову")
        else: self.hint = _T("Готово"); self.done = True
        return n
    def templates(self):
        import numpy as np
        return np.array(self.centre + list(self.sector.values()), "float32")
