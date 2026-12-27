"""brightness_ddc.py soft|monitor [файл]: кто меняет яркость настольного монитора - KWin или сам монитор по DDC/CI.
Запускается до KWin: он запоминает прежний способ в kwinoutputconfig.json и сам на другой не переходит."""
import json, os, sys
from pathlib import Path

def convert(data, soft):
    n = 0
    for part in data if isinstance(data, list) else []:
        if part.get("name") != "outputs": continue
        for o in part.get("data") or []:
            if not o.get("detectedDdcCi") or str(o.get("connectorName", "")).startswith(("eDP", "LVDS", "DSI")): continue
            want = {"allowDdcCi": not soft, "allowSdrSoftwareBrightness": soft}
            if any(o.get(k) is not v for k, v in want.items()): o.update(want); o["brightness"] = 1.0; n += 1
    return n

if __name__ == "__main__":
    f = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "kwinoutputconfig.json"
    try: d = json.loads(f.read_text())
    except (OSError, ValueError): sys.exit(0)
    if convert(d, sys.argv[1:2] != ["monitor"]):
        t = f.with_suffix(".hy"); t.write_text(json.dumps(d, indent=4)); os.replace(t, f)
