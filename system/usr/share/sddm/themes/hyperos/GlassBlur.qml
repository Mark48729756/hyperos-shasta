import QtQuick
import QtQuick.Effects

Item {
    id: g
    property Item bg: null
    property real radius: 19
    function sync() {
        if (!bg || width <= 0) return
        var p = g.mapToItem(bg, 0, 0)
        src.sourceRect = Qt.rect(p.x, p.y, g.width, g.height)
    }
    onWidthChanged: sync(); onHeightChanged: sync()
    ShaderEffectSource { id: src; sourceItem: g.bg; visible: false; width: g.width; height: g.height }
    Rectangle { id: m; anchors.fill: parent; radius: g.radius; layer.enabled: true; visible: false }
    MultiEffect { anchors.fill: parent; visible: GraphicsInfo.api !== GraphicsInfo.Software && g.bg !== null; source: src
        blurEnabled: true; blurMax: 48; blur: 1.0; brightness: 0.06; saturation: 0.5
        maskEnabled: true; maskSource: m }
}
