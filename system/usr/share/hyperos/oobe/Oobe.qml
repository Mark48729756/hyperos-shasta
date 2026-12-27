import QtQuick
import QtQuick.Window
import "../ui"

Window {
    id: win
    visible: true; visibility: Window.FullScreen; title: qsTr("Добро пожаловать")
    color: "#1f5f86"
    property bool dark: false
    property int page: 0
    property string wall: ""
    property int topLayer: 0; property var layers: [wallNow, wallNow]
    onWallChanged: { var t = 1 - topLayer, l = layers.slice(); l[t] = wall; layers = l; topLayer = t }
    property int shownPage: 0; property int dir: 1
    onPageChanged: { dir = page > shownPage ? 1 : -1; turn.restart() }
    SequentialAnimation { id: turn
        ParallelAnimation { NumberAnimation { target: body; property: "seen"; to: 0; duration: 70 } NumberAnimation { target: body; property: "shift"; to: -26 * win.dir; duration: 70; easing.type: Easing.InQuad } }
        ScriptAction { script: { win.shownPage = win.page; body.shift = 34 * win.dir; if (win.page === win.last) settle.restart() } }
        ParallelAnimation { NumberAnimation { target: body; property: "seen"; to: 1; duration: 150 } NumberAnimation { target: body; property: "shift"; to: 0; duration: 240; easing.type: Easing.OutCubic } } }
    Timer { id: settle; interval: 420; onTriggered: backend.settle() }
    property string accent: "#0a84ff"
    readonly property int last: 5
    readonly property color fg: dark ? "#ffffff" : "#1d1d1f"
    readonly property color sub: dark ? "#c4c4cc" : "#4a4a50"
    readonly property color card: dark ? "#40ffffff" : "#a6ffffff"
    readonly property var titles: [qsTr("Здравствуйте") + (userName ? ", " + userName : ""), qsTr("Тема оформления"), qsTr("Обои"), qsTr("Цвет значков и акцентов"), qsTr("Приватность и безопасность"), qsTr("Всё готово")]
    readonly property var texts: [
        qsTr("Добро пожаловать в HyperOS. Несколько быстрых шагов, и система настроена под вас."),
        qsTr("Выберите оформление. Оно применяется сразу."),
        qsTr("Выберите обои рабочего стола."),
        qsTr("Цвет выделения, переключателей и значков в приложениях."),
        qsTr("Брандмауэр закрывает компьютер от чужих подключений, а программы из интернета не видят ваши пароли."),
        qsTr("Нажмите Alt+Пробел, чтобы найти программы и файлы. Всё можно изменить в Системных настройках.")]

    Repeater { model: 2
        Image { id: back; anchors.fill: parent; z: win.topLayer === index ? -1 : -2; source: "file://" + win.layers[index]; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(Screen.width, Screen.height); asynchronous: index === 1 || win.wall !== ""; cache: true
            opacity: win.topLayer === index ? (status === Image.Ready ? 1 : 0) : 1; Behavior on opacity { enabled: win.topLayer === index; NumberAnimation { duration: 420 } } } }
    Item { id: plate; anchors.centerIn: parent; width: Math.min(parent.width - 80, 880); height: Math.min(parent.height - 80, 620)
        scale: 0.9; opacity: 0
        ParallelAnimation { id: showP; NumberAnimation { target: plate; property: "opacity"; to: 1; duration: 320 }
            SpringAnimation { target: plate; property: "scale"; to: 1; spring: 2.6; damping: 0.24; epsilon: 0.0005 } }
        Component.onCompleted: first.start()
        Timer { id: first; interval: 60; onTriggered: showP.start() }
        Rectangle { anchors.fill: parent; radius: 40; color: win.dark ? "#d2202026" : "#d9f4f6fa"; Behavior on color { ColorAnimation { duration: 260 } } }
        Rectangle { anchors.fill: parent; radius: 40; color: "transparent"; border.width: 1; border.color: win.dark ? "#40ffffff" : "#b3ffffff" } }
    Column {
        id: body; layer.enabled: turn.running || showP.running; layer.smooth: true
        property real shift: 0; property real seen: 1; scale: plate.scale; opacity: plate.opacity * seen; transform: Translate { x: body.shift }
        anchors.centerIn: plate; anchors.verticalCenterOffset: -30; spacing: 22; width: Math.min(plate.width - 100, 760)
        Image { source: logoPath; width: 96; height: 96; fillMode: Image.PreserveAspectFit; anchors.horizontalCenter: parent.horizontalCenter; smooth: true }
        Text { text: win.titles[win.shownPage]; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
            color: win.fg; font.pixelSize: win.shownPage === 0 ? 44 : 32; font.weight: Font.DemiBold; font.family: "Inter" }
        Text { text: win.texts[win.shownPage]; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
            color: win.sub; font.pixelSize: 17; font.family: "Inter" }

        Row {
            visible: win.shownPage === 1; spacing: 24; anchors.horizontalCenter: parent.horizontalCenter
            Repeater { model: [[qsTr("Светлая"), false], [qsTr("Тёмная"), true]]
                delegate: Rectangle { width: 190; height: 120; radius: 20
                    color: modelData[1] ? "#26262d" : "#ffffff"
                    border.width: win.dark === modelData[1] ? 3 : 1; border.color: win.dark === modelData[1] ? win.accent : "#80808080"
                    Text { anchors.centerIn: parent; text: modelData[0]; color: modelData[1] ? "white" : "#1d1d1f"; font.pixelSize: 17; font.family: "Inter" }
                    MouseArea { anchors.fill: parent; onClicked: { win.dark = modelData[1]; backend.setDark(win.dark) } } } }
        }
        Flow {
            visible: win.shownPage === 2; spacing: 14; width: parent.width; anchors.horizontalCenter: parent.horizontalCenter
            Repeater { model: wallList
                delegate: Item { id: th; readonly property int cols: Math.max(3, Math.min(5, wallList.length)); width: Math.floor((body.width - 14 * (cols - 1)) / cols); height: Math.round(width * 4 / 7)
                    Image { anchors.fill: parent; source: "file://" + (thumbs[modelData] || modelData); sourceSize.width: 336; sourceSize.height: 192; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; asynchronous: true }
                    Rectangle { anchors.fill: parent; anchors.margins: -4; radius: width / 336 * 28 + 4; color: "transparent"; border.width: 3; border.color: win.accent; visible: win.wall === modelData || (win.wall === "" && wallNow === modelData) }
                    Goo { press: 0.95 }
                    MouseArea { anchors.fill: parent; onClicked: { win.wall = modelData; backend.setWallpaper(modelData) } } } }
        }
        Row {
            visible: win.shownPage === 3; spacing: 16; anchors.horizontalCenter: parent.horizontalCenter
            Repeater { model: ["#0a84ff", "#7d5cff", "#ff4f8b", "#ff453a", "#ff9f0a", "#30b650", "#8e8e93"]
                delegate: Rectangle { width: 52; height: 52; radius: 26; color: modelData
                    Goo { press: 0.86 }
                    border.width: win.accent === modelData ? 4 : 0; border.color: win.dark ? "white" : "#1d1d1f"
                    MouseArea { anchors.fill: parent; onClicked: { win.accent = modelData; backend.setAccent(modelData) } } } }
        }
        Column {
            visible: win.shownPage === 4; spacing: 12; anchors.horizontalCenter: parent.horizontalCenter
            Repeater { model: [[qsTr("Блокировать экран при простое"), "autolock"], [qsTr("Ночной режим (тёплые цвета вечером)"), "night"]]
                delegate: Rectangle { id: row; property bool on: false
                    width: 440; height: 48; radius: 14; color: win.card
                    Text { anchors.verticalCenter: parent.verticalCenter; x: 16; text: modelData[0]; color: win.fg; font.pixelSize: 15; font.family: "Inter" }
                    Rectangle { width: 44; height: 26; radius: 13; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                        color: row.on ? "#34c759" : "#9a9aa0"
                        Rectangle { width: 22; height: 22; radius: 11; y: 2; x: row.on ? 20 : 2; color: "white"; Behavior on x { NumberAnimation { duration: 120 } } } }
                    MouseArea { anchors.fill: parent; onClicked: { row.on = !row.on
                        modelData[1] === "autolock" ? backend.setAutolock(row.on) : backend.setNightShift(row.on) } } } }
        }
    }

    Row {
        scale: plate.scale; opacity: plate.opacity; anchors.bottom: plate.bottom; anchors.bottomMargin: 34; anchors.horizontalCenter: plate.horizontalCenter; spacing: 14
        Rectangle { visible: win.page > 0 && win.page < win.last; width: 120; height: 44; radius: 22; color: win.dark ? "#33ffffff" : "#14000000"
            Goo {}
            Text { anchors.centerIn: parent; text: qsTr("Назад"); color: win.fg; font.pixelSize: 16; font.family: "Inter" }
            MouseArea { anchors.fill: parent; onClicked: win.page-- } }
        Rectangle { visible: win.page === win.last; width: 170; height: 44; radius: 22; color: win.dark ? "#33ffffff" : "#14000000"
            Goo {}
            Text { anchors.centerIn: parent; text: qsTr("Настройки…"); color: win.fg; font.pixelSize: 16; font.family: "Inter" }
            MouseArea { anchors.fill: parent; onClicked: backend.openSettings() } }
        Rectangle { width: 160; height: 44; radius: 22; color: win.accent
            Goo {}
            Text { anchors.centerIn: parent; text: win.page === win.last ? qsTr("Начать") : (win.page === 0 ? qsTr("Поехали") : qsTr("Продолжить")); color: "white"; font.pixelSize: 16; font.weight: Font.Medium; font.family: "Inter" }
            MouseArea { anchors.fill: parent; onClicked: win.page === win.last ? backend.finish() : win.page++ } }
    }
    onClosing: backend.finish()
}
