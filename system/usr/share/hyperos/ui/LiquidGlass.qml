import QtQuick

Item {
    id: g
    property Item backdrop
    property rect backdropRect: Qt.rect(0, 0, 1, 1)
    property real radius: 24
    property real strength: 22
    property real bevel: 28
    property real ior: 1.5
    property real dispersion: 0.08
    property real blurPx: 3
    property real specular: 1.0
    property real saturation: 1.15
    property real press: 0
    property real depth: 1.0
    property vector3d light: Qt.vector3d(-0.55, -0.70, 0.45)
    property color tint: "#12ffffff"
    property bool dark: false
    property bool shadow: false
    property real bodyOpacity: 1.0
    property bool inApp: false
    readonly property bool plain: !inApp && typeof blur !== "undefined" && blur !== null && blur.fx === true
    readonly property real margin: Math.ceil(strength + bevel * 0.8 + 6)
    readonly property bool ok: fx.status !== ShaderEffect.Error

    Repeater {
        model: g.shadow ? 5 : 0
        Rectangle {
            z: -1; x: -index; y: 2 + index * 2.2; width: g.width + index * 2; height: g.height + index
            radius: g.radius + index; color: "#000000"; opacity: 0.028
        }
    }
    ShaderEffectSource {
        id: src
        sourceItem: g.backdrop
        sourceRect: Qt.rect(g.backdropRect.x - g.margin, g.backdropRect.y - g.margin, g.backdropRect.width + 2 * g.margin, g.backdropRect.height + 2 * g.margin)
        live: true; recursive: false; hideSource: false; visible: false; smooth: true; mipmap: true
    }
    ShaderEffect {
        id: fx
        anchors.fill: parent
        visible: g.backdrop !== null && !g.plain; opacity: g.bodyOpacity
        property variant source: src
        property size size: Qt.size(g.width, g.height)
        property real margin: g.margin
        property real radius: g.radius
        property real strength: g.strength
        property real bevel: g.bevel
        property real ior: g.ior
        property real dispersion: g.dispersion
        property real blurPx: g.blurPx
        property real specular: g.specular
        property real press: g.press
        property real saturation: g.saturation
        property color tint: g.tint
        property vector3d light: g.light
        fragmentShader: Qt.resolvedUrl("liquidglass.frag.qsb")
    }
    Glass {
        anchors.fill: parent; radius: g.radius; visible: !g.ok && !g.plain; dark: g.dark
    }
}
