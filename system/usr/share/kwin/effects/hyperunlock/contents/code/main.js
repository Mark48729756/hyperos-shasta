"use strict";
var D = animationTime(620);
function has(w, s) { return String(w.windowClass).toLowerCase().indexOf(s) >= 0; }
function play() {
    var l = effects.stackingOrder, W = effects.virtualScreenSize.width, H = effects.virtualScreenSize.height, n = 0;
    for (var i = 0; i < l.length; i++) {
        var w = l[i];
        if (!w.visible || w.minimized || w.deleted) continue;
        if (has(w, "ksplashqml") && !w.desktopWindow) continue;
        var a = [], g = w.geometry, curve = QEasingCurve.OutQuint, delay = 0;
        if (w.desktopWindow || has(w, "ksplashqml")) a.push({ type: Effect.Scale, from: 1.16, to: 1.0 });
        else if (has(w, "hyperdock")) a.push({ type: Effect.Translation, from: { value1: 0, value2: 170 }, to: { value1: 0, value2: 0 } });
        else if (w.dock) a.push({ type: Effect.Translation, from: { value1: 0, value2: -g.height - 12 }, to: { value1: 0, value2: 0 } });
        else {
            var dx = (g.x + g.width / 2 - W / 2) * 0.45, dy = (g.y + g.height / 2 - H / 2) * 0.45;
            delay = Math.min(140, 35 * n++);
            a.push({ type: Effect.Scale, from: 1.45, to: 1.0 });
            a.push({ type: Effect.Translation, from: { value1: dx, value2: dy }, to: { value1: 0, value2: 0 } });
            a.push({ type: Effect.Opacity, from: 0.0, to: 1.0, duration: D * 0.45, curve: QEasingCurve.OutQuad });
        }
        animate({ window: w, duration: D, delay: delay, curve: curve, animations: a });
    }
}
effects.screenLockingChanged.connect(function (locked) { if (!locked) play(); });
