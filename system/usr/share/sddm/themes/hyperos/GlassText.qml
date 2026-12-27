import QtQuick
import QtQuick.Effects

Item {
    id: g
    property string text: ""
    property real pixelSize: 100
    property int weight: Font.ExtraBold
    property Item bg: null
    property real tint: 0.30
    property real brightness: 0.22
    implicitWidth: mask.implicitWidth; implicitHeight: mask.implicitHeight
    width: implicitWidth; height: implicitHeight
    readonly property bool fx: GraphicsInfo.api !== GraphicsInfo.Software && bg !== null

    function sync() {
        if (!bg || width <= 0) return
        var p = g.mapToItem(bg, 0, 0)
        src.sourceRect = Qt.rect(p.x, p.y, g.width, g.height)
    }
    onWidthChanged: sync(); onHeightChanged: sync(); onXChanged: sync(); onYChanged: sync()
    Component.onCompleted: sync()

    Text { id: mask; text: g.text; color: "white"; font.pixelSize: g.pixelSize; font.weight: g.weight; font.family: "Inter"
        layer.enabled: true; visible: false }
    ShaderEffectSource { id: src; sourceItem: g.bg; visible: false; width: g.width; height: g.height }
    MultiEffect { anchors.fill: parent; visible: g.fx; source: src
        blurEnabled: true; blurMax: 64; blur: 1.0; brightness: g.brightness; saturation: 0.2
        maskEnabled: true; maskSource: mask
        shadowEnabled: true; shadowColor: "black"; shadowOpacity: 0.2; shadowBlur: 0.7; shadowVerticalOffset: 3 }
    Text { text: g.text; color: Qt.rgba(1, 1, 1, g.tint); font.pixelSize: g.pixelSize; font.weight: g.weight; font.family: "Inter" }
    Text { text: g.text; color: "transparent"; style: Text.Outline; styleColor: "#66ffffff"; font.pixelSize: g.pixelSize; font.weight: g.weight; font.family: "Inter" }
}
