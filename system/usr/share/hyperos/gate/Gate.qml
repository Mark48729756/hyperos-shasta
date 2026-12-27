import QtQuick
import QtQuick.Window
import "../ui"

Window { id: w
    width: 400; height: 400; minimumWidth: 400; maximumWidth: 400; visible: true; color: "transparent"; title: app.name; flags: Qt.Window | Qt.FramelessWindowHint
    property bool dark: app.dark
    Component.onCompleted: blur.setArea(0, 0, width, height, 28, 14)
    Timer { interval: 250; running: true; onTriggered: blur.setBlur(0, 0, w.width, w.height, 28) }
    GlassMark { visible: blur.fx; win: plate.parent; pr: 28; px: 0; py: 0; pw: plate.width; ph: plate.height }
    Rectangle { id: plate; anchors.fill: parent; radius: 28; border.width: 1; border.color: w.dark ? "#3dffffff" : "#80ffffff"; color: blur.fx ? (w.dark ? "#b31c1c22" : "#a6f2f2f7") : (w.dark ? "#f51c1c22" : "#f5f2f2f7") }
    Item { width: parent.width; height: 46; DragHandler { target: null; onActiveChanged: if (active) w.startSystemMove() } }
    Rectangle { x: 18; y: 18; width: 14; height: 14; radius: 7; color: "#ff5f57"; border.width: 1; border.color: "#26000000"; MouseArea { anchors.fill: parent; anchors.margins: -5; onClicked: Qt.quit() } }
    GateCard { anchors.centerIn: parent; anchors.verticalCenterOffset: 6; dark: w.dark; icon: app.icon; title: app.name; note: gate.face ? qsTr("Посмотрите в камеру или введите пароль") : qsTr("Введите пароль, чтобы открыть") }
    Shortcut { sequence: "Escape"; onActivated: Qt.quit() }
}
