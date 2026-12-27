#!/usr/bin/env python3
"""Окна «Открыть» и «Сохранить» для браузера и других программ (xdg-desktop-portal) показывает наш Проводник.
Программа просит портал, портал зовёт эту службу, она запускает hyperfinder.py --pick и возвращает выбранные пути. Без дела выключается сама."""
import json, subprocess, sys
from pathlib import Path
import gi
gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

FINDER = str(Path(__file__).resolve().parent.parent / "apps/finder/hyperfinder.py")
A = '<arg type="{}" name="{}" direction="{}"/>'
def method(n): return f'<method name="{n}">' + "".join(A.format(t, a, "in") for t, a in (("o", "handle"), ("s", "app_id"), ("s", "parent_window"), ("s", "title"), ("a{sv}", "options"))) + A.format("u", "response", "out") + A.format("a{sv}", "results", "out") + "</method>"
XML = "<node><interface name='org.freedesktop.impl.portal.FileChooser'>" + method("OpenFile") + method("SaveFile") + method("SaveFiles") + "<property name='version' type='u' access='read'/></interface></node>"
REQ = "<node><interface name='org.freedesktop.impl.portal.Request'><method name='Close'/></interface></node>"
loop = GLib.MainLoop(); live = 0; idle = 0

def path(v):
    try: return bytes(v).rstrip(b"\0").decode()
    except Exception: return ""
def rest():
    global idle
    if idle: GLib.source_remove(idle)
    idle = GLib.timeout_add_seconds(90, lambda: (loop.quit(), False)[1] if live == 0 else True)

def call(con, sender, opath, iface, name, params, inv):
    global live
    handle, app_id, parent, title, o = params.unpack(); live += 1; rest()
    ask = {"mode": {"OpenFile": "dir" if o.get("directory") else "open", "SaveFile": "save", "SaveFiles": "dir"}[name], "multiple": bool(o.get("multiple")), "title": title, "accept": str(o.get("accept_label") or "").replace("_", ""),
           "folder": path(o.get("current_folder") or []), "name": o.get("current_name") or "", "filters": [{"name": n, "rules": [[int(k), v] for k, v in r]} for n, r in (o.get("filters") or [])]}
    f = path(o.get("current_file") or [])
    if f: ask["folder"], ask["name"] = str(Path(f).parent), Path(f).name
    names = [path(x) for x in (o.get("files") or [])]; done = {"v": False}
    p = Gio.Subprocess.new([sys.executable, FINDER, "--pick"], Gio.SubprocessFlags.STDIN_PIPE | Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE)
    def closed(*a): p.force_exit(); a[-1].return_value(None)
    try: rid = con.register_object(handle, Gio.DBusNodeInfo.new_for_xml(REQ).interfaces[0], closed, None, None)
    except GLib.Error: rid = 0
    def ready(pr, res):
        global live
        if done["v"]: return
        done["v"] = True; live -= 1; out = []
        try: out = json.loads(pr.communicate_utf8_finish(res)[1] or "[]")
        except Exception: pass
        if rid: con.unregister_object(rid)
        if names and out: out = [str(Path(out[0]) / Path(n).name) for n in names]
        r = {"uris": GLib.Variant("as", [Path(x).as_uri() for x in out])} if out else {}
        if out and name == "OpenFile": r["writable"] = GLib.Variant("b", True)
        inv.return_value(GLib.Variant("(ua{sv})", (0 if out else 1, r))); rest()
    p.communicate_utf8_async(json.dumps(ask), None, ready)

def on_bus(con, name): con.register_object("/org/freedesktop/portal/desktop", Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0], call, lambda *a: GLib.Variant("u", 4), None)
Gio.bus_own_name(Gio.BusType.SESSION, "org.freedesktop.impl.portal.desktop.hyperos", Gio.BusNameOwnerFlags.NONE, on_bus, None, lambda *a: loop.quit()); rest(); loop.run()
