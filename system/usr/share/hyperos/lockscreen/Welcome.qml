import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item { id: w
    property string wall: ""; property string lang: ""
    property real k: Math.max(1, Math.min(height / 1080, width / 900))
    property bool whole: false
    property bool open: false; property bool closing: false; property int dur: 1200
    property bool on: true
    property real p: whole ? 1 : 0; readonly property bool shown: p >= 1
    readonly property var tx: ({ru: "Добро пожаловать", uk: "Ласкаво просимо", en: "Welcome", kk: "Қош келдіңіз"})
    readonly property string code: { var a = [lang, Qt.locale().name].concat(Qt.locale().uiLanguages || []); for (var i = 0; i < a.length; i++) { var c = String(a[i]).substring(0, 2); if (tx[c] !== undefined) return c } return "ru" }
    function url(p) { return p === "" ? "" : "file://" + p.split("/").map(encodeURIComponent).join("/") }
    function part(a, b) { var x = Math.max(0, Math.min(1, (p - a) / (b - a))); return x * x * (3 - 2 * x) }
    FrameAnimation { running: w.open && w.p < 1; onTriggered: w.p = Math.min(1, w.p + Math.min(frameTime, 0.034) * 1000 / w.dur) }
    Item { anchors.fill: parent; opacity: Math.max(0.004, w.part(0, 0.65))
        Rectangle { anchors.fill: parent; color: "#1a0a2e"; visible: im.status !== Image.Ready }
        Item { id: src; width: Math.max(1, Math.round(w.width / 4)); height: Math.max(1, Math.round(w.height / 4)); visible: false; layer.enabled: true
            Image { id: im; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: !w.whole; source: w.url(w.wall || "/usr/share/wallpapers/HyperWave-Ember/contents/images/3840x2160.jpg"); sourceSize: Qt.size(480, 0) } }
        MultiEffect { id: fx; width: src.width; height: src.height; source: src; blurEnabled: true; blur: 1; blurMax: 48; autoPaddingEnabled: false; visible: false; layer.enabled: true }
        ShaderEffectSource { anchors.fill: parent; sourceItem: fx; live: true; hideSource: false; smooth: true; visible: im.status === Image.Ready }
        Rectangle { anchors.fill: parent; color: "#59000000" } }
    Column { anchors.centerIn: parent; spacing: 30 * w.k; opacity: Math.max(0.004, w.part(0.4, 1)) * gone
        property real gone: w.closing ? 0 : 1
        Behavior on gone { NumberAnimation { duration: 320; easing.type: Easing.InOutQuad } }
        transform: Translate { y: 18 * w.k * (1 - w.part(0.4, 1)) }
        Item { id: ring; width: 58 * w.k; height: width; anchors.horizontalCenter: parent.horizontalCenter
            property real t: 0; readonly property real line: 5 * w.k
            readonly property real from: t < 1000 ? 0.45 * t : 450 + 0.63 * (t - 1000)
            readonly property real arc: Math.max(1, 0.18 * (t < 1000 ? t : 2000 - t))
            function tick() { t = Date.now() % 2000 }
            FrameAnimation { running: w.on && !w.whole; onTriggered: ring.tick() }
            Timer { interval: 16; repeat: true; running: w.on && w.whole; onTriggered: ring.tick() }
            Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: "#ffffff"; strokeWidth: ring.line; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: (ring.width - ring.line) / 2; radiusY: radiusX; startAngle: ring.from - 90; sweepAngle: ring.arc } } } }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: w.tx[w.code]; color: "#ffffff"; font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: Math.round(34 * w.k) } }
}
