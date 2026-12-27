"use strict";
var hyperGenie = {
    duration: animationTime(480),
    icons: [],
    loadConfig: function () {
        hyperGenie.duration = animationTime(480);
        var s = String(effect.readConfig("icons", "") || ""), out = [];
        s.split("~").forEach(function (rec) {
            var f = rec.split("|");
            if (f.length < 6) return;
            out.push({ id: f[0].toLowerCase(), exec: f[1].toLowerCase(),
                       x: parseFloat(f[2]), y: parseFloat(f[3]), width: parseFloat(f[4]), height: parseFloat(f[5]) });
        });
        hyperGenie.icons = out;
    },
    norm: function (v) { return String(v || "").toLowerCase().replace(/\.desktop$/, ""); },
    iconFor: function (window) {
        var names = [hyperGenie.norm(window.desktopFileName), hyperGenie.norm(window.resourceClass), hyperGenie.norm(window.resourceName)];
        for (var i = 0; i < hyperGenie.icons.length; ++i) {
            var ic = hyperGenie.icons[i], last = ic.id.split(".").pop();
            for (var j = 0; j < names.length; ++j) {
                var n = names[j];
                if (!n) continue;
                if (n === ic.id || n === last || n === ic.exec || (ic.exec && n.indexOf(ic.exec) === 0)) return ic;
            }
        }
        return null;
    },
    dockRect: function () {
        var list = effects.stackingOrder;
        for (var i = 0; i < list.length; ++i) {
            var w = list[i];
            if (String(w.windowClass || "").toLowerCase().indexOf("hyperdock") >= 0) {
                var g = w.geometry;
                return { x: g.x + g.width / 2 - 24, y: g.y + g.height - 70, width: 48, height: 48 };
            }
        }
        return null;
    },
    targetRect: function (window) {
        var r = window.iconGeometry;
        if (r && r.width > 0 && r.height > 0) return r;
        var ic = hyperGenie.iconFor(window);
        if (ic) return ic;
        var dr = hyperGenie.dockRect();
        if (dr) return dr;
        var sg = effects.virtualScreenGeometry, wg = window.geometry;
        return { x: wg.x + wg.width / 2 - 24, y: sg.y + sg.height - 70, width: 48, height: 48 };
    },
    run: function (window, minimize) {
        if (effects.hasActiveFullScreenEffect) return;
        if (!window.normalWindow && !window.dialog) return;
        var t = hyperGenie.targetRect(window), g = window.geometry;
        var dx = (t.x + t.width / 2) - (g.x + g.width / 2), dy = (t.y + t.height / 2) - (g.y + g.height / 2);
        var D = hyperGenie.duration;
        if (window.minimizeAnimation) { cancel(window.minimizeAnimation); delete window.minimizeAnimation; }
        if (window.unminimizeAnimation) { cancel(window.unminimizeAnimation); delete window.unminimizeAnimation; }
        var anim = animate({
            window: window,
            duration: D,
            curve: minimize ? QEasingCurve.InCubic : QEasingCurve.OutCubic,
            animations: [
                { type: Effect.Translation,
                  from: { value1: minimize ? 0.0 : dx, value2: minimize ? 0.0 : dy },
                  to:   { value1: minimize ? dx : 0.0, value2: minimize ? dy : 0.0 } },
                { type: Effect.Scale, curve: minimize ? QEasingCurve.OutQuad : QEasingCurve.InQuad,
                  from: { value1: minimize ? 1.0 : 0.12, value2: minimize ? 1.0 : 0.05 },
                  to:   { value1: minimize ? 0.12 : 1.0, value2: minimize ? 0.05 : 1.0 } },
                { type: Effect.Opacity, delay: minimize ? Math.round(D * 0.65) : 0, duration: Math.round(D * 0.35),
                  curve: QEasingCurve.Linear,
                  from: minimize ? 1.0 : 0.0, to: minimize ? 0.0 : 1.0 }
            ]
        });
        if (minimize) window.minimizeAnimation = anim; else window.unminimizeAnimation = anim;
    },
    slotMinimized: function (window) { hyperGenie.run(window, true); },
    slotUnminimized: function (window) { hyperGenie.run(window, false); },
    init: function () {
        hyperGenie.loadConfig();
        effect.configChanged.connect(hyperGenie.loadConfig);
        effects.windowMinimized.connect(hyperGenie.slotMinimized);
        effects.windowUnminimized.connect(hyperGenie.slotUnminimized);
    }
};
hyperGenie.init();
