import QtQuick
import QtQuick.Window

Item {
    id: s
    property real v: 0
    signal moved(real v)
    property bool dark: false
    property color accent: "#0a84ff"
    property color rail: dark ? "#38ffffff" : "#24000000"
    property real th: 6
    property bool thumb: true
    property int ticks: 0
    property real snap: -1
    property bool calm: false
    readonly property bool held: ma.pressed

    property real pos: 0
    property bool direct: true
    property real over: 0
    property real last: -1; property real vel: 0; property real seen: 0; property real off: 0
    readonly property real pad: 12
    function clamp(x) { return Math.max(0, Math.min(1, x)) }
    property real freed: 0
    onVChanged: if (!ma.pressed && !fling.running && (Date.now() - freed > 1500 || Math.abs(v - pos) > 0.2) && Math.abs(v - pos) > 0.002) { if (calm) { var was = direct; direct = true; pos = clamp(v); direct = was } else pos = clamp(v) }
    Component.onCompleted: { pos = clamp(v); lag.x = kx; direct = false; lag.live = true }
    Behavior on pos { enabled: !s.direct; SpringAnimation { spring: 4.6; damping: 0.42; epsilon: 0.0006 } }
    Behavior on over { SpringAnimation { spring: 5; damping: 0.24; epsilon: 0.05 } }

    readonly property real kx: pad + clamp(pos) * (width - 2 * pad)
    QtObject { id: lag; property bool live: false; property real x: s.kx
        Behavior on x { enabled: lag.live; SpringAnimation { spring: 5.4; damping: 0.24; epsilon: 0.05 } } }
    onKxChanged: lag.x = kx
    readonly property real diff: kx - lag.x
    readonly property real st: Math.min(0.24, Math.abs(diff) / 110)
    property real g: held ? 1 : 0
    Behavior on g { SpringAnimation { spring: 6; damping: 0.27; epsilon: 0.002 } }
    property real ga: held ? 1 : 0
    Behavior on ga { NumberAnimation { duration: 170; easing.type: Easing.OutQuad } }
    property real shown: thumb || held || hov.hovered ? 1 : 0
    Behavior on shown { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    Item { id: line; x: 0; y: Math.round((s.height - s.th) / 2); width: s.width; height: s.th
        readonly property real fill: s.clamp(s.pos) <= 0.001 && !s.thumb ? 0 : Math.max(height, (s.thumb ? s.kx : s.clamp(s.pos) * s.width) - x)
        readonly property bool cut: (s.held || s.ga > 0) && lens.ok
        Rectangle { x: line.cut ? Math.min(line.width, knob.x + knob.width - 2 - line.x) : 0; width: Math.max(0, line.width - x); height: line.height; radius: height / 2; color: s.rail; visible: width > 0 }
        Rectangle { width: line.cut ? Math.max(0, Math.min(line.fill, knob.x + 2 - line.x)) : line.fill; height: line.height; radius: height / 2; color: s.accent; visible: width > 0 } }
    Repeater { model: s.ticks
        Rectangle { x: s.pad + (s.width - 2 * s.pad) * index / Math.max(1, s.ticks - 1) - 1; y: s.height / 2 + 9; width: 2; height: 2; radius: 1; color: s.dark ? "#80ffffff" : "#66000000" } }

    Item { id: knob; visible: s.shown > 0.01; opacity: s.shown
        width: (24 + 15 * s.g) * (1 + s.st); height: (20 + 7 * s.g) * (1 - s.st * 0.5)
        x: s.kx - s.diff * 0.2 + s.over * 0.6 - width / 2; y: (s.height - height) / 2; scale: 0.6 + 0.4 * s.shown
        readonly property real r: height / 2
        Repeater { model: 3; Rectangle { anchors.fill: parent; anchors.margins: -index - 1; anchors.topMargin: -index; anchors.bottomMargin: -index - 2; radius: knob.r + index + 1; color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.09 - index * 0.026) } }
        ShaderEffect { id: lens; anchors.fill: parent; readonly property bool ok: status !== ShaderEffect.Error; blending: true
            property size size: Qt.size(width, height)
            property vector4d track: Qt.vector4d(line.x - knob.x - width / 2, line.x + line.width - knob.x - width / 2, line.height / 2, line.x + line.fill - knob.x - width / 2)
            property color accent: s.accent; property color rail: s.rail
            property real glass: s.ga; property real dark: s.dark ? 1 : 0; property real px: Screen.devicePixelRatio * knob.scale; property real soft: 1
            fragmentShader: Qt.resolvedUrl("knob.frag.qsb") }
        Rectangle { anchors.fill: parent; radius: knob.r; visible: !lens.ok; color: "white" }
        Rectangle { anchors.fill: parent; radius: knob.r; color: "transparent"; border.width: 1; border.color: s.dark ? "#26000000" : "#1f000000"; opacity: 1 - s.ga } }

    HoverHandler { id: hov }
    NumberAnimation { id: fling; target: s; property: "pos"; duration: 320; easing.type: Easing.OutCubic; onStopped: s.direct = false }
    onPosChanged: if (fling.running) put(pos)
    function put(p) { if (Math.abs(p - last) > 0.0005) { last = p; moved(p) } }
    function drag(x) {
        var raw = (x - off - pad) / Math.max(1, width - 2 * pad), p = clamp(raw), ex = raw < 0 ? raw * width : raw > 1 ? (raw - 1) * width : 0
        over = 11 * ex / (60 + Math.abs(ex))
        if (snap >= 0 && Math.abs(p - snap) < 0.025) p = snap
        var now = Date.now(), dt = Math.max(1, now - seen); vel = 0.5 * vel + 0.5 * (p - pos) / dt; seen = now
        pos = p; put(p)
    }
    MouseArea { id: ma; anchors.fill: parent; anchors.topMargin: -4; anchors.bottomMargin: -4; preventStealing: true
        property real px: 0
        onPressed: (m) => { fling.stop(); s.last = -1; s.vel = 0; s.seen = Date.now(); px = m.x
            var on = s.shown > 0.5 && Math.abs(m.x - s.kx) < 15; s.off = on ? m.x - s.kx : 0
            if (!on) { s.direct = false; s.drag(m.x); s.vel = 0 } }
        onPositionChanged: (m) => { if (!s.direct && Math.abs(m.x - px) < 3) return; s.direct = true; s.drag(m.x) }
        onReleased: { s.over = 0; s.freed = Date.now(); var k = Math.max(-0.1, Math.min(0.1, s.vel * 90))
            if (s.direct && Date.now() - s.seen < 50 && Math.abs(k) > 0.02) { fling.to = s.clamp(s.pos + k); fling.restart() } else s.direct = false }
        onCanceled: { s.over = 0; s.direct = false } }
}
