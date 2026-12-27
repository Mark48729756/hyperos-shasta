import QtQuick
import QtQuick.Window
import "../ui"

Window {
    id: w
    readonly property bool dark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
    visible: true; color: "transparent"; title: "HyperPower"
    flags: Qt.Dialog | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    width: 380; height: 250
    readonly property int tx: Math.round((Screen.width - width) / 2)
    readonly property int ty: Math.round((Screen.height - height) / 3)
    x: tx; y: ty
    Timer { interval: 250; running: true; onTriggered: { try { blur.setBlur(8, 8, w.width - 16, w.height - 16, 22) } catch (e) { } } }
    function snap() { if (w.x !== tx) w.x = tx; if (w.y !== ty) w.y = ty }
    onXChanged: snap(); onYChanged: snap()
    Timer { interval: 30; repeat: true; running: true; property int n: 0; onTriggered: { w.snap(); if (++n > 50) running = false } }

    Item {
        id: card; anchors.fill: parent; focus: true
        Keys.onEscapePressed: backend.cancel()
        Keys.onReturnPressed: backend.confirm()
        Keys.onEnterPressed: backend.confirm()
        scale: 0.92; opacity: 0
        ParallelAnimation { running: true
            NumberAnimation { target: card; property: "scale"; to: 1; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
            NumberAnimation { target: card; property: "opacity"; to: 1; duration: 140 } }
        Glass { anchors.fill: parent; anchors.margins: 8; radius: 22; dark: w.dark; tintOpacity: 2.0; sheen: 1.0; rim: 1.2 }
        Column {
            anchors.centerIn: parent; spacing: 10; width: parent.width - 64
            Rectangle { width: 56; height: 56; radius: 28; anchors.horizontalCenter: parent.horizontalCenter
                color: "#0a6cff"
                Icon { anchors.centerIn: parent; n: "power"; sz: 30 } }
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: backend.title
                font.family: "Inter"; font.pixelSize: 17; font.weight: Font.DemiBold; color: w.dark ? "#f2f2f5" : "#1d1d1f" }
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: backend.body + qsTr("\nАвтоматически через ") + backend.secondsLeft + qsTr(" с.")
                font.family: "Inter"; font.pixelSize: 12; color: w.dark ? "#9a9aa4" : "#6e6e76" }
            Item { width: 1; height: 4 }
            Row { spacing: 10; anchors.horizontalCenter: parent.horizontalCenter
                GlassButton { width: 140; height: 36; label: qsTr("Отмена"); dark: w.dark; onClicked: backend.cancel() }
                GlassButton { width: 140; height: 36; label: backend.okLabel; dark: w.dark; accent: true; onClicked: backend.confirm() }
            }
        }
    }
}
