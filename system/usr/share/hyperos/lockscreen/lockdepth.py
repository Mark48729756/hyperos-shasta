#!/usr/bin/env python3
"""Эффект глубины экрана блокировки: отделяет передний план обоев от фона.
lockdepth.py cut <картинка> <передний план.png> <обои.jpg>   вырезает передний план и печатает JSON с оценкой
lockdepth.py fit <передний план.png> <стиль>   печатает JSON: не закрывает ли он время при этом стиле часов
Человек на снимке: контур лица, волос и одежды находит модель MediaPipe (models/people.tflite), она работает на самом компьютере, снимок никуда не уходит.
Пейзаж: фоном считается то, что похоже на верх картинки, передним планом то, что растёт снизу. Если разделить уверенно не вышло, эффект не включается."""
import json, sys
from pathlib import Path
import cv2
import numpy as np

W, H = 1920, 1080
RECT = {"helv": (.345, .165, .655, .303), "round": (.345, .165, .655, .303), "space": (.31, .165, .69, .303), "book": (.345, .165, .655, .303), "neon": (.30, .165, .70, .303), "two": (.42, .165, .58, .461)}

def cover(img):
    """Кадрирование как у Image.PreserveAspectCrop."""
    h, w = img.shape[:2]; k = max(W / w, H / h); img = cv2.resize(img, (max(W, round(w * k)), max(H, round(h * k))), interpolation=cv2.INTER_AREA if k < 1 else cv2.INTER_CUBIC)
    y, x = (img.shape[0] - H) // 2, (img.shape[1] - W) // 2
    return img[y:y + H, x:x + W]

def keep(mask, row):
    """Оставляет только области, которые касаются нужного края (row: 0 верх, -1 низ)."""
    n, lab = cv2.connectedComponents(mask.astype(np.uint8), connectivity=4); ids = np.unique(lab[row][mask[row]])
    return np.isin(lab, ids[ids > 0])

def split(sm, lab, k, start):
    """Одна попытка разделить картинку: start - строка, ниже которой скорее передний план."""
    m = np.full(sm.shape[:2], cv2.GC_PR_BGD, np.uint8); m[:40] = cv2.GC_BGD; m[start:] = cv2.GC_PR_FGD; m[318:] = cv2.GC_FGD
    try: cv2.grabCut(sm, m, None, np.zeros((1, 65)), np.zeros((1, 65)), 5, cv2.GC_INIT_WITH_MASK)
    except cv2.error: return 0.0, None
    fg = keep((m == cv2.GC_FGD) | (m == cv2.GC_PR_FGD), -1); fg = ~keep(~fg, 0)
    fg = cv2.morphologyEx(cv2.morphologyEx(fg.astype(np.uint8), cv2.MORPH_OPEN, k), cv2.MORPH_CLOSE, k)
    if not .06 < fg.mean() < .90: return 0.0, fg
    inn = cv2.erode(fg, k, iterations=3); out = 1 - cv2.dilate(fg, k, iterations=3)
    edge = cv2.morphologyEx(fg, cv2.MORPH_GRADIENT, k) > 0; edge[:3] = edge[-3:] = False; edge[:, :3] = edge[:, -3:] = False
    def side(a): a = a.astype(np.float32); d = cv2.blur(a, (25, 25)); return cv2.blur(lab * a[..., None], (25, 25)) / np.maximum(d, 1e-3)[..., None], d > .02
    (a, oa), (b, ob) = side(inn), side(out); z = edge & oa & ob
    return (float(np.percentile(np.linalg.norm(a - b, axis=2)[z], 30)) if z.sum() > 50 else 0.0), fg

def refine(guide, mask, r, eps):
    """Управляемый фильтр: грубый контур модели прижимается к настоящим краям на снимке (волосы, плечи)."""
    I = cv2.cvtColor(guide, cv2.COLOR_BGR2GRAY).astype(np.float32) / 255; p = mask.astype(np.float32); box = lambda x: cv2.blur(x, (r, r))
    mi, mp = box(I), box(p); a = (box(I * p) - mi * mp) / (box(I * I) - mi * mi + eps); b = mp - a * mi
    return np.clip(box(a) * I + box(b), 0, 1)

def people(img):
    """Маска людей 0..1 в размере картинки или None. Считаем два раза, целиком и крупно вокруг найденного человека: так контур точнее."""
    model = Path(__file__).resolve().parent / "models/people.tflite"
    if not model.is_file(): return None
    sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "faceid"))
    try:
        import faceid_core; mp = faceid_core.import_mediapipe()
        from mediapipe.tasks import python as mpt
        from mediapipe.tasks.python import vision as v
        seg = v.ImageSegmenter.create_from_options(v.ImageSegmenterOptions(base_options=mpt.BaseOptions(model_asset_path=str(model)), output_confidence_masks=True))
    except Exception: return None
    def run(a):
        r = seg.segment(mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(a[:, :, ::-1]))); c = [np.squeeze(m.numpy_view()) for m in r.confidence_masks]
        return cv2.resize(1 - c[0], (a.shape[1], a.shape[0]), interpolation=cv2.INTER_CUBIC), cv2.resize(np.maximum(c[1], c[3]), (a.shape[1], a.shape[0]))
    h, w = img.shape[:2]; m, head = run(img); on = (m > .5).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(on)
    if n < 2: return None
    i = 1 + int(np.argmax(st[1:, 4])); x, y, bw, bh, area = st[i]
    if area < .025 * h * w or (head > .5).sum() < .002 * h * w: return None
    q = int(max(bw, bh) * .12); x0, y0, x1, y1 = max(0, x - q), max(0, y - q), min(w, x + bw + q), min(h, y + bh + q)
    if (x1 - x0) * (y1 - y0) < .7 * h * w: z = np.zeros_like(m); z[y0:y1, x0:x1] = run(img[y0:y1, x0:x1])[0]; m = np.where(z > 0, .3 * m + .7 * z, m * .3)
    big = [j for j in range(1, n) if st[j][4] > area * .12]; m = m * cv2.dilate(np.isin(lab, big).astype(np.uint8), np.ones((9, 9), np.uint8))
    return np.clip(m, 0, 1)

def crop_for(img, mask):
    """Кадр 16:9. Высокий снимок двигаем так, чтобы макушка оказалась под часами, а не на них."""
    h, w = img.shape[:2]; ch = min(h, round(w * 9 / 16)); cw = min(w, round(h * 16 / 9)); y = (h - ch) // 2; x = (w - cw) // 2
    if mask is not None:
        rows = np.where((mask > .5).mean(axis=1) > .01)[0]; cols = np.where((mask > .5).mean(axis=0) > .01)[0]
        if len(rows) and ch < h: y = int(np.clip(rows[0] - .27 * ch, 0, h - ch))
        if len(cols) and cw < w: x = int(np.clip((cols[0] + cols[-1]) / 2 - cw / 2, 0, w - cw))
    return x, y, cw, ch

def save(path, img, *opt):
    ok, buf = cv2.imencode(path[path.rindex("."):], img, list(opt)); buf.tofile(path)

def cut(src, dst, wall=""):
    img = cv2.imdecode(np.fromfile(src, np.uint8), cv2.IMREAD_COLOR)
    if img is None: return {"ok": False, "why": "read"}
    k = 2560 / img.shape[1]
    if k < 1 and img.shape[0] * k >= 1440: img = cv2.resize(img, None, fx=k, fy=k, interpolation=cv2.INTER_AREA)
    sm = cv2.resize(img, None, fx=min(1, 960 / max(img.shape[:2])), fy=min(1, 960 / max(img.shape[:2])), interpolation=cv2.INTER_AREA); pm = people(sm)
    if pm is not None:
        pm = refine(sm, pm, 9, 2e-4); f = img.shape[1] / sm.shape[1]; x, y, cw, ch = (round(v * f) for v in crop_for(sm, pm)); full = cv2.resize(pm, (img.shape[1], img.shape[0]), interpolation=cv2.INTER_CUBIC)
        back = img[y:y + ch, x:x + cw]; al = cv2.resize(full[y:y + ch, x:x + cw], (W, H), interpolation=cv2.INTER_AREA); big = cv2.resize(back, (W, H), interpolation=cv2.INTER_AREA)
        al = np.clip((al - .5) * 2.2 + .5, 0, 1)
        save(dst, np.dstack([big, (al * 255).astype(np.uint8)]), cv2.IMWRITE_PNG_COMPRESSION, 7)
        if wall: save(wall, back, cv2.IMWRITE_JPEG_QUALITY, 93)
        return {"ok": True, "who": "person", "share": round(float((al > .5).mean()), 3)}
    big = cover(img); sm = cv2.bilateralFilter(cv2.resize(big, (640, 360), interpolation=cv2.INTER_AREA), 7, 40, 7); lab = cv2.cvtColor(sm, cv2.COLOR_BGR2LAB).astype(np.float32)
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)); sure, fg = 0.0, None
    for start in (150, 100, 210):
        n, g = split(sm, lab, k, start)
        if n > sure: sure, fg = n, g
        if sure > 20: break
    if fg is None or sure < 9: return {"ok": False, "why": "split", "sure": round(sure, 1)}
    al = cv2.resize(cv2.GaussianBlur(fg.astype(np.float32), (0, 0), 1.6), (W, H), interpolation=cv2.INTER_CUBIC); al = np.clip((al - .5) * 5.5 + .42, 0, 1)
    save(dst, np.dstack([big, (al * 255).astype(np.uint8)]), cv2.IMWRITE_PNG_COMPRESSION, 7)
    return {"ok": True, "who": "scene", "share": round(float(fg.mean()), 3), "sure": round(sure, 1)}

def fit(png, style):
    """Место часов: dy - насколько опустить (доля высоты), чтобы передний план слегка касался цифр, но время читалось."""
    im = cv2.imdecode(np.fromfile(png, np.uint8), cv2.IMREAD_UNCHANGED)
    if im is None or im.ndim != 3 or im.shape[2] != 4: return {"ok": False, "why": "read", "dy": 0}
    x0, y0, x1, y1 = RECT.get(style, RECT["helv"]); h, w = im.shape[:2]; best = None
    for i in range(0, 4 if style == "two" else 15):
        d = i / 100; r = im[int((y0 + d) * h):int((y1 + d) * h), int(x0 * w):int(x1 * w), 3] / 255.0
        total = float(r.mean())
        good = True
        for row in np.array_split(r, 2 if style == "two" else 1, axis=0):
            worst = max(float(c.mean()) for c in np.array_split(row, 2 if style == "two" else 5, axis=1)); upper = float(row[:len(row) // 2].mean()); good = good and row.mean() <= .28 and worst <= .36 and upper <= .12
        if i == 0 and not good: return {"ok": False, "why": "cover", "total": round(total, 3), "dy": 0}
        if not good: break
        if best is None or abs(total - .13) < abs(best[0] - .13): best = (total, d)
    if best[0] < .02: return {"ok": True, "why": "apart", "total": round(best[0], 3), "dy": 0}
    return {"ok": True, "why": "", "total": round(best[0], 3), "dy": best[1]}

if __name__ == "__main__":
    print(json.dumps(cut(*sys.argv[2:5]) if sys.argv[1] == "cut" else fit(*sys.argv[2:4])))
