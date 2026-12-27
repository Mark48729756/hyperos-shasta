import QtQuick
Item { id: b
    property Item backdrop; property bool dark: false; property real radius: height / 2; property real blurPx: 7
    Repeater { model: 4; Rectangle { anchors.fill: parent; anchors.margins: -index * 2 - 1; anchors.topMargin: -index; anchors.bottomMargin: -index * 2 - 3; radius: b.radius + index * 2; color: "transparent"; border.width: 2; border.color: Qt.rgba(0, 0, 0, 0.045 - index * 0.01) } }
    LiquidGlass { inApp: true; anchors.fill: parent; radius: b.radius; backdrop: b.backdrop; backdropRect: Qt.rect(b.x, b.y, b.width, b.height)
        strength: 16; bevel: 14; blurPx: b.blurPx; specular: b.dark ? 0.35 : 0.9; saturation: 1.35; dark: b.dark; tint: b.dark ? "#8c38383f" : "#80ffffff" }
    Rectangle { anchors.fill: parent; radius: b.radius; color: "transparent"; border.width: 1; border.color: b.dark ? "#24ffffff" : "#a6ffffff" }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: (e) => e.accepted = false }
}
