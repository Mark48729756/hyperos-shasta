import QtQuick

Item {
    id: b
    property string label: ""
    property bool dark: false
    property bool accent: false
    property real radius: height / 2
    property alias hovered: ma.containsMouse
    property color textColor: accent ? "white" : (dark ? "#f2f2f5" : "#1d1d1f")
    signal clicked()
    implicitWidth: t.implicitWidth + 32; implicitHeight: 32
    scale: ma.containsMouse ? 1.02 : 1.0
    Goo {}
    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack; easing.overshoot: 2.0 } }
    Glass { anchors.fill: parent; radius: b.radius; dark: b.dark; pressed: ma.pressed
        tint: b.accent ? "#0a84ff" : (b.dark ? "#2a2b32" : "#ffffff"); tintOpacity: b.accent ? 2.0 : (ma.containsMouse ? 1.35 : 1.0) }
    Text { id: t; anchors.centerIn: parent; text: b.label; color: b.textColor; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: b.clicked() }
}
