import QtQuick
Item {
    id: ic
    property real size: 120
    property string mode: "idle"
    property color col: "#ffffff"
    property real nodA: 0
    property real turnA: 0
    property real okP: 0
    property real faceOp: 1
    property real pulse: 0
    width: size; height: size
    readonly property color okCol: "#30d158"
    readonly property color badCol: "#ff453a"
    property color tint: mode === "ok" ? okCol : (mode === "fail" ? badCol : col)
    Behavior on tint { ColorAnimation { duration: 180 } }
    onTintChanged: { frame.requestPaint(); face.requestPaint(); tick.requestPaint() }
    onSizeChanged: { frame.requestPaint(); face.requestPaint(); tick.requestPaint() }
    onOkPChanged: tick.requestPaint()

    SequentialAnimation { id: scanAnim; running: ic.mode === "scan"; loops: Animation.Infinite
        NumberAnimation { target: ic; property: "pulse"; to: 1; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { target: ic; property: "pulse"; to: 0; duration: 900; easing.type: Easing.InOutSine } }
    SequentialAnimation { id: okAnim
        NumberAnimation { target: ic; property: "nodA"; to: 26; duration: 170; easing.type: Easing.OutQuad }
        NumberAnimation { target: ic; property: "nodA"; to: -14; duration: 200; easing.type: Easing.InOutQuad }
        NumberAnimation { target: ic; property: "nodA"; to: 20; duration: 190; easing.type: Easing.InOutQuad }
        NumberAnimation { target: ic; property: "nodA"; to: 0; duration: 150; easing.type: Easing.InQuad }
        ParallelAnimation {
            NumberAnimation { target: ic; property: "faceOp"; to: 0; duration: 220 }
            NumberAnimation { target: ic; property: "okP"; to: 1; duration: 380; easing.type: Easing.OutCubic } } }
    SequentialAnimation { id: failAnim
        NumberAnimation { target: ic; property: "turnA"; to: -34; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: ic; property: "turnA"; to: 34; duration: 190; easing.type: Easing.InOutQuad }
        NumberAnimation { target: ic; property: "turnA"; to: -28; duration: 180; easing.type: Easing.InOutQuad }
        NumberAnimation { target: ic; property: "turnA"; to: 20; duration: 160; easing.type: Easing.InOutQuad }
        NumberAnimation { target: ic; property: "turnA"; to: 0; duration: 140; easing.type: Easing.OutQuad } }
    onModeChanged: {
        okAnim.stop(); failAnim.stop()
        if (mode === "ok") { faceOp = 1; okP = 0; okAnim.start() }
        else if (mode === "fail") { faceOp = 1; okP = 0; failAnim.start() }
        else { nodA = 0; turnA = 0; faceOp = 1; okP = 0 }
    }

    Canvas { id: frame; anchors.fill: parent; antialiasing: true
        onPaint: {
            var c = getContext("2d"), u = ic.size; c.clearRect(0, 0, u, u)
            c.strokeStyle = ic.tint; c.lineWidth = u * 0.075; c.lineCap = "round"; c.lineJoin = "round"
            var m = u * 0.09, a = u * 0.30, r = u * 0.17
            function corner(x, y, dx, dy) { c.beginPath(); c.moveTo(x, y + dy * a); c.lineTo(x, y + dy * r); c.quadraticCurveTo(x, y, x + dx * r, y); c.lineTo(x + dx * a, y); c.stroke() }
            corner(m, m, 1, 1); corner(u - m, m, -1, 1); corner(m, u - m, 1, -1); corner(u - m, u - m, -1, -1)
        } }
    Canvas { id: face; anchors.fill: parent; antialiasing: true
        opacity: ic.faceOp * (ic.mode === "scan" ? 0.8 + 0.2 * ic.pulse : 1)
        transform: [
            Rotation { origin.x: ic.size / 2; origin.y: ic.size / 2; axis { x: 1; y: 0; z: 0 } angle: ic.nodA },
            Rotation { origin.x: ic.size / 2; origin.y: ic.size / 2; axis { x: 0; y: 1; z: 0 } angle: ic.turnA } ]
        onPaint: {
            var c = getContext("2d"), u = ic.size; c.clearRect(0, 0, u, u)
            c.strokeStyle = ic.tint; c.lineWidth = u * 0.07; c.lineCap = "round"; c.lineJoin = "round"
            c.beginPath(); c.moveTo(u * 0.36, u * 0.36); c.lineTo(u * 0.36, u * 0.45); c.stroke()
            c.beginPath(); c.moveTo(u * 0.64, u * 0.36); c.lineTo(u * 0.64, u * 0.45); c.stroke()
            c.beginPath(); c.moveTo(u * 0.50, u * 0.38); c.lineTo(u * 0.50, u * 0.56); c.quadraticCurveTo(u * 0.50, u * 0.62, u * 0.44, u * 0.60); c.stroke()
            c.beginPath(); c.moveTo(u * 0.34, u * 0.69); c.quadraticCurveTo(u * 0.50, u * 0.84, u * 0.66, u * 0.69); c.stroke()
        } }
    Canvas { id: tick; anchors.fill: parent; antialiasing: true; opacity: ic.okP > 0 ? 1 : 0
        onPaint: {
            var c = getContext("2d"), u = ic.size; c.clearRect(0, 0, u, u)
            if (ic.okP <= 0) return
            c.strokeStyle = ic.okCol; c.lineWidth = u * 0.085; c.lineCap = "round"; c.lineJoin = "round"
            var p = [[0.29 * u, 0.52 * u], [0.45 * u, 0.67 * u], [0.72 * u, 0.36 * u]], l1 = 0.22 * u, l2 = 0.42 * u, t = ic.okP * (l1 + l2)
            c.beginPath(); c.moveTo(p[0][0], p[0][1])
            if (t <= l1) c.lineTo(p[0][0] + (p[1][0] - p[0][0]) * t / l1, p[0][1] + (p[1][1] - p[0][1]) * t / l1)
            else { var k = (t - l1) / l2; c.lineTo(p[1][0], p[1][1]); c.lineTo(p[1][0] + (p[2][0] - p[1][0]) * k, p[1][1] + (p[2][1] - p[1][1]) * k) }
            c.stroke()
        } }
}
