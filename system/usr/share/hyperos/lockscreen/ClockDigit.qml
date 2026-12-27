import QtQuick

Item { id: d
    property string ch: ""; property font font; property color ink: "white"; property int late: 0
    property real cell: 0
    property real lift: 0
    property string cur: ""; property string old: ""; property real p: 1
    readonly property real step: font.pixelSize * 0.38
    function out3(t) { t = Math.max(0, Math.min(1, t)); return 1 - Math.pow(1 - t, 3) }
    readonly property real a: out3((p - 0.24) / 0.76)
    readonly property real b: Math.max(0, Math.min(1, p / 0.50))
    width: cell > 0 && cur !== ":" ? cell : size.implicitWidth; height: size.implicitHeight
    Component.onCompleted: cur = ch
    onChChanged: { if (cur === "" || cur === ch) { cur = ch; return } old = cur; cur = ch; p = 0; an.restart() }
    SequentialAnimation { id: an; PauseAnimation { duration: d.late } NumberAnimation { target: d; property: "p"; from: 0; to: 1; duration: 760 } }
    component Face: Item { id: fc; property string text; property real soft: 0; readonly property real pad: soft > 0 ? Math.ceil(d.font.pixelSize * 0.24) : 0
        x: (d.width - tx.implicitWidth) / 2 - pad; width: tx.implicitWidth + 2 * pad; height: tx.implicitHeight + 2 * pad
        readonly property bool round: fc.text === ":" && d.font.family === "Liberation Sans"
        Text { id: tx; x: fc.pad; y: fc.pad; text: fc.text; font: d.font; color: d.ink; renderType: Text.NativeRendering; opacity: fc.round ? 0 : 1 }
        Repeater { model: fc.round ? 2 : 0; Rectangle { readonly property rect tb: colon.tightBoundingRect; width: Math.round(tb.width * 1.14); height: width; radius: width / 2; color: d.ink; antialiasing: true
            x: fc.pad + (tx.implicitWidth - width) / 2; y: fc.pad + tx.baselineOffset + tb.y + (index === 0 ? 0 : tb.height - height) } }
        layer.enabled: soft > 0; layer.smooth: true; layer.mipmap: true
        layer.effect: ShaderEffect { property real r: Math.max(0.01, fc.soft * d.font.pixelSize * 0.21); property size size: Qt.size(width, height); fragmentShader: Qt.resolvedUrl("digitblur.frag.qsb") } }
    TextMetrics { id: colon; font: d.font; text: ":" }
    Text { id: size; visible: false; text: d.cur; font: d.font }
    Face { text: d.cur; y: -pad - (d.cur === ":" ? d.lift : 0) - d.step * (1 - d.a); opacity: d.p >= 1 ? 1 : Math.min(1, d.a * d.a * 1.2); soft: d.p >= 1 ? 0 : Math.max(0.001, 1 - d.a) }
    Face { visible: d.p < 1; text: d.old; y: -pad + d.step * d.b * d.b; opacity: Math.pow(1 - d.b, 1.15); soft: d.p >= 1 ? 0 : Math.max(0.001, Math.sqrt(d.b)) }
}
