"""Живые обои: ролик готовится один раз (без звука, до 1440p и 30 кадров, стык петли сглажен), поэтому потом почти не нагружает компьютер."""
import json, os, re, shutil, subprocess, time
from pathlib import Path
DIR = Path.home() / ".local/share/hyperos/live"
EXT = {".mp4", ".m4v", ".mkv", ".webm", ".mov", ".avi", ".gif"}
MAX = 60
class Bad(Exception): pass

def items():
    out = []
    for d in sorted(DIR.glob("*"), key=lambda d: -d.stat().st_mtime) if DIR.is_dir() else []:
        if (d / "video.mp4").is_file() and (d / "poster.jpg").is_file(): out.append({"name": d.name, "path": str(d / "poster.jpg"), "live": str(d / "video.mp4")})
    return out

def video_of(poster):
    """Ролик, к которому относится эта картинка, или пустая строка."""
    v = Path(poster).with_name("video.mp4"); return str(v) if Path(poster).name == "poster.jpg" and v.is_file() else ""

def add(src, progress=lambda p: None, stop=lambda: False):
    src = Path(src)
    try: j = json.loads(subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height,avg_frame_rate:format=duration", "-of", "json", str(src)], capture_output=True, text=True, timeout=30).stdout); s = j["streams"][0]; w, h = int(s["width"]), int(s["height"]); dur = float(j["format"].get("duration") or 0)
    except Exception: raise Bad()
    if min(w, h) < 16 or dur < .3: raise Bad()
    d = min(dur, MAX); name = re.sub(r"[/\x00]", " ", src.stem).strip(" .")[:60] or "Видео"; DIR.mkdir(parents=True, exist_ok=True); out = DIR / name; i = 2
    while out.exists(): out = DIR / f"{name} {i}"; i += 1
    tmp = DIR / f".{os.getpid()}-{time.monotonic_ns()}"; tmp.mkdir()
    fmt = "fps=30,scale=w='min(2560,iw)':h='min(1440,ih)':force_original_aspect_ratio=decrease:force_divisible_by=2,setsar=1,format=yuv420p"
    x = 1.0 if d >= 6 else 0
    f = f"[0:v]trim=0:{d:.3f},setpts=PTS-STARTPTS,{fmt},split[a][b];[a]trim={x},setpts=PTS-STARTPTS[m];[b]trim=0:{x},setpts=PTS-STARTPTS[s];[m][s]xfade=transition=fade:duration={x}:offset={d - 2 * x:.3f}[v]" if x else f"[0:v]trim=0:{d:.3f},setpts=PTS-STARTPTS,{fmt}[v]"
    try:
        p = subprocess.Popen(["nice", "-n", "10", "ffmpeg", "-y", "-loglevel", "error", "-progress", "pipe:1", "-t", f"{d + .5:.3f}", "-i", str(src), "-filter_complex", f, "-map", "[v]", "-an", "-sn", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-profile:v", "high", "-preset", "veryfast", "-crf", "20", "-g", "60", "-movflags", "+faststart", str(tmp / "video.mp4")], stdout=subprocess.PIPE, stderr=subprocess.PIPE, stdin=subprocess.DEVNULL, text=True)
        for l in p.stdout:
            if stop(): p.kill(); p.wait(); return None
            if l.startswith("out_time_us="):
                try: progress(min(.99, int(l[12:]) / 1e6 / d))
                except ValueError: pass
        if p.wait(): raise Bad()
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(tmp / "video.mp4"), "-frames:v", "1", "-q:v", "2", str(tmp / "poster.jpg")], check=True, timeout=30, stdin=subprocess.DEVNULL)
        tmp.rename(out)
    except (OSError, subprocess.SubprocessError): raise Bad()
    finally: shutil.rmtree(tmp, ignore_errors=True)
    return {"name": out.name, "path": str(out / "poster.jpg"), "live": str(out / "video.mp4")}

def set_desktop(path, live=""):
    ok = _set(path, live)
    if ok: subprocess.Popen(["/bin/sh", "-c", "sleep 1; exec /usr/local/bin/hyper-panel apply"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    return ok

def _set(path, live=""):
    """Ставит обои на все рабочие столы. live - ролик, path - его первый кадр или обычная картинка."""
    if not live: return subprocess.run(["plasma-apply-wallpaperimage", path], capture_output=True, timeout=20).returncode == 0
    js = "for (const d of desktops()) { d.wallpaperPlugin = 'org.hyperos.live'; d.currentConfigGroup = ['Wallpaper', 'org.hyperos.live', 'General']; d.writeConfig('Poster', %s); d.writeConfig('Video', %s); d.reloadConfig() }" % (json.dumps(path), json.dumps(live))
    return subprocess.run(["qdbus6", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell.evaluateScript", js], capture_output=True, timeout=20).returncode == 0
