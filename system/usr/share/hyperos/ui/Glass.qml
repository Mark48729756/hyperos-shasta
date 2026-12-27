import QtQuick
import QtQuick.Shapes

Item {
    id: g
    property real radius: 20
    property bool dark: false
    property real tintOpacity: 1.0
    property real rim: 1.0
    property real sheen: 1.0
    property real depth: 1.0
    property color tint: dark ? "#1c1d22" : "#ffffff"
    property bool lit: true
    property bool pressed: false
    readonly property real r: Math.max(0, Math.min(radius, Math.min(width, height) / 2))

    Rectangle {
        anchors.fill: parent; radius: g.r
        color: Qt.rgba(g.tint.r, g.tint.g, g.tint.b, (g.dark ? 0.46 : 0.34) * Math.min(g.tintOpacity, 2) * (g.pressed ? 1.25 : 1))
        Behavior on color { ColorAnimation { duration: 120 } }
    }
    Rectangle {
        anchors.fill: parent; anchors.margins: 1; radius: Math.max(0, g.r - 1); visible: g.lit
        gradient: Gradient {
            GradientStop { position: 0.0;  color: Qt.rgba(1, 1, 1, (g.dark ? 0.16 : 0.42) * g.sheen) }
            GradientStop { position: 0.34; color: Qt.rgba(1, 1, 1, (g.dark ? 0.03 : 0.08) * g.sheen) }
            GradientStop { position: 0.62; color: "#00ffffff" }
            GradientStop { position: 1.0;  color: Qt.rgba(g.dark ? 1 : 0, g.dark ? 1 : 0, g.dark ? 1 : 0, g.dark ? 0.05 * g.sheen : 0.07 * g.depth) }
        }
    }
    Rectangle {
        anchors.fill: parent; anchors.margins: 1; radius: Math.max(0, g.r - 1); visible: g.lit && g.depth > 0
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#00000000" }
            GradientStop { position: 0.72; color: "#00000000" }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, (g.dark ? 0.22 : 0.08) * g.depth) }
        }
    }
    Shape {
        anchors.fill: parent; visible: g.lit && g.width > 4 && g.height > 4
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillRule: ShapePath.OddEvenFill; strokeColor: "transparent"; strokeWidth: 0
            fillGradient: ConicalGradient {
                centerX: g.width / 2; centerY: g.height / 2; angle: 0
                GradientStop { position: 0.00; color: Qt.rgba(1, 1, 1, 0.30 * g.rim) }
                GradientStop { position: 0.12; color: Qt.rgba(1, 1, 1, 0.62 * g.rim) }
                GradientStop { position: 0.25; color: Qt.rgba(1, 1, 1, 0.20 * g.rim) }
                GradientStop { position: 0.38; color: Qt.rgba(1, 1, 1, 0.22 * g.rim) }
                GradientStop { position: 0.50; color: Qt.rgba(1, 1, 1, 0.50 * g.rim) }
                GradientStop { position: 0.62; color: Qt.rgba(1, 1, 1, 0.95 * g.rim) }
                GradientStop { position: 0.75; color: Qt.rgba(1, 1, 1, 0.55 * g.rim) }
                GradientStop { position: 0.88; color: Qt.rgba(1, 1, 1, 0.30 * g.rim) }
                GradientStop { position: 1.00; color: Qt.rgba(1, 1, 1, 0.30 * g.rim) }
            }
            PathRectangle { x: 0; y: 0; width: g.width; height: g.height; radius: g.r }
            PathRectangle { x: 1.25; y: 1.25; width: Math.max(0, g.width - 2.5); height: Math.max(0, g.height - 2.5); radius: Math.max(0, g.r - 1.25) }
        }
        ShapePath {
            fillRule: ShapePath.OddEvenFill; strokeColor: "transparent"; strokeWidth: 0
            fillGradient: ConicalGradient {
                centerX: g.width / 2; centerY: g.height / 2; angle: 0
                GradientStop { position: 0.0;  color: Qt.rgba(1, 1, 1, 0.10 * g.rim) }
                GradientStop { position: 0.30; color: Qt.rgba(0, 0, 0, 0.10 * g.rim) }
                GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, 0.16 * g.rim) }
                GradientStop { position: 0.80; color: Qt.rgba(1, 1, 1, 0.20 * g.rim) }
                GradientStop { position: 1.0;  color: Qt.rgba(1, 1, 1, 0.10 * g.rim) }
            }
            PathRectangle { x: 2.5; y: 2.5; width: Math.max(0, g.width - 5); height: Math.max(0, g.height - 5); radius: Math.max(0, g.r - 2.5) }
            PathRectangle { x: 3.5; y: 3.5; width: Math.max(0, g.width - 7); height: Math.max(0, g.height - 7); radius: Math.max(0, g.r - 3.5) }
        }
    }
    Rectangle { anchors.fill: parent; radius: g.r; color: "transparent"; border.width: 1; border.color: g.dark ? "#59000000" : "#14000000"; z: -0.5; anchors.margins: -0.5 }
}
