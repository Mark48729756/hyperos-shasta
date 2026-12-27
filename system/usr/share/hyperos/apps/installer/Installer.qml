import QtQuick
import QtQuick.Controls
import "../../ui"

ApplicationWindow {
    id: win
    width: 560; height: 360; visible: true; title: qsTr("Установка ") + backend.name
    color: "transparent"; flags: Qt.Window | Qt.FramelessWindowHint
    property bool dark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
    property color txt: dark ? "#f2f2f5" : "#1d1d1f"
    property color sub: dark ? "#a3a3ad" : "#6e6e76"
    property string phase: "idle"

    Component.onCompleted: { blur.setArea(0, 0, width, height, 24, 14); blurT.start() }
    Timer { id: blurT; interval: 250; onTriggered: blur.setBlur(0, 0, win.width, win.height, 24) }
    GlassMark { visible: blur.fx; win: plate.parent; pr: 24; px: 0; py: 0; pw: plate.width; ph: plate.height }
    Rectangle { id: plate
        anchors.fill: parent; radius: 24; clip: true
        color: blur.fx ? (dark ? "#b31c1c22" : "#8cf2f2f7") : (dark ? "#f0282a32" : "#f2f7f8fb")
        border.width: 1; border.color: dark ? "#3dffffff" : "#80ffffff"
        Rectangle { width: parent.width; height: 40; color: "transparent"
            DragHandler { onActiveChanged: if (active) win.startSystemMove() }
            Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Repeater { model: ["#ff5f57", "#febc2e", "#28c840"]
                    Rectangle { width: 14; height: 14; radius: 5; color: modelData
                        MouseArea { anchors.fill: parent; onClicked: if (index === 0) Qt.quit() } } } }
            Text { anchors.centerIn: parent; text: qsTr("Установка ") + backend.name; color: txt; font.bold: true } }

        Text { y: 62; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: backend.name
            font.pixelSize: 34; font.bold: true; color: txt }
        Text { y: 112; width: parent.width; horizontalAlignment: Text.AlignHCenter; color: sub
            text: win.phase === "done" ? qsTr("Установлено") : win.phase === "error" ? qsTr("Не удалось установить") : qsTr("Перетащите иконку в папку «Приложения»") }

        Text { y: 136; width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 12
            text: backend.trust; color: backend.trusted ? "#28c840" : (backend.allowed ? "#ff9f0a" : "#ff453a") }

        Image { x: 215; y: 190; width: 120; height: 32; source: assets + "/dragarrow.svg"; sourceSize: Qt.size(240, 64); opacity: .8 }

        Rectangle { id: dir; x: parent.width - 190; y: 150; width: 130; height: 110; radius: 14
            color: drop.containsDrag ? (dark ? "#3a3d48" : "#dfe3ea") : "transparent"
            Image { anchors.fill: parent; anchors.margins: 10; source: assets + "/appfolder.svg"; fillMode: Image.PreserveAspectFit }
            DropArea { id: drop; anchors.fill: parent
                onDropped: { win.phase = "copying"; icon.visible = false; bar.value = 0; anim.start() } } }
        Text { x: dir.x; y: dir.y + 118; width: dir.width; horizontalAlignment: Text.AlignHCenter; text: qsTr("Приложения"); color: txt }

        Item { id: slot; x: 60; y: 150; width: 130; height: 110
            Image { id: icon; width: 96; height: 96; x: 17; y: 0; source: backend.iconUrl; sourceSize: Qt.size(192, 192)
                Drag.active: dragger.drag.active; Drag.hotSpot.x: 48; Drag.hotSpot.y: 48
                MouseArea { id: dragger; anchors.fill: parent; drag.target: icon; cursorShape: Qt.OpenHandCursor
                    enabled: win.phase === "idle" && backend.allowed
                    onReleased: { if (drop.containsDrag) icon.Drag.drop(); else back.start() } }
                ParallelAnimation { id: back
                    NumberAnimation { target: icon; property: "x"; to: 17; duration: 350; easing.type: Easing.OutBack }
                    NumberAnimation { target: icon; property: "y"; to: 0; duration: 350; easing.type: Easing.OutBack } } }
        }
        Text { x: slot.x; y: slot.y + 118; width: slot.width; horizontalAlignment: Text.AlignHCenter; text: backend.name; color: txt }

        ProgressBar { id: bar; x: 160; y: 300; width: 240; visible: win.phase === "copying"; from: 0; to: 1
            NumberAnimation { id: anim; target: bar; property: "value"; from: 0; to: 1; duration: 1300
                onFinished: backend.install() } }
        Connections { target: backend; function onDone(r) { win.phase = r === "ok" ? "done" : "error" } }
    }
}
