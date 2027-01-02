import QtQuick
import QtQuick.Shapes
Item {
    id: ic
    property real size: 120
    property string mode: "idle"
    property color col: "#ffffff"
    property real q: 0
    property real faceOp: 1
    property real yaw: 0
    property real lid: 0
    property real spin: -1
    property real blue: 0
    property real tickP: 0
    property real shake: 0
    width: size; height: size
    readonly property real lw: Math.max(2, size * 0.062)
    readonly property bool spinning: spin >= 0 && spin < 1 && rings.status !== ShaderEffect.Error
    property color tint: mode === "fail" ? "#ff453a" : col
    Behavior on tint { ColorAnimation { duration: 200 } }
    function mix(a, b) { return size * (a + (b - a) * q) }
    function rest() { q = 0; spin = -1; blue = 0; tickP = 0 }
    SequentialAnimation { id: lookAnim; loops: Animation.Infinite
        PauseAnimation { duration: 220 }
        NumberAnimation { target: ic; property: "lid"; to: 1; duration: 110; easing.type: Easing.InQuad }
        NumberAnimation { target: ic; property: "lid"; to: 0; duration: 170; easing.type: Easing.OutQuad }
        NumberAnimation { target: ic; property: "yaw"; to: -1; duration: 420; easing.type: Easing.InOutCubic }
        PauseAnimation { duration: 110 }
        NumberAnimation { target: ic; property: "yaw"; to: 1; duration: 560; easing.type: Easing.InOutCubic }
        PauseAnimation { duration: 110 }
        NumberAnimation { target: ic; property: "yaw"; to: 0; duration: 420; easing.type: Easing.InOutCubic } }
    SequentialAnimation { id: okAnim
        ParallelAnimation {
            NumberAnimation { target: ic; property: "faceOp"; to: 0; duration: 110 }
            NumberAnimation { target: ic; property: "q"; to: 1; duration: 130; easing.type: Easing.InOutQuad } }
        ParallelAnimation {
            NumberAnimation { target: ic; property: "spin"; from: 0; to: 1; duration: 520 }
            SequentialAnimation { NumberAnimation { target: ic; property: "blue"; to: 1; duration: 90 } PauseAnimation { duration: 320 } NumberAnimation { target: ic; property: "blue"; to: 0; duration: 110 } }
            SequentialAnimation { PauseAnimation { duration: 480 } NumberAnimation { target: ic; property: "tickP"; to: 1; duration: 190; easing.type: Easing.OutCubic } } } }
    SequentialAnimation { id: failAnim
        ParallelAnimation { NumberAnimation { target: ic; property: "yaw"; to: -1.2; duration: 90; easing.type: Easing.OutQuad } NumberAnimation { target: ic; property: "shake"; to: -0.05; duration: 90; easing.type: Easing.OutQuad } }
        ParallelAnimation { NumberAnimation { target: ic; property: "yaw"; to: 1.1; duration: 130; easing.type: Easing.InOutQuad } NumberAnimation { target: ic; property: "shake"; to: 0.045; duration: 130; easing.type: Easing.InOutQuad } }
        ParallelAnimation { NumberAnimation { target: ic; property: "yaw"; to: -0.8; duration: 125; easing.type: Easing.InOutQuad } NumberAnimation { target: ic; property: "shake"; to: -0.03; duration: 125; easing.type: Easing.InOutQuad } }
        ParallelAnimation { NumberAnimation { target: ic; property: "yaw"; to: 0; duration: 150; easing.type: Easing.InOutQuad } NumberAnimation { target: ic; property: "shake"; to: 0; duration: 150; easing.type: Easing.InOutQuad } } }
    ParallelAnimation { id: backAnim
        NumberAnimation { target: ic; property: "faceOp"; to: 1; duration: 200 }
        NumberAnimation { target: ic; property: "yaw"; to: 0; duration: 160 }
        NumberAnimation { target: ic; property: "lid"; to: 0; duration: 120 }
        NumberAnimation { target: ic; property: "shake"; to: 0; duration: 120 }
        onFinished: if (ic.mode === "scan") lookAnim.restart() }
    function play() {
        okAnim.stop(); failAnim.stop(); backAnim.stop(); lookAnim.stop()
        if (mode === "ok") okAnim.start()
        else { rest(); if (mode === "fail") { faceOp = 1; lid = 0; failAnim.start() } else backAnim.start() }
    }
    onModeChanged: play()
    Component.onCompleted: if (mode !== "idle") play()

    Item { width: ic.size; height: ic.size; x: ic.shake * ic.size
        Repeater { model: 4
            Shape { width: ic.size; height: ic.size; rotation: index * 90; visible: !ic.spinning; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: ic.tint; strokeWidth: ic.lw; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    startX: ic.mix(0.35, 0.5); startY: ic.mix(0.09, 0.08)
                    PathLine { x: ic.mix(0.28, 0.4999); y: ic.mix(0.09, 0.08) }
                    PathCubic { control1X: ic.mix(0.16, 0.268); control1Y: ic.mix(0.09, 0.08); control2X: ic.mix(0.09, 0.08); control2Y: ic.mix(0.16, 0.268); x: ic.mix(0.09, 0.08); y: ic.mix(0.28, 0.4999) }
                    PathLine { x: ic.mix(0.09, 0.08); y: ic.mix(0.35, 0.5) } } } }
        ShaderEffect { id: rings; anchors.centerIn: parent; width: ic.size * 1.3; height: width; visible: ic.spinning || warm; opacity: ic.spinning ? 1 : 0.004
            property real t: Math.max(0, ic.spin); property bool warm: ic.mode === "scan" && !warmed; property bool warmed: false; property real shut: 0.02; property real side: width; property real rad: ic.size * 0.42; property real lw: ic.lw; property real blue: ic.blue
            Timer { running: rings.warm; interval: 500; onTriggered: rings.warmed = true }
                fragmentShader: "file:///usr/share/hyperos/lockscreen/facerings.frag.qsb" }
        Item { width: ic.size; height: ic.size; opacity: ic.faceOp; visible: opacity > 0
            Repeater { model: [0.335, 0.665]
                Rectangle { width: ic.lw; height: ic.size * (0.137 - 0.055 * ic.lid); radius: ic.lw / 2; color: ic.tint; antialiasing: true
                    x: ic.size * (modelData + 0.055 * ic.yaw) - ic.lw / 2; y: ic.size * (0.334 + 0.030 * ic.lid) } }
            Shape { width: ic.size; height: ic.size; x: ic.size * 0.095 * ic.yaw; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: ic.tint; strokeWidth: ic.lw; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    startX: ic.size * 0.515; startY: ic.size * 0.365; PathLine { relativeX: 0; relativeY: ic.size * 0.15 }
                    PathQuad { x: ic.size * 0.455; y: ic.size * 0.57; controlX: ic.size * 0.515; controlY: ic.size * 0.57 } } }
            Shape { width: ic.size; height: ic.size; x: ic.size * 0.04 * ic.yaw; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: ic.tint; strokeWidth: ic.lw; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    startX: ic.size * 0.345; startY: ic.size * 0.675; PathCubic { control1X: ic.size * 0.43; control1Y: ic.size * 0.76; control2X: ic.size * 0.57; control2Y: ic.size * 0.76; x: ic.size * 0.655; y: ic.size * 0.675 } } } }
        Shape { id: tick; width: ic.size; height: ic.size; visible: ic.tickP > 0; preferredRendererType: Shape.CurveRenderer
            readonly property real a: Math.min(1, ic.tickP / 0.36)
            readonly property real b: Math.max(0.001, (ic.tickP - 0.36) / 0.64)
            ShapePath { strokeColor: ic.tint; strokeWidth: ic.lw * 1.1; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                startX: ic.size * 0.325; startY: ic.size * 0.515
                PathLine { x: ic.size * (0.325 + 0.125 * tick.a); y: ic.size * (0.515 + 0.125 * tick.a) }
                PathLine { x: ic.size * (0.325 + 0.125 * tick.a + 0.235 * tick.b); y: ic.size * (0.515 + 0.125 * tick.a - 0.265 * tick.b) } } }
    }
}
