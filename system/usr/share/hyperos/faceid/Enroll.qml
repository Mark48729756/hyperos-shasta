import QtQuick
import QtQuick.Window
import "../ui"

Window {
    id: w
    width: 460; height: 640
    x: Screen.virtualX + Math.round((Screen.width - width) / 2); y: Screen.virtualY
    visible: true; color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool
    property bool closing: false
    readonly property bool done: backend.status === "done"
    readonly property bool bad: backend.status === "error"
    function finish() { if (closing) return; closing = true; backend.stop(); outAnim.start() }

    Item { id: root; anchors.fill: parent; focus: true; Keys.onEscapePressed: w.finish()
        Repeater { model: 10; Rectangle { x: pill.x - index * 2; y: pill.y + 6 - index; width: pill.width + index * 4; height: pill.height + index * 3; radius: pill.radius + index * 2; color: "black"; opacity: 0.028 * body.opacity } }
        Rectangle { id: pill
            x: (parent.width - width) / 2; y: -60; width: 126; height: 36; radius: 18
            gradient: Gradient { GradientStop { position: 0; color: "#101114" } GradientStop { position: 1; color: "#050506" } }
            border.width: 1; border.color: "#2bffffff"
            Item { id: body; anchors.fill: parent; opacity: 0; visible: opacity > 0; scale: 0.96 + 0.04 * opacity
                Text { anchors.horizontalCenter: parent.horizontalCenter; y: 30; text: "HyperID"; color: "#ffffff"; font.family: "Inter"; font.pixelSize: 24; font.weight: Font.Bold }
                Text { anchors.horizontalCenter: parent.horizontalCenter; y: 62; text: qsTr("Компьютер запомнит ваше лицо"); color: "#99ffffff"; font.family: "Inter"; font.pixelSize: 14 }

                Item { id: cam; anchors.horizontalCenter: parent.horizontalCenter; y: 116; width: 256; height: 256
                    readonly property real live: w.done ? 0 : 1
                    Repeater { model: 8; Rectangle { anchors.centerIn: parent; width: 262 + index * 12; height: width; radius: width / 2; color: "transparent"; border.width: 8; border.color: w.bad ? "#ff453a" : w.done ? "#30d158" : "#0a84ff"; opacity: 0.055 - index * 0.0062; Behavior on border.color { ColorAnimation { duration: 400 } } } }
                    Rectangle { anchors.centerIn: parent; width: 232; height: 232; radius: 116; color: "#17181c" }
                    Image { id: pic; anchors.centerIn: parent; width: 232; height: 232; cache: false; smooth: true; mipmap: true; source: "image://cam/f" + backend.frameN
                        opacity: backend.frameN > 0 && !w.done ? 1 : 0; scale: w.done ? 0.9 : 1; Behavior on opacity { NumberAnimation { duration: 320 } } Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } } }
                    Repeater { model: 72
                        Item { id: tk; required property int index; readonly property bool on: w.done || backend.filled[Math.floor(index / 3)] === true
                            anchors.centerIn: parent; width: 1; height: 1; rotation: (index + 0.5) * 5 - 90
                            property real k: on ? 1 : 0; Behavior on k { NumberAnimation { duration: 340; easing.type: Easing.OutBack } }
                            Rectangle { x: -1.5; y: -138 - 9 * tk.k; width: 3; height: 9 + 9 * tk.k; radius: 1.5; antialiasing: true; color: tk.on ? "#30d158" : "#4dffffff"; Behavior on color { ColorAnimation { duration: 220 } } } } }
                    Item { anchors.centerIn: parent; width: 1; height: 1; visible: opacity > 0; opacity: backend.frameN === 0 && !w.bad ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 250 } }
                        RotationAnimation on rotation { from: 0; to: 360; duration: 1300; loops: Animation.Infinite; running: backend.frameN === 0 && !w.bad }
                        Repeater { model: 14; Item { width: 1; height: 1; rotation: -index * 5; Rectangle { x: -1.5; y: -142; width: 3; height: 14; radius: 1.5; antialiasing: true; color: "#5ab0ff"; opacity: 1 - index / 14 } } } }
                    Text { anchors.centerIn: parent; visible: w.bad; text: "!"; color: "#ff453a"; font.family: "Inter"; font.pixelSize: 90; font.weight: Font.Bold }
                    FaceIcon { anchors.centerIn: parent; size: 132; mode: w.done ? "ok" : "idle"; visible: w.done } }

                Text { anchors.horizontalCenter: parent.horizontalCenter; y: 428; width: parent.width - 56; horizontalAlignment: Text.AlignHCenter; text: backend.hint; color: w.bad ? "#ff6961" : "#ffffff"; wrapMode: Text.Wrap
                    font.family: "Inter"; font.pixelSize: 19; font.weight: Font.DemiBold }
                Row { anchors.horizontalCenter: parent.horizontalCenter; y: 500; spacing: 26; visible: !w.bad
                    Repeater { model: [qsTr("Прямо"), qsTr("По кругу"), qsTr("Моргнуть")]
                        Row { spacing: 8; readonly property bool past: backend.step > index; readonly property bool now: backend.step === index && !w.done
                            Rectangle { width: 20; height: 20; radius: 10; anchors.verticalCenter: parent.verticalCenter; color: parent.past ? "#30d158" : parent.now ? "#0a84ff" : "#26ffffff"; Behavior on color { ColorAnimation { duration: 240 } }
                                Icon { anchors.centerIn: parent; visible: parent.parent.past; n: "check"; sz: 13 }
                Text { anchors.centerIn: parent; visible: !parent.parent.past; text: index + 1; color: "white"; font.family: "Inter"; font.pixelSize: 11; font.weight: Font.Bold } }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: modelData; color: parent.now || parent.past ? "#ffffff" : "#80ffffff"; font.family: "Inter"; font.pixelSize: 13 } } } }
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 550; width: 150; height: 42; radius: 21; color: cancelMa.pressed ? "#40ffffff" : cancelMa.containsMouse ? "#33ffffff" : "#24ffffff"; opacity: w.done ? 0 : 1; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: 200 } }
                    scale: cancelMa.pressed ? 0.95 : 1; Behavior on scale { NumberAnimation { duration: 120 } }
                    Text { anchors.centerIn: parent; text: w.bad ? qsTr("Закрыть") : qsTr("Отмена"); color: "#ffffff"; font.family: "Inter"; font.pixelSize: 15; font.weight: Font.DemiBold }
                    MouseArea { id: cancelMa; anchors.fill: parent; hoverEnabled: true; onClicked: w.finish() } }
            }
        }
    }
    SequentialAnimation { id: inAnim
        NumberAnimation { target: pill; property: "y"; to: 12; duration: 420; easing.type: Easing.OutCubic }
        ParallelAnimation {
            NumberAnimation { target: pill; property: "width"; to: 420; duration: 560; easing.type: Easing.OutBack; easing.overshoot: 0.7 }
            NumberAnimation { target: pill; property: "height"; to: 612; duration: 560; easing.type: Easing.OutBack; easing.overshoot: 0.7 }
            NumberAnimation { target: pill; property: "radius"; to: 46; duration: 480; easing.type: Easing.OutCubic }
            SequentialAnimation { PauseAnimation { duration: 260 } NumberAnimation { target: body; property: "opacity"; to: 1; duration: 300 } } } }
    SequentialAnimation { id: outAnim
        NumberAnimation { target: body; property: "opacity"; to: 0; duration: 150 }
        ParallelAnimation {
            NumberAnimation { target: pill; property: "width"; to: 126; duration: 360; easing.type: Easing.InOutCubic }
            NumberAnimation { target: pill; property: "height"; to: 36; duration: 360; easing.type: Easing.InOutCubic }
            NumberAnimation { target: pill; property: "radius"; to: 18; duration: 360 } }
        NumberAnimation { target: pill; property: "y"; to: -60; duration: 280; easing.type: Easing.InCubic }
        ScriptAction { script: Qt.quit() } }
    Component.onCompleted: inAnim.start()
    onDoneChanged: if (done) doneTimer.start()
    Timer { id: doneTimer; interval: 1900; onTriggered: w.finish() }
}
