import QtQuick
import QtQuick.Controls
import "../../ui"

ApplicationWindow {
    id: win
    width: 560; height: 400; visible: true; title: qsTr("Установка ") + backend.name
    color: "transparent"; flags: Qt.Window | Qt.FramelessWindowHint
    property bool dark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
    property color txt: dark ? "#f2f2f5" : "#1d1d1f"
    property color sub: dark ? "#a3a3ad" : "#6e6e76"
    property color panel: dark ? "#f02a2c36" : "#f5f2f3f8"
    // idle -> (auth) -> installing -> done | error
    property string phase: "idle"
    property string errText: ""
    property bool busy: false

    function begin() {
        icon.visible = false
        if (backend.needsPassword) { win.phase = "auth"; pw.text = ""; pw.forceActiveFocus() }
        else { win.phase = "installing"; bar.value = 0; msg.text = qsTr("Подготовка…"); backend.start("") }
    }
    function submit() {
        if (win.busy || pw.text.length === 0) return
        win.busy = true; err.text = ""; backend.start(pw.text)
    }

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
                    Rectangle { width: 14; height: 14; radius: 7; color: modelData
                        MouseArea { anchors.fill: parent; onClicked: if (index === 0) Qt.quit() } } } }
            Text { anchors.centerIn: parent; text: qsTr("Установка ") + backend.name; color: txt; font.bold: true } }

        Text { y: 56; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: backend.name
            font.pixelSize: 32; font.bold: true; color: txt; elide: Text.ElideRight }
        Text { y: 100; width: parent.width - 80; x: 40; horizontalAlignment: Text.AlignHCenter; color: sub; elide: Text.ElideRight
            text: win.phase === "done" ? qsTr("Установлено") : win.phase === "error" ? qsTr("Не удалось установить")
                : win.phase === "installing" ? qsTr("Идёт установка…") : qsTr("Перетащите иконку в папку «Приложения»") }
        Text { y: 124; width: parent.width - 80; x: 40; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 12; elide: Text.ElideRight
            color: backend.allowed ? sub : "#ff453a"
            text: backend.statusLine + (backend.sizeText !== "" && backend.allowed ? "  ·  " + backend.sizeText : "") }
        Text { y: 142; width: parent.width - 80; x: 40; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 12; color: sub; elide: Text.ElideRight
            text: backend.descr }

        Image { x: 215; y: 215; width: 120; height: 32; source: assets + "/dragarrow.svg"; sourceSize: Qt.size(240, 64); opacity: .8
            visible: win.phase === "idle" }

        Rectangle { id: dir; x: parent.width - 190; y: 175; width: 130; height: 110; radius: 14
            visible: win.phase === "idle" || win.phase === "auth"
            color: drop.containsDrag ? (dark ? "#3a3d48" : "#dfe3ea") : "transparent"
            Image { anchors.fill: parent; anchors.margins: 10; source: assets + "/appfolder.svg"; fillMode: Image.PreserveAspectFit }
            DropArea { id: drop; anchors.fill: parent; onDropped: win.begin() } }
        Text { x: dir.x; y: dir.y + 118; width: dir.width; horizontalAlignment: Text.AlignHCenter; text: qsTr("Приложения"); color: txt
            visible: dir.visible }

        Item { id: slot; x: 60; y: 175; width: 130; height: 110
            Image { id: icon; width: 96; height: 96; x: 17; y: 0; source: backend.iconUrl; sourceSize: Qt.size(192, 192); fillMode: Image.PreserveAspectFit
                Drag.active: dragger.drag.active; Drag.hotSpot.x: 48; Drag.hotSpot.y: 48
                MouseArea { id: dragger; anchors.fill: parent; drag.target: icon; cursorShape: Qt.OpenHandCursor
                    enabled: win.phase === "idle" && backend.allowed
                    onReleased: { if (drop.containsDrag) icon.Drag.drop(); else back.start() } }
                ParallelAnimation { id: back
                    NumberAnimation { target: icon; property: "x"; to: 17; duration: 350; easing.type: Easing.OutBack }
                    NumberAnimation { target: icon; property: "y"; to: 0; duration: 350; easing.type: Easing.OutBack } } } }
        Text { x: slot.x; y: slot.y + 118; width: slot.width; horizontalAlignment: Text.AlignHCenter; text: backend.name; color: txt; elide: Text.ElideRight
            visible: win.phase === "idle" || win.phase === "auth" }

        Image { visible: win.phase === "installing" || win.phase === "done"; width: 96; height: 96; x: (parent.width - 96) / 2; y: 168
            source: backend.iconUrl; sourceSize: Qt.size(192, 192); fillMode: Image.PreserveAspectFit }
        ProgressBar { id: bar; x: 130; y: 290; width: parent.width - 260; visible: win.phase === "installing"; from: 0; to: 1
            Behavior on value { NumberAnimation { duration: 180 } } }
        Text { id: msg; x: 40; y: 312; width: parent.width - 80; horizontalAlignment: Text.AlignHCenter; color: sub; font.pixelSize: 12; elide: Text.ElideRight
            visible: win.phase === "installing" }

        Rectangle { visible: win.phase === "done"; width: 30; height: 30; radius: 15; color: "#28c840"; x: (parent.width - 30) / 2 + 40; y: 238
            Icon { anchors.centerIn: parent; n: "check"; sz: 20 } }
        Row { visible: win.phase === "done"; anchors.horizontalCenter: parent.horizontalCenter; y: 300; spacing: 12
            Rectangle { visible: backend.canOpen; width: 120; height: 34; radius: 10; color: "#0a84ff"
                Text { anchors.centerIn: parent; text: qsTr("Открыть"); color: "white"; font.bold: true }
                MouseArea { anchors.fill: parent; onClicked: { backend.openApp(); Qt.quit() } } }
            Rectangle { width: 120; height: 34; radius: 10; color: dark ? "#4a4d5a" : "#dcdfe6"
                Text { anchors.centerIn: parent; text: qsTr("Готово"); color: txt }
                MouseArea { anchors.fill: parent; onClicked: Qt.quit() } } }

        Text { visible: win.phase === "error"; x: 40; y: 180; width: parent.width - 80; height: 110; wrapMode: Text.Wrap; color: "#ff453a"
            font.pixelSize: 12; elide: Text.ElideRight; text: win.errText }
        Rectangle { visible: win.phase === "error"; x: (parent.width - 120) / 2; y: 320; width: 120; height: 34; radius: 10; color: dark ? "#4a4d5a" : "#dcdfe6"
            Text { anchors.centerIn: parent; text: qsTr("Закрыть"); color: txt }
            MouseArea { anchors.fill: parent; onClicked: Qt.quit() } }

        Rectangle { id: sheet; width: 380; height: 216; radius: 14; x: (parent.width - width) / 2
            y: win.phase === "auth" ? 48 : -height - 20; color: win.panel
            border.width: 1; border.color: dark ? "#40ffffff" : "#33000000"
            Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            SequentialAnimation { id: shake
                NumberAnimation { target: sheet; property: "x"; to: (win.width - sheet.width) / 2 + 12; duration: 50 }
                NumberAnimation { target: sheet; property: "x"; to: (win.width - sheet.width) / 2 - 12; duration: 70 }
                NumberAnimation { target: sheet; property: "x"; to: (win.width - sheet.width) / 2 + 8; duration: 60 }
                NumberAnimation { target: sheet; property: "x"; to: (win.width - sheet.width) / 2; duration: 50 } }
            Rectangle { x: 20; y: 18; width: 52; height: 52; radius: 26; color: "#8e8e93"
                Text { anchors.centerIn: parent; text: backend.userLetter; color: "white"; font.pixelSize: 24; font.bold: true } }
            Text { x: 86; y: 16; width: parent.width - 106; wrapMode: Text.Wrap; color: txt; font.bold: true; text: qsTr("Установщик вносит изменения в систему") }
            Text { x: 86; y: 38; width: parent.width - 106; wrapMode: Text.Wrap; color: sub; font.pixelSize: 12
                text: qsTr("Введите пароль пользователя «") + backend.userName + qsTr("», чтобы разрешить установку.") }
            TextField { id: pw; x: 20; y: 92; width: parent.width - 40; height: 34; passwordCharacter: "•"; echoMode: TextInput.Password; placeholderText: qsTr("Пароль")
                enabled: !win.busy; color: txt
                background: Rectangle { radius: 8; color: dark ? "#33ffffff" : "#ffffff"; border.width: 1; border.color: dark ? "#40ffffff" : "#33000000" }
                Keys.onReturnPressed: win.submit(); Keys.onEnterPressed: win.submit(); Keys.onEscapePressed: Qt.quit() }
            Text { id: err; x: 20; y: 132; width: parent.width - 40; color: "#ff453a"; font.pixelSize: 12 }
            Row { anchors.right: parent.right; anchors.rightMargin: 20; y: 160; spacing: 10
                Rectangle { width: 96; height: 32; radius: 9; color: dark ? "#4a4d5a" : "#dcdfe6"
                    Text { anchors.centerIn: parent; text: qsTr("Отмена"); color: txt }
                    MouseArea { anchors.fill: parent; onClicked: Qt.quit() } }
                Rectangle { width: 120; height: 32; radius: 9; color: "#0a84ff"; opacity: (pw.text.length > 0 && !win.busy) ? 1 : .5
                    Text { anchors.centerIn: parent; text: win.busy ? qsTr("Проверка…") : qsTr("Установить"); color: "white"; font.bold: true }
                    MouseArea { anchors.fill: parent; onClicked: win.submit() } } } }

        Connections { target: backend
            function onProgress(v, m) { if (win.phase !== "installing") { win.phase = "installing"; win.busy = false }; bar.value = v; msg.text = m }
            function onAuthFailed(t) { win.busy = false; err.text = t; pw.text = ""; shake.start(); pw.forceActiveFocus() }
            function onFinished(ok, m) { win.busy = false; win.errText = m; win.phase = ok ? "done" : "error" } }
    }
}
