import QtQuick

Item {
    id: g
    anchors.fill: parent; z: 999
    property Item body: parent
    property real press: 0.94
    property real pull: 1
    readonly property bool held: h.active
    readonly property real hop: Math.min(0.06, 3 / Math.max(1, width, height))
    readonly property real dip: Math.min(0.06, 10 / Math.max(1, width, height))
    property real vx: 0; property real vy: 0; property real p: 1
    property real glow: 0.16
    Behavior on vx { SpringAnimation { spring: 5.2; damping: h.active ? 0.30 : 0.19; epsilon: 0.0008 } }
    Behavior on vy { SpringAnimation { spring: 5.2; damping: h.active ? 0.30 : 0.19; epsilon: 0.0008 } }
    Behavior on p { SpringAnimation { spring: 6; damping: h.active ? 0.30 : 0.18; epsilon: 0.0006 } }
    function soft(d, size) { var k = Math.max(30, size); return d / (k + Math.abs(d)) }
    function track() {
        if (!h.active) { vx = 0; vy = 0; if (p < 1) { p = Math.min(press, 1 - dip); kick.restart() } return }
        kick.stop(); settle.stop()
        var q = h.point.position, dx = q.x - g.width / 2, dy = q.y - g.height / 2
        var ox = Math.max(0, Math.abs(dx) - g.width * 0.35) * (dx < 0 ? -1 : 1), oy = Math.max(0, Math.abs(dy) - g.height * 0.35) * (dy < 0 ? -1 : 1)
        vx = soft(ox, g.width) * 0.34 * pull; vy = soft(oy, g.height) * 0.34 * pull; p = press
    }
    Timer { id: kick; interval: 50; onTriggered: { g.p = 1 + g.hop; settle.restart() } }
    Timer { id: settle; interval: 90; onTriggered: g.p = 1 }
    Rectangle { anchors.fill: parent; radius: g.body && g.body.radius !== undefined ? g.body.radius : Math.min(width, height) / 2; color: "white"; visible: opacity > 0.003
        opacity: h.active ? g.glow : 0; Behavior on opacity { NumberAnimation { duration: h.active ? 70 : 380; easing.type: Easing.OutCubic } } }
    PointHandler { id: h; target: null; acceptedButtons: Qt.LeftButton; onActiveChanged: g.track(); onPointChanged: if (active) g.track() }
    Matrix4x4 { id: m
        readonly property real cx: g.width / 2; readonly property real cy: g.height / 2
        readonly property real ex: g.vx * Math.min(1, 110 / Math.max(1, g.width)); readonly property real ey: g.vy * Math.min(1, 110 / Math.max(1, g.height))
        readonly property real a: g.p * (1 + Math.abs(ex) - 0.35 * Math.abs(ey)); readonly property real d: g.p * (1 + Math.abs(ey) - 0.35 * Math.abs(ex))
        matrix: Qt.matrix4x4(a, 0, 0, cx * (1 - a + ex), 0, d, 0, cy * (1 - d + ey), 0, 0, 1, 0, 0, 0, 0, 1) }
    readonly property rect box: Qt.rect(m.cx * (1 - m.a + m.ex), m.cy * (1 - m.d + m.ey), m.a * width, m.d * height)
    Component.onCompleted: { var t = []; for (var i = 0; i < body.transform.length; i++) t.push(body.transform[i]); t.push(m); body.transform = t }
}
