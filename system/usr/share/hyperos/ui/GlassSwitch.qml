import QtQuick
import QtQuick.Window

Item { id: s
    property bool on: false; property bool auto: true
    property color accent: "#34c759"; property bool dark: false; signal toggled(bool v)
    width: 54; height: 24
    property real k: on ? 1 : 0; Behavior on k { enabled: !ma.drag2; SpringAnimation { spring: 5.4; damping: 0.36; epsilon: 0.002 } }
    property real g: ma.pressed ? 1 : 0; Behavior on g { SpringAnimation { spring: 6.2; damping: 0.30; epsilon: 0.002 } }
    readonly property real ga: Math.max(0, Math.min(1, g)); readonly property real kc: Math.max(0, Math.min(1, k))
    QtObject { id: lag; property real x: s.k; Behavior on x { SpringAnimation { spring: 5.4; damping: 0.26; epsilon: 0.002 } } }
    readonly property real st: Math.min(0.08, Math.abs(k - lag.x) * 0.12)
    readonly property color track: Qt.tint(dark ? "#4a4a52" : "#d2d2d8", Qt.rgba(accent.r, accent.g, accent.b, kc))
    Accessible.role: Accessible.CheckBox; Accessible.checked: on
    Rectangle { anchors.fill: parent; radius: height / 2; color: s.track }
    Item { id: knob; width: (32 + 9 * s.g) * (1 + s.st); height: (20 + 9 * s.g) * (1 - s.st * 0.35); y: (s.height - height) / 2; x: 2 + 16 + (s.width - 36) * s.k - width / 2
        Repeater { model: 3; Rectangle { anchors.fill: parent; anchors.margins: -index - 0.5; anchors.topMargin: -index + 0.5; anchors.bottomMargin: -index - 1.5; radius: height / 2; color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.07 - index * 0.02) } }
        ShaderEffect { id: lens; anchors.fill: parent; blending: true
            property size size: Qt.size(width, height); property vector4d track: Qt.vector4d(-knob.x - width / 2, s.width - knob.x - width / 2, s.height / 2, 999)
            property color accent: s.track; property color rail: s.track; property real glass: s.ga; property real dark: s.dark ? 1 : 0; property real px: Screen.devicePixelRatio; property real soft: 0
            fragmentShader: Qt.resolvedUrl("knob.frag.qsb") }
        Rectangle { anchors.fill: parent; radius: height / 2; visible: lens.status === ShaderEffect.Error; color: "white" } }
    MouseArea { id: ma; anchors.fill: parent; anchors.margins: -6; preventStealing: true; property bool drag2: false; property real px: 0; property real k0: 0
        function set(v) { if (v === s.on) return; if (s.auto) s.on = v; s.toggled(v) }
        onPressed: (m) => { px = m.x; k0 = s.k; drag2 = false }
        onPositionChanged: (m) => { if (Math.abs(m.x - px) > 4) drag2 = true; if (drag2) s.k = Math.max(-0.08, Math.min(1.08, k0 + (m.x - px) / (s.width - 36))) }
        onReleased: { var d = drag2, v = d ? s.k > 0.5 : !s.on; drag2 = false; set(v); s.k = Qt.binding(() => s.on ? 1 : 0) }
        onCanceled: { drag2 = false; s.k = Qt.binding(() => s.on ? 1 : 0) } }
}
