import QtQuick
import QtQuick.Window
import "../ui"

Window {
    id: w
    property var cfg: backend.settings
    property int base: cfg.size
    property bool mag: cfg.magnification
    property bool auto: cfg.autohide || backend.coveredByFullscreen
    property real sp: Math.max(0.3, Math.min(3, cfg.speed))
    property real maxScale: mag ? 1 + 1.4 * Math.max(0, Math.min(1, cfg.magStrength)) : 1.0
    property int gap: 6
    property real ptr: 0
    property real glide: 0
    readonly property real mx: ptr + glide
    NumberAnimation { id: glideA; target: w; property: "glide"; to: 0; duration: 160 / w.sp; easing.type: Easing.OutCubic }
    property bool ready: false
    property bool inside: false
    property string dragKey: ""
    property bool dragSep: false
    property string dragIcon: ""
    property bool dragOut: false
    property bool pendingSync: false
    property int dropIdx: -1
    readonly property bool dragging: dragKey !== ""
    readonly property bool settled: Math.abs(capsule.y - (height - capsule.height - 8)) < 2
    property real magAmt: (inside && mag && settled && !dragging && dropIdx < 0) ? 1 : 0
    Behavior on magAmt { NumberAnimation { duration: (inside ? 140 : 240) / sp; easing.type: Easing.OutCubic } }
    readonly property bool smoothX: ready && magAmt < 0.02 && (!inside || dragging)
    property bool shown: !auto
    onAutoChanged: { hide.stop(); if (auto) { if (!inside) shown = false } else shown = true }
    property int rev: 0
    property var bouncing: ({})
    property int hoverIdx: -1
    property string hoverName: ""
    function iconSrc(id, icon) {
        var st = (cfg.iconOverrides && cfg.iconOverrides[id]) || cfg.iconStyle || "auto"
        if (st === "auto") st = Qt.styleHints.colorScheme === Qt.ColorScheme.Dark ? "dark" : "default"
        return "image://theme/" + icon + "?" + st + "|" + (cfg.iconTint || "#0a84ff")
    }
    readonly property bool anyClear: { if (!backend.glassOn) return false; if (cfg.iconStyle === "clear") return true; var o = cfg.iconOverrides || {}; for (var k in o) if (o[k] === "clear") return true; return false }
    onAnyClearChanged: maskT.restart()
    function slotW(a) { return a.sep ? 14 : base }
    property real total: { var t = 0; for (var i = 0; i < backend.apps.length; i++) t += slotW(backend.apps[i]) + gap; return t - gap }
    readonly property int capH: base + 32
    readonly property real extra: mag ? base * (maxScale - 1) * 3 : 0
    readonly property real rowStart: (width - total) / 2
    function centerOf(i) {
        var x = rowStart
        for (var k = 0; k < i; k++) x += slotW(backend.apps[k]) + gap
        return x + slotW(backend.apps[i]) / 2
    }
    ListModel { id: lm }
    function keyOf(list) { var k = [], sc = 0; for (var i = 0; i < list.length; i++) k.push(list[i].sep ? "sep" + (sc++) : list[i].id); return k }
    function appIndex(key) { return keyOf(backend.apps).indexOf(key) }
    function sync(first) {
        if (dragging) { pendingSync = true; return }
        var list = backend.apps, keys = keyOf(list), want = {}, i, j
        for (i = 0; i < keys.length; i++) want[keys[i]] = true
        for (j = 0; j < lm.count; j++) if (!want[lm.get(j).key] && !lm.get(j).leaving) lm.setProperty(j, "leaving", true)
        var pos = 0, b = bouncing, ch = false
        for (i = 0; i < list.length; i++) {
            var a = list[i], k = keys[i], found = -1
            for (j = 0; j < lm.count; j++) if (lm.get(j).key === k && !lm.get(j).leaving) { found = j; break }
            var d = { key: k, sep: !!a.sep, aId: a.id, aName: a.name, aIcon: a.icon, aExec: a.exec, aRunning: !!a.running,
                      aPinned: !!a.pinned, aCanPin: !!a.canPin, aWins: a.wins || 0, leaving: false, isnew: false }
            if (found < 0) { d.isnew = !first; lm.insert(Math.min(pos, lm.count), d) }
            else { if (found !== pos) lm.move(found, pos, 1); lm.set(pos, d) }
            if (a.running && b[k]) { delete b[k]; ch = true }
            pos++
        }
        if (ch) bouncing = b
        rev++; purge.restart()
    }
    Timer { id: purge; interval: 340; onTriggered: { for (var j = lm.count - 1; j >= 0; j--) if (lm.get(j).leaving) lm.remove(j); w.rev++ } }
    Timer { id: bounceTimeout; interval: 15000; onTriggered: w.bouncing = ({}) }
    Connections { target: backend; function onChanged() { w.sync(false) } }
    function movableCount() { var n = 0; for (var i = 0; i < lm.count; i++) { var k = lm.get(i).key; if (k === "downloads" || k === "trash") break; n++ } return n }
    function curIndex(key) { for (var i = 0; i < lm.count; i++) if (lm.get(i).key === key && !lm.get(i).leaving) return i; return -1 }
    function beginDrag(key, sep, icon) { ctx.visible = false; dragSep = sep; dragIcon = icon; dragOut = false; dragKey = key }
    function nearDock(gx, gy) {
        return gx >= w.x + capsule.x - 30 && gx <= w.x + capsule.x + capsule.width + 30 && gy >= w.y + capsule.y - base * 0.7
    }
    function slotAt(gx) {
        var items = layout.items, lx = gx - w.x, t = 0, lim = movableCount()
        for (var i = 0; i < lim && i < items.length; i++) { if (lm.get(i).key === dragKey || lm.get(i).leaving) continue; if (lx > items[i].x + items[i].w / 2) t++ }
        return t
    }
    function moveDrag(gx, gy) {
        dragOut = !nearDock(gx, gy)
        if (dragOut) return
        var cur = curIndex(dragKey); if (cur < 0) return
        var t = Math.min(slotAt(gx), movableCount() - 1)
        if (t !== cur) lm.move(cur, t, 1)
        rev++
    }
    function endDrag(gx, gy) {
        var key = dragKey, out = !nearDock(gx, gy), cur = curIndex(key), d = cur >= 0 ? lm.get(cur) : null
        if (!d) { dragKey = ""; if (pendingSync) { pendingSync = false; sync(false) } return }
        if (out && (d.sep || d.aPinned)) {
            ghost.poof = true; poofT.restart()
            var id = d.sep ? "@sep" : d.aId
            dragKey = ""; pendingSync = false
            backend.removeFromDock(id, !d.sep)
            sync(false)
            return
        }
        if (out) { dragKey = ""; pendingSync = false; sync(false); return }
        var tokens = [], lim = movableCount()
        for (var i = 0; i < lim; i++) { var e = lm.get(i); if (!e.leaving) tokens.push(e.sep ? "sep" : e.aId) }
        dragKey = ""; pendingSync = false
        backend.setOrder(tokens)
        sync(false)
    }
    Timer { id: poofT; interval: 260; onTriggered: ghost.poof = false }
    function dropSlotKey(gx) {
        var items = layout.items, lx = gx - w.x, lim = movableCount()
        for (var i = 0; i < lim && i < items.length; i++) if (lx < items[i].x + items[i].w / 2) return i
        return lim
    }
    function erf(v) {
        var a = Math.abs(v), t = 1 / (1 + 0.3275911 * a)
        var y = 1 - ((((1.061405429 * t - 1.453152027) * t + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * Math.exp(-a * a)
        return v < 0 ? -y : y
    }
    property var layout: computeLayout()
    function computeLayout() {
        var n = lm.count, r = rev, sig = base * 1.05, i, T = 0, out = []
        for (i = 0; i < n; i++) T += (lm.get(i).sep ? 14 : base) + (i ? gap : 0)
        var u = (width - T) / 2, G = (maxScale - 1) * magAmt * sig * Math.sqrt(Math.PI / 2), q = sig * Math.SQRT2
        var x0 = u + G * erf((u - mx) / q), a = x0, b = x0
        for (i = 0; i < n; i++) {
            a = u + G * erf((u - mx) / q); u += lm.get(i).sep ? 14 : base
            b = u + G * erf((u - mx) / q); u += gap
            out.push({ x: a, w: b - a })
        }
        return { items: out, x: x0, T: b - x0 }
    }
    function openMenu(i, a) {
        ctx.app = a; ctx.idx = i
        ctx.x = Math.round(Math.max(w.x, Math.min(w.x + w.width - ctx.width, w.x + centerOf(i) - ctx.width / 2)))
        ctx.y = Math.round(w.y + (w.height - capH - 8) - ctx.height - 6)
        ctx.visible = true; ctxClose.restart()
    }

    visible: true; color: "transparent"; title: "HyperDock"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    width: Screen.width
    height: Math.max(300, Math.ceil(base * maxScale) + 80)
    x: 0
    y: Screen.height - height

    function publishRects() {
        var out = [], x = w.x + rowStart, y = w.y + height - 8 - 15 - base
        for (var i = 0; i < backend.apps.length; i++) {
            var a = backend.apps[i]
            if (!a.sep) out.push({ id: a.id, exec: a.exec, x: Math.round(x), y: Math.round(y), w: base, h: base })
            x += slotW(a) + gap
        }
        backend.publishRects(out)
    }
    Timer { id: pub; interval: 700; onTriggered: w.publishRects() }
    onXChanged: pub.restart(); onYChanged: pub.restart(); onWidthChanged: { pub.restart(); maskT.restart() }
    onBaseChanged: pub.restart()
    Component.onCompleted: { sync(true); pub.restart(); blurT.restart(); inT.restart(); maskT.restart(); readyT.start() }
    Timer { id: readyT; interval: 200; onTriggered: w.ready = true }
    function updateHover(px, py) {
        var found = -1, items = layout.items, bottom = capsule.y + capsule.height
        for (var i = 0; i < items.length && i < lm.count; i++) {
            var it = items[i], d = lm.get(i)
            if (d.sep || d.leaving) continue
            if (px >= it.x - gap && px <= it.x + it.w + gap && py >= bottom - 15 - it.w && py <= bottom) { found = i; break }
        }
        if (found !== hoverIdx) { hoverIdx = found; hoverName = found >= 0 ? lm.get(found).aName : "" }
    }
    function inZone(px, py) {
        if (auto && !shown) return true
        var top = capsule.y + (inside ? Math.min(0, 17 - base * (maxScale - 1) * magAmt) - 10 : 0)
        return px >= capsule.x - 8 && px <= capsule.x + capsule.width + 8 && py >= top && py <= height
    }
    function pointer(px, py) {
        if (inZone(px, py)) {
            hide.stop(); shown = true
            if (!inside && magAmt > 0.01) { glideA.stop(); glide = mx - px; ptr = px; glideA.start() } else ptr = px
            inside = true; updateHover(px, py)
        }
        else { inside = false; hoverIdx = -1; if (auto) hide.restart() }
    }
    MouseArea { anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton
        onEntered: w.pointer(mouseX, mouseY)
        onExited: { w.inside = false; w.hoverIdx = -1; if (w.auto) hide.restart() }
        onPositionChanged: (m) => w.pointer(m.x, m.y) }
    Timer { id: hide; interval: 600 / w.sp; onTriggered: w.shown = false }


    function updateInput() {
        if (auto && !shown) { backend.setInput(0, 0, Math.round(width), Math.round(height)); return }
        var top = inside ? 0 : Math.max(0, capsule.y - 4)
        var g = inside ? grow : 0
        backend.setInput(Math.round(rowStart - 22 - g), Math.round(top), Math.round(total + 44 + 2 * g), Math.round(height - top))
    }
    Timer { id: inT; interval: 40; onTriggered: w.updateInput() }
    onInsideChanged: { w.updateInput(); w.applyMask() }
    onShownChanged: { inT.restart(); w.applyMask() }
    Connections { target: w; function onWidthChanged() { inT.restart() } function onHeightChanged() { inT.restart() } }
    Connections { target: capsule; function onXChanged() { inT.restart() } function onYChanged() { inT.restart() }
                  function onWidthChanged() { inT.restart() } function onHeightChanged() { inT.restart() } }
    Timer { interval: 10000; running: true; repeat: true; onTriggered: blurT.restart() }
    Timer { id: blurT; interval: 8; function restart() { if (!running) start() }
        onTriggered: backend.setBlur(Math.round(capsule.x), Math.round(capsule.y), Math.round(capsule.width), Math.round(capsule.height), capsule.rad) }
    Connections { target: backend; function onCfgChanged() { blurT.restart() } }
    Timer { id: ctxClose; interval: 2500; onTriggered: ctx.visible = false }
    Window {
        id: ctx
        property var app: null
        property int idx: -1
        readonly property bool dark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
        readonly property var items: {
            if (!app) return []
            var l = [{ t: app.name, head: true }]
            if (app.running) {
                var wl = app.wl || []
                for (var k = 0; k < wl.length; k++) l.push({ t: (wl[k].m ? "\u25C6 " : "") + (wl[k].t || qsTr("Окно")), act: "win", wid: wl[k].id })
                l.push({ t: qsTr("Новое окно"), act: "new" })
                l.push({ t: qsTr("Скрыть"), act: "hide" })
            } else l.push({ t: qsTr("Открыть"), act: "open" })
            if (app.canPin) l.push({ t: app.pinned ? qsTr("Убрать из дока") : qsTr("Оставить в доке"), act: "pin" })
            if (app.running) l.push({ t: qsTr("Завершить"), act: "close" })
            return l
        }
        title: "HyperDockMenu"; visible: false; color: "transparent"
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
        width: 240; height: items.length * 36 + 20
        Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 14
            color: ctx.dark ? "#f2262629" : "#f5f6f6fa"; border.width: 1; border.color: ctx.dark ? "#33ffffff" : "#26000000"
            Column { anchors.fill: parent; anchors.margins: 6
                Repeater { model: ctx.items
                    Rectangle { width: parent.width; height: 36; radius: 9
                        color: !modelData.head && ma.containsMouse ? "#0a6cff" : "transparent"
                        Text { x: 12; width: parent.width - 24; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                            text: modelData.t; font.family: "Inter"; font.pixelSize: modelData.head ? 12 : 14; font.weight: modelData.head ? Font.DemiBold : Font.Normal
                            color: modelData.head ? (ctx.dark ? "#9a9aa4" : "#6e6e76") : (ma.containsMouse ? "white" : (ctx.dark ? "#f2f2f5" : "#1d1d1f")) }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; enabled: !modelData.head
                            onEntered: ctxClose.stop(); onExited: ctxClose.restart()
                            onClicked: {
                                var i = ctx.idx, act = modelData.act
                                ctx.visible = false
                                if (act === "pin") backend.togglePin(i)
                                else if (act === "close") backend.closeApp(i)
                                else if (act === "win") backend.focusWindow(modelData.wid)
                                else if (act === "new") backend.newInstance(i)
                                else if (act === "hide") backend.hideApp(i)
                                else backend.launch(i)
                            } } } } } }
    }

    readonly property real grow: mag ? Math.ceil((maxScale - 1) * base * 1.05 * Math.sqrt(Math.PI / 2)) : 0
    readonly property bool wide: inside || magAmt > 0.005
    readonly property bool gone: auto && !shown && capsule.y >= height
    onWideChanged: applyMask()
    onGoneChanged: if (gone) goneT.restart(); else { goneT.stop(); applyMask() }
    Timer { id: goneT; interval: 140; onTriggered: if (w.gone) w.applyMask() }
    onTotalChanged: maskT.restart()
    onGrowChanged: { maskT.restart(); inT.restart() }
    Timer { id: maskT; interval: 0; onTriggered: w.applyMask() }
    Timer { id: maskLate; interval: 400 / w.sp; onTriggered: w.applyMask() }
    property real maskTotal: 0
    function applyMask() {
        if (total < maskTotal && !maskLate.running && capsule.width > total + 30) { maskLate.restart(); return }
        maskTotal = total
        var L = rowStart - 34, W = total + 68
        if (gone) { backend.setMask(Math.round(L), height - 6, Math.round(W), 6); return }
        if (wide) { L -= grow; W += 2 * grow }
        var top = wide ? height : Math.min(height, Math.round(capH + 8 + base * 0.45))
        backend.setMask(Math.round(L), height - top, Math.round(W), top)
        var up = anyClear && wide ? Math.ceil(base * (maxScale - 1)) + 10 : 0
        backend.setGlassArea(Math.round(rowStart - 14 - grow), height - capH - 14 - up, Math.round(total + 28 + 2 * grow), capH + 14 + up)
    }
    onHeightChanged: { pub.restart(); maskT.restart() }
    Image { id: dockBg; mipmap: true; source: "file://" + backend.wallpaperNow(); visible: false; asynchronous: true; cache: false
            sourceSize: Qt.size(Screen.width, Screen.height); x: -w.x; y: -w.y
            width: Screen.width; height: Screen.height; fillMode: Image.PreserveAspectCrop }
    Timer { interval: 5000; running: true; repeat: true; onTriggered: { var u = "file://" + backend.wallpaperNow(); if (dockBg.source.toString() !== u) dockBg.source = u } }
    GlassMark { visible: backend.glassOn; win: capsule.parent; px: capsule.x; py: capsule.y; pw: capsule.width; ph: capsule.height; pr: capsule.rad }
    Item { id: lensRow; visible: w.anyClear; z: 10000; x: Math.floor(w.width / 2) + 10; y: w.height - 5
        function enc(v) { var n = Math.max(0, Math.min(65535, Math.round((v + 4096) * 4))); return Qt.rgba(Math.floor(n / 256) / 255, (n % 256) / 255, 173 / 255, 1) }
        Rectangle { width: 4; height: 4; antialiasing: false; color: Qt.rgba(Math.min(24, lm.count) / 255, 0, 181 / 255, 1) } }
    Item {
        id: capsule
        width: w.layout.T + 28; height: w.capH
        Behavior on width { enabled: w.smoothX; NumberAnimation { duration: 260 / w.sp; easing.type: Easing.OutCubic } }
        x: w.layout.x - 14
        Behavior on x { enabled: w.smoothX; NumberAnimation { duration: 260 / w.sp; easing.type: Easing.OutCubic } }
        y: w.shown ? parent.height - height - 8 : parent.height + 10
        Behavior on y { enabled: w.ready; SequentialAnimation {
            PauseAnimation { duration: w.shown ? 34 : 0 }
            NumberAnimation { duration: (w.shown ? 440 : 320) / w.sp; easing.type: w.shown ? Easing.OutQuint : Easing.InOutCubic } } }
        readonly property bool dk: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
        readonly property int rad: Math.round(height * 0.37)
        Rectangle { anchors.fill: parent; anchors.topMargin: 6; radius: capsule.rad; color: "#000000"; opacity: 0.10; z: -1 }
        DockGlass { anchors.fill: parent; visible: backend.blurOn && !backend.glassOn; radius: capsule.rad; dark: capsule.dk }
        ShaderEffect { anchors.fill: parent; visible: !backend.blurOn && !backend.glassOn
            property variant source: dockBg
            property size size: Qt.size(width, height)
            property point origin: Qt.point(capsule.x, w.y + capsule.y)
            readonly property real k: Math.max(Screen.width / Math.max(1, dockBg.implicitWidth), Screen.height / Math.max(1, dockBg.implicitHeight))
            property size imgSize: Qt.size(dockBg.implicitWidth * k, dockBg.implicitHeight * k)
            property point imgPos: Qt.point((Screen.width - imgSize.width) / 2, (Screen.height - imgSize.height) / 2)
            property real radius: capsule.rad
            property real dark: capsule.dk ? 1 : 0
            fragmentShader: Qt.resolvedUrl("dock.frag.qsb") }
        onXChanged: blurT.restart(); onYChanged: blurT.restart(); onWidthChanged: blurT.restart(); onHeightChanged: blurT.restart()
    }
    Window {
        id: ghost
        property bool poof: false
        property point pos: Qt.point(0, 0)
        title: "HyperDockDrag"; color: "transparent"
        visible: w.dragging || poof
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput
        width: w.base + 12; height: w.base + 12
        x: Math.round(pos.x - width / 2); y: Math.round(pos.y - height / 2)
        Image { anchors.centerIn: parent; width: w.base; height: w.base; sourceSize: Qt.size(256, 256); smooth: true
            visible: !w.dragSep; source: w.dragIcon; opacity: ghost.poof ? 0 : (w.dragOut ? 1 : 0.88)
            scale: ghost.poof ? 0.2 : 1.05
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.InQuad } }
            Behavior on opacity { NumberAnimation { duration: 220 } } }
        Rectangle { visible: w.dragSep; anchors.centerIn: parent; width: 2; height: w.base * 0.7; radius: 1; color: "#cc000000"
            opacity: ghost.poof ? 0 : 1; Behavior on opacity { NumberAnimation { duration: 220 } } }
    }
    DropArea {
        anchors.fill: parent; keys: ["text/uri-list"]
        onEntered: (d) => { d.accepted = true; w.dropIdx = w.dropSlotKey(w.x + d.x) }
        onPositionChanged: (d) => { w.dropIdx = w.dropSlotKey(w.x + d.x); hide.stop(); w.shown = true }
        onExited: { w.dropIdx = -1; if (w.auto) hide.restart() }
        onDropped: (d) => {
            var i = w.dropSlotKey(w.x + d.x), key = ""
            if (i < lm.count) key = lm.get(i).sep ? "sep" : lm.get(i).aId
            w.dropIdx = -1; d.accept(Qt.CopyAction)
            var urls = []; for (var k = 0; k < d.urls.length; k++) urls.push(d.urls[k].toString())
            backend.dropUrls(urls, key)
        }
    }
    Rectangle {
        visible: w.dropIdx >= 0; width: 3; height: w.base * 0.8; radius: 2; color: "#ffffff"; opacity: 0.9
        y: capsule.y + capsule.height - 15 - w.base * 0.9
        x: {
            var items = w.layout.items, i = w.dropIdx
            if (i < 0) return 0
            if (i < items.length && i < w.movableCount() + 0) return items[i].x - 4
            var l = Math.min(w.movableCount(), items.length) - 1
            return l >= 0 ? items[l].x + items[l].w + 2 : w.width / 2
        }
    }
    Item {
        id: tip
        z: 10
        readonly property bool dark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
        readonly property var lay: (w.hoverIdx >= 0 && w.hoverIdx < w.layout.items.length) ? w.layout.items[w.hoverIdx] : null
        property var last: ({ x: 0, w: 0 })
        onLayChanged: if (lay) last = lay
        property string name: ""
        Connections { target: w; function onHoverNameChanged() { if (w.hoverName !== "") tip.name = w.hoverName } }
        opacity: w.inside && lay !== null && w.hoverName !== "" && !ctx.visible && !w.dragging ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 90 } }
        visible: opacity > 0
        width: tipText.implicitWidth + 28; height: 34
        x: last.x + last.w / 2 - width / 2
        y: capsule.y + capsule.height - 15 - last.w - height - 4
        Rectangle { anchors.fill: parent; anchors.margins: 3; radius: 9
            color: tip.dark ? "#eb262629" : "#f2f6f6fa"; border.width: 1; border.color: tip.dark ? "#33ffffff" : "#26000000"
            Text { id: tipText; anchors.centerIn: parent; text: tip.name; font.family: "Inter"; font.pixelSize: 13
                color: tip.dark ? "#f2f2f5" : "#1d1d1f" } }
    }
    Repeater { model: lm
        Item {
            id: it
            readonly property bool clear: w.anyClear && !model.sep && model.key !== "trash" && model.key !== w.dragKey && w.iconSrc(model.aId, model.aIcon).indexOf("?clear|") > 0
            readonly property real ls: clear ? width * (0.4 + 0.6 * ap) * (ap > 0.05 ? 1 : 0) : 0
            Row { parent: lensRow; x: 4 + index * 12; visible: index < 24
                Repeater { model: [it.x + (it.width - it.ls) / 2, it.y + it.height - it.ls + bounce.y, it.ls]
                    Rectangle { width: 4; height: 4; antialiasing: false; color: lensRow.enc(modelData) } } }
            readonly property var lay: index < w.layout.items.length ? w.layout.items[index] : null
            property real ap: model.isnew ? 0 : 1
            Behavior on ap { NumberAnimation { duration: (ap < 0.5 && model.leaving ? 200 : 300) / w.sp; easing.type: Easing.OutCubic } }
            readonly property bool lv: model.leaving
            onLvChanged: ap = lv ? 0 : 1
            Component.onCompleted: if (model.isnew) ap = 1
            readonly property bool wantBounce: !!w.bouncing[model.key] && !model.aRunning && !model.leaving
            x: lay ? lay.x : 0
            Behavior on x { enabled: w.smoothX; NumberAnimation { duration: 260 / w.sp; easing.type: Easing.OutCubic } }
            width: lay ? lay.w : w.base
            height: model.sep ? w.base : width
            y: capsule.y + capsule.height - 15 - height
            Rectangle { visible: model.sep; width: 1; height: w.base * .7; color: "#66000000"; opacity: model.key === w.dragKey ? 0 : 1
                anchors.horizontalCenter: parent.horizontalCenter; anchors.verticalCenter: parent.verticalCenter }
            Image { visible: !model.sep; anchors.fill: parent; sourceSize: Qt.size(256, 256); smooth: true; mipmap: true
                source: model.sep ? "" : w.iconSrc(model.aId, model.aIcon)
                opacity: (model.key === w.dragKey ? 0 : (ma.pressed ? 0.7 : 1)) * it.ap; scale: 0.4 + 0.6 * it.ap; transformOrigin: Item.Bottom
                transform: Translate { id: bounce; y: 0 } }
            Rectangle { visible: model.aRunning; width: 6; height: 6; radius: 3; color: "#17172e"; opacity: it.ap
                anchors.horizontalCenter: parent.horizontalCenter; y: parent.height + 6 }
            MouseArea { id: ma; anchors.fill: parent; enabled: !model.leaving && (!model.sep || true); hoverEnabled: false
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property real px: 0; property real py: 0; property bool moved: false
                Timer { id: clickT; interval: 260; property int ai: -1; onTriggered: backend.toggle(ai) }
                readonly property bool canDrag: model.sep || model.aCanPin || model.aPinned
                onPressed: (m) => { var g = ma.mapToGlobal(m.x, m.y); px = g.x; py = g.y; moved = false }
                onPositionChanged: (m) => {
                    if (!(m.buttons & Qt.LeftButton) || !canDrag) return
                    var g = ma.mapToGlobal(m.x, m.y)
                    if (!w.dragging) {
                        if (Math.abs(g.x - px) + Math.abs(g.y - py) < 10) return
                        moved = true
                        w.beginDrag(model.key, model.sep, model.sep ? "" : w.iconSrc(model.aId, model.aIcon))
                    }
                    ghost.pos = Qt.point(g.x, g.y)
                    w.moveDrag(g.x, g.y)
                }
                onReleased: (m) => { if (w.dragging && moved) { var g = ma.mapToGlobal(m.x, m.y); w.endDrag(g.x, g.y) } }
                onCanceled: { if (w.dragging) { w.dragKey = ""; if (w.pendingSync) { w.pendingSync = false; w.sync(false) } } }
                onClicked: (m) => {
                    if (moved || model.sep) return
                    var ai = w.appIndex(model.key); if (ai < 0) return
                    if (m.button === Qt.RightButton) { w.openMenu(ai, backend.apps[ai]); return }
                    ctx.visible = false
                    if (model.aRunning) {
                        if (clickT.running) { clickT.stop(); backend.newInstance(ai) }
                        else { clickT.ai = ai; clickT.restart() }
                        return
                    }
                    if (w.bouncing[model.key]) return
                    backend.launch(ai)
                    if (!model.aRunning) { var b = {}; for (var k in w.bouncing) b[k] = true; b[model.key] = true; w.bouncing = b; bounceTimeout.restart() } } }
            SequentialAnimation { id: jump; loops: Animation.Infinite; running: it.wantBounce
                NumberAnimation { target: bounce; property: "y"; to: -w.base * 0.32; duration: 230 / w.sp; easing.type: Easing.OutQuad }
                NumberAnimation { target: bounce; property: "y"; to: 0; duration: 380 / w.sp; easing.type: Easing.OutBounce }
                PauseAnimation { duration: 140 / w.sp }
                onRunningChanged: if (!running) bounce.y = 0 }
        }
    }
}
