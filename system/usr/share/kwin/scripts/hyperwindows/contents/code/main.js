"use strict";
var SVC = "org.hyperos.Dock", PATH = "/Dock", IFACE = "org.hyperos.Dock";
function ok(w) { return w && w.normalWindow && !w.skipTaskbar && !w.specialWindow; }
function onCur(w) {
    try { if (w.onAllDesktops) return true; var d = w.desktops || []; if (!d.length) return true; for (var i = 0; i < d.length; i++) if (d[i] === workspace.currentDesktop) return true; return false; }
    catch (e) { return true; }
}
function geo(w) { var g = w.frameGeometry; return g ? { x: Math.round(g.x), y: Math.round(g.y), gw: Math.round(g.width), gh: Math.round(g.height) } : { x: 0, y: 0, gw: 0, gh: 0 }; }
function rec(w) {
    var g = geo(w);
    return { x: g.x, y: g.y, gw: g.gw, gh: g.gh, cur: onCur(w), id: String(w.internalId), df: String(w.desktopFileName || ""), cls: String(w.resourceClass || ""),
             name: String(w.resourceName || ""), cap: String(w.caption || ""), min: !!w.minimized,
             act: workspace.activeWindow === w, full: !!(w.fullScreen || (w.frameGeometry && workspace.clientArea && w.frameGeometry.height >= workspace.virtualScreenSize.height && w.noBorder)) };
}
function push(exclude) {
    var out = [], list = workspace.stackingOrder || workspace.windowList();
    for (var i = 0; i < list.length; i++)
        if (ok(list[i]) && list[i] !== exclude) out.push(rec(list[i]));
    callDBus(SVC, PATH, IFACE, "Windows", JSON.stringify(out));
}
var lastGeoPush = 0;
function pushGeo() { var n = Date.now(); if (n - lastGeoPush < 150) return; lastGeoPush = n; push(); }
var hooked = {};
function hook(w) {
    var id = String(w.internalId);
    if (hooked[id]) return;
    hooked[id] = true;
    w.minimizedChanged.connect(function () { push(); });
    w.desktopFileNameChanged.connect(function () { push(); });
    w.fullScreenChanged.connect(function () { push(); });
    if (w.frameGeometryChanged) w.frameGeometryChanged.connect(pushGeo);
    if (w.interactiveMoveResizeFinished) w.interactiveMoveResizeFinished.connect(function () { push(); });
    if (w.desktopsChanged) w.desktopsChanged.connect(function () { push(); });
}
workspace.windowAdded.connect(function (w) { hook(w); push(); });
workspace.windowRemoved.connect(function (w) { push(w); });
workspace.windowActivated.connect(function () { push(); });
var all = workspace.windowList();
for (var i = 0; i < all.length; i++) hook(all[i]);
push();

workspace.currentDesktopChanged.connect(function () { push(); });

var dockTop = 0, clamping = false;
function askDock() { callDBus(SVC, PATH, IFACE, "DockTop", function (v) { var n = Number(v) || 0; if (n !== dockTop) { dockTop = n; fitAll(); } }); }
function fit(w) {
    if (!dockTop || clamping || !ok(w) || w.fullScreen || w.minimized) return;
    var g = w.frameGeometry; if (!g) return;
    var maxed = (w.maximizeMode === 3) || (w.maximizedHorizontally && w.maximizedVertically);
    var area = workspace.clientArea(KWin.MaximizeArea, w);
    if (!maxed && g.y + g.height <= dockTop) return;
    if (!maxed && g.height <= area.height - (area.y + area.height - dockTop)) { }
    var nh = Math.max(200, dockTop - g.y);
    if (g.y + g.height <= dockTop || nh >= g.height) return;
    clamping = true;
    try { w.frameGeometry = Qt.rect(g.x, g.y, g.width, nh); } catch (e) {}
    clamping = false;
}
function fitAll() { var l = workspace.windowList(); for (var i = 0; i < l.length; i++) if (ok(l[i]) && (l[i].maximizeMode === 3 || l[i].maximizedVertically)) fit(l[i]); }
workspace.windowActivated.connect(function (w) { askDock(); if (w) fit(w); });
workspace.windowAdded.connect(function (w) { askDock(); if (w.maximizedChanged) w.maximizedChanged.connect(function () { fit(w); }); });
var ml = workspace.windowList(); for (var j = 0; j < ml.length; j++) (function (w) { if (w.maximizedChanged) w.maximizedChanged.connect(function () { fit(w); }); })(ml[j]);
askDock();

workspace.windowActivated.connect(function (a) {
    if (!a) return;
    var pop = ["hyperspotlight", "hypercontrol"], c = String(a.resourceClass).toLowerCase();
    var l = workspace.windowList();
    for (var i = 0; i < l.length; i++) { var k = String(l[i].resourceClass).toLowerCase(); if (pop.indexOf(k) >= 0 && k !== c) l[i].closeWindow(); }
});
