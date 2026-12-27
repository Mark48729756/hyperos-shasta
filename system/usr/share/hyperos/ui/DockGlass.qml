import QtQuick

Item {
    id: g
    property Item wallpaper
    property point origin: Qt.point(0, 0)
    property size screenSize: Qt.size(1920, 1080)
    property real radius: 28
    property real bevel: 22
    property real strength: 18
    property real blurPx: 14
    property real specular: 1.0
    property real depth: 1.0
    property real bodyAlpha: 0.88
    property color tint: "#1fffffff"
    property bool dark: false
    readonly property bool ok: true

    Glass {
        anchors.fill: parent; radius: g.radius; dark: g.dark; tintOpacity: 0.9; sheen: 1.1; rim: 1.15; depth: 0.8
    }
}
