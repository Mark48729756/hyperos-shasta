import QtQuick
import "../ui"
import "../faceid"

Column { id: card
    property bool dark: false; property string title: ""; property string note: ""; property string icon: ""
    readonly property color fg: dark ? "#f5f5f7" : "#1d1d1f"; readonly property color sub: dark ? "#a1a1a8" : "#6e6e73"
    spacing: 14; width: 300
    function begin() { pw.text = ""; pw.forceActiveFocus(); gate.start() }
    Component.onCompleted: begin()
    Item { anchors.horizontalCenter: parent.horizontalCenter; width: 92; height: 92
        Rectangle { anchors.fill: parent; radius: 30; color: "#0b0b0d"; visible: gate.face || card.icon === "" }
        FaceIcon { anchors.centerIn: parent; size: 62; visible: gate.face || card.icon === ""; mode: gate.state }
        Image { anchors.fill: parent; visible: !gate.face && card.icon !== ""; source: visible ? "image://theme/" + card.icon : ""; sourceSize: Qt.size(184, 184); mipmap: true } }
    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: card.title; color: card.fg; font.family: "Inter"; font.pixelSize: 20; font.weight: Font.Bold }
    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: gate.state === "fail" ? "#ff453a" : card.sub; font.family: "Inter"; font.pixelSize: 13; text: gate.hint !== "" ? gate.hint : card.note }
    Rectangle { id: box; width: parent.width; height: 42; radius: 21; color: card.dark ? "#26ffffff" : "#12000000"; border.width: pw.activeFocus ? 1.5 : 1; border.color: gate.state === "fail" ? "#ff453a" : pw.activeFocus ? "#0a84ff" : (card.dark ? "#33ffffff" : "#1f000000")
        TextInput { id: pw; anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 48; verticalAlignment: TextInput.AlignVCenter; echoMode: TextInput.Password; passwordCharacter: "•"; color: card.fg; font.family: "Inter"; font.pixelSize: 15; clip: true; selectByMouse: true; enabled: !gate.busy
            onAccepted: gate.password(text)
            Text { anchors.verticalCenter: parent.verticalCenter; visible: pw.text === ""; text: qsTr("Пароль"); color: card.sub; font: pw.font } }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 5; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 16; color: "#0a84ff"; opacity: pw.text === "" || gate.busy ? 0.4 : 1; Goo { press: 0.9 }
            Icon { anchors.centerIn: parent; n: "go"; sz: 17 } MouseArea { anchors.fill: parent; onClicked: gate.password(pw.text) } }
        SequentialAnimation { id: shake; NumberAnimation { target: box; property: "x"; to: -10; duration: 45 } NumberAnimation { target: box; property: "x"; to: 10; duration: 70 } NumberAnimation { target: box; property: "x"; to: -6; duration: 60 } NumberAnimation { target: box; property: "x"; to: 0; duration: 45 } } }
    Connections { target: gate; function onChanged() { if (gate.state === "fail" && !gate.busy && pw.text !== "") { pw.text = ""; shake.restart(); pw.forceActiveFocus() } } }
    Text { visible: gate.face && gate.state !== "scan" && gate.state !== "ok"; anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("Попробовать лицо ещё раз"); color: "#0a84ff"; font.family: "Inter"; font.pixelSize: 13; MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: gate.start() } }
}
