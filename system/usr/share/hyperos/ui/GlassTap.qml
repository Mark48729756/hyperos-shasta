import QtQuick
Item { id: t
    property Item backdrop; property bool dark: false; property string n; property color c: "white"; property real sz: 17; property string tip: ""; signal clicked()
    width: 40; height: 40
    Accessible.role: Accessible.Button; Accessible.name: tip; Accessible.onPressAction: clicked()
    Item { id: body; x: goo.box.x; y: goo.box.y; width: goo.box.width; height: goo.box.height; readonly property real rad: Math.min(width, height) / 2
        Repeater { model: 4; Rectangle { anchors.fill: parent; anchors.margins: -index * 2 - 1; anchors.topMargin: -index; anchors.bottomMargin: -index * 2 - 3; radius: body.rad + index * 2; color: "transparent"; border.width: 2; border.color: Qt.rgba(0, 0, 0, 0.045 - index * 0.01) } }
        LiquidGlass { inApp: true; anchors.fill: parent; radius: body.rad; backdrop: t.backdrop; backdropRect: Qt.rect(t.x + body.x, t.y + body.y, body.width, body.height)
            strength: 16; bevel: 14; blurPx: 7; specular: t.dark ? 0.35 : 0.9; saturation: 1.35; dark: t.dark; tint: t.dark ? "#8c38383f" : "#80ffffff" }
        Rectangle { anchors.fill: parent; radius: body.rad; color: ma.containsMouse ? Qt.rgba(0.5, 0.5, 0.5, 0.12) : "transparent"; border.width: 1; border.color: t.dark ? "#24ffffff" : "#a6ffffff"; Behavior on color { ColorAnimation { duration: 120 } } } }
    Item { id: face; z: 2; anchors.fill: parent; property real radius: width / 2
        Icon { anchors.centerIn: parent; n: t.n; sz: t.sz; c: t.c }
        Goo { id: goo; press: 0.90; glow: 0.20 } }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: t.clicked(); onWheel: (e) => e.accepted = false }
}
