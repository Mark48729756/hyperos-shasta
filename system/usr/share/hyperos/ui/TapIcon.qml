import QtQuick
Rectangle { id: t; property string n; property color c: "white"; property real sz: 18; property bool on: false; property color onColor: "#0a84ff"; property string tip: ""; signal clicked()
    width: 34; height: width; radius: width / 2; color: ma.containsMouse ? Qt.rgba(0.5, 0.5, 0.5, 0.16) : "transparent"; Behavior on color { ColorAnimation { duration: 120 } }
    Accessible.role: Accessible.Button; Accessible.name: tip
    Goo { press: 0.84; glow: 0.18 }
    Icon { anchors.centerIn: parent; n: t.n; sz: t.sz; c: t.on ? t.onColor : t.c }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: t.clicked() } }
