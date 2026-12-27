import QtQuick
import QtQuick.Window
import "../../ui"

GlassApp {
    id: w
    title: qsTr("Магазин"); accent: "#0a84ff"; hint: qsTr("Игры, программы"); cur: "home"
    items: [{k: "home", n: qsTr("Обзор"), i: "star"}, {t: qsTr("Разделы")}, {k: "create", n: qsTr("Творчество"), i: "brush"}, {k: "work", n: qsTr("Работа"), i: "work"}, {k: "game", n: qsTr("Игры"), i: "game"}, {k: "media", n: qsTr("Музыка и видео"), i: "film"}, {k: "net", n: qsTr("Интернет"), i: "globe"}, {k: "code", n: qsTr("Разработка"), i: "code"}, {k: "learn", n: qsTr("Учёба"), i: "book"}, {k: "tool", n: qsTr("Утилиты"), i: "tool"},
            {t: qsTr("Компьютер")}, {k: "mine", n: qsTr("Установленные"), i: "check"}, {k: "upd", n: qsTr("Обновления"), i: "down", b: app.updates.length}]
    property var it: null; property var extra: ({})
    onPicked: it = null
    onQChanged: if (q !== "") it = null
    function open(a) { it = a; extra = {}; app.info(a.pkg); det.contentY = 0 }
    readonly property string head: { if (q !== "") return qsTr("Результаты"); for (var i = 0; i < items.length; i++) if (items[i].k === cur) return items[i].n; return "" }
    readonly property var found: app.busy || cur === "upd" && q === "" ? [] : app.find(cur === "home" ? "stars" : cur, q)
    Connections { target: app; function onShow(a) { w.open(a) } function onToast(s) { tt.text = s; tstA.restart() } function onInfoReady(p, r) { if (w.it && w.it.pkg === p) w.extra = r } }
    onKey: (e) => { if (e.key === Qt.Key_Escape || e.key === Qt.Key_Backspace) { it = null; e.accepted = true } }
    component T: Text { color: w.fg; font.family: "Inter"; font.pixelSize: 13; elide: Text.ElideRight }

    component Get: Item { id: gb; property var a; property bool big: false; readonly property var j: app.jobs[a.pkg]; readonly property bool busy: j !== undefined; readonly property bool have: (app.updates, app.have(a.pkg)); width: big ? 120 : 92; height: big ? 34 : 28
        Rectangle { id: pill; anchors.right: gb.big ? undefined : parent.right; height: parent.height; width: gb.busy ? height : parent.width; radius: height / 2; color: gb.big ? w.accent : w.fill; opacity: gb.busy ? 0 : 1; Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } Behavior on opacity { NumberAnimation { duration: 200 } } Goo {}
            T { anchors.centerIn: parent; text: gb.have ? qsTr("Открыть") : qsTr("Загрузить"); color: gb.big ? "white" : w.accent; font.weight: Font.DemiBold; font.pixelSize: gb.big ? 14 : 12 }
            MouseArea { anchors.fill: parent; enabled: !gb.busy; onClicked: gb.have ? app.launch(gb.a.desk) : app.act("install", gb.a.pkg) } }
        Canvas { id: ring; visible: gb.busy; anchors.right: gb.big ? undefined : parent.right; width: parent.height; height: width; readonly property real p: gb.busy ? gb.j : 0; onPChanged: requestPaint(); onVisibleChanged: requestPaint()
            onPaint: { var c = getContext("2d"), r = width / 2; c.reset(); c.lineWidth = 3; c.strokeStyle = w.dark ? "#4dffffff" : "#26000000"; c.beginPath(); c.arc(r, r, r - 3, 0, 7); c.stroke(); c.strokeStyle = w.accent; c.lineCap = "round"; c.beginPath(); c.arc(r, r, r - 3, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * (p < 0 ? 0.25 : Math.max(0.03, p))); c.stroke() }
            RotationAnimation on rotation { running: gb.busy && ring.p < 0; from: 0; to: 360; duration: 900; loops: Animation.Infinite; onRunningChanged: if (!running) ring.rotation = 0 } } }
    component Cell: Item { id: ce; property var a; height: 76
        Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 16; color: cm.pressed ? w.fill : cm.containsMouse ? w.hover : "transparent" }
        Image { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 52; height: 52; source: ce.a.iconUrl; sourceSize: Qt.size(104, 104); asynchronous: true; mipmap: true }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: w.open(ce.a) }
        T { x: 76; y: 20; width: parent.width - 76 - 112; text: ce.a.name; font.weight: Font.DemiBold; font.pixelSize: 14 }
        T { x: 76; y: 40; width: parent.width - 76 - 112; text: ce.a.sum; color: w.sub; font.pixelSize: 12 }
        Get { a: ce.a; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter } }

    GridView { id: grid; anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 0; clip: true; enabled: w.it === null; opacity: w.it === null ? 1 : 0; visible: opacity > 0 && !(w.cur === "upd" && w.q === ""); Behavior on opacity { NumberAnimation { duration: 200 } }
        cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 330))); cellHeight: 78; model: w.found; cacheBuffer: 500; onModelChanged: { touched = false; Qt.callLater(() => { grid.contentY = grid.originY }) }
        property bool touched: false; onMovementStarted: touched = true; onOriginYChanged: if (!touched) contentY = originY
        readonly property bool home: w.cur === "home" && w.q === ""
        header: Column { width: grid.width; T { height: 78; leftPadding: 10; verticalAlignment: Text.AlignBottom; bottomPadding: 12; text: w.head; font.pixelSize: 28; font.weight: Font.Bold }
            ListView { visible: grid.home && count > 0; width: parent.width; height: visible ? 226 : 0; orientation: ListView.Horizontal; spacing: 14; model: grid.home ? app.hero : []; clip: false; snapMode: ListView.SnapToItem; leftMargin: 8; rightMargin: 14
                delegate: Rectangle { id: hc; width: Math.min(480, grid.width * 0.62); height: 206; radius: 24; readonly property var cs: [["#5b5bf0", "#b04be0"], ["#ff7a18", "#e8336d"], ["#1f2a5a", "#4d6bd8"], ["#0d9f8c", "#1763b8"], ["#e0453c", "#f5a623"], ["#6b4a2f", "#c98b4b"]][index % 6]
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: hc.cs[0] } GradientStop { position: 1; color: hc.cs[1] } } scale: hm.pressed ? 0.98 : 1; Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Image { anchors.right: parent.right; anchors.rightMargin: 26; y: 26; width: 112; height: 112; source: modelData.iconUrl; sourceSize: Qt.size(224, 224); mipmap: true; asynchronous: true }
                    MouseArea { id: hm; anchors.fill: parent; onClicked: w.open(modelData) }
                    T { x: 24; y: 26; text: qsTr("Советуем"); color: "#ccffffff"; font.pixelSize: 11; font.weight: Font.DemiBold }
                    T { x: 24; y: 44; width: parent.width - 180; text: modelData.name; color: "white"; font.pixelSize: 26; font.weight: Font.Bold }
                    T { x: 24; y: 82; width: parent.width - 180; text: modelData.sum; color: "#e6ffffff"; wrapMode: Text.Wrap; maximumLineCount: 3; lineHeight: 1.15 }
                    Rectangle { x: 24; y: 156; width: 108; height: 32; radius: 16; color: "#40ffffff"; border.width: 1; border.color: "#59ffffff"; T { anchors.centerIn: parent; text: qsTr("Подробнее"); color: "white"; font.weight: Font.DemiBold } } } }
            T { visible: grid.home; height: visible ? 46 : 0; leftPadding: 10; verticalAlignment: Text.AlignVCenter; text: qsTr("Популярное"); font.pixelSize: 19; font.weight: Font.Bold } }
        footer: Item { width: 1; height: 30 }
        delegate: Cell { width: grid.cellWidth; a: modelData } }
    Column { anchors.centerIn: parent; spacing: 10; visible: w.it === null && w.found.length === 0 && !(w.cur === "upd" && w.q === "")
        Icon { anchors.horizontalCenter: parent.horizontalCenter; n: "star"; sz: 54; c: w.sub } T { anchors.horizontalCenter: parent.horizontalCenter; text: app.busy ? qsTr("Готовлю каталог…") : qsTr("Ничего не нашлось"); font.pixelSize: 20; font.weight: Font.Bold } }
    ListView { id: ups; anchors.fill: parent; anchors.margins: 14; anchors.topMargin: 0; clip: true; visible: w.it === null && w.cur === "upd" && w.q === ""; model: app.updates
        header: Item { width: ups.width; height: 92; T { x: 10; y: 34; text: qsTr("Обновления"); font.pixelSize: 28; font.weight: Font.Bold } readonly property bool run: app.jobs["*"] !== undefined
            Row { anchors.right: parent.right; y: 36; spacing: 10
                Rectangle { width: 120; height: 34; radius: 17; color: w.fill; opacity: parent.parent.run ? 0.5 : 1; Goo {} T { anchors.centerIn: parent; text: app.checking ? qsTr("Проверяю…") : qsTr("Проверить"); color: w.accent; font.weight: Font.DemiBold } MouseArea { anchors.fill: parent; enabled: !ups.headerItem.run; onClicked: app.refresh() } }
                Rectangle { visible: app.updates.length > 0; width: 140; height: 34; radius: 17; color: w.accent; Goo {} T { anchors.centerIn: parent; text: ups.headerItem && ups.headerItem.run && !app.checking ? (app.jobs["*"] < 0 ? qsTr("Подождите…") : Math.round(app.jobs["*"] * 100) + " %") : qsTr("Обновить всё"); color: "white"; font.weight: Font.DemiBold } MouseArea { anchors.fill: parent; enabled: !ups.headerItem.run; onClicked: app.updateAll() } } } }
        delegate: Item { width: ups.width; height: 60; Image { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; source: modelData.iconUrl; sourceSize: Qt.size(80, 80); visible: modelData.iconUrl !== ""; mipmap: true } Rectangle { visible: modelData.iconUrl === ""; x: 12; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; radius: 11; color: w.fill; Icon { anchors.centerIn: parent; n: "tool"; sz: 20; c: w.sub } }
            T { x: 66; y: 12; width: parent.width - 80; text: modelData.name; font.weight: Font.DemiBold } T { x: 66; y: 31; width: parent.width - 80; text: modelData.old + "  \u2192  " + modelData.new; color: w.sub; font.pixelSize: 11 } }
        T { anchors.centerIn: parent; visible: app.updates.length === 0; text: app.checking ? qsTr("Ищу обновления…") : qsTr("Всё обновлено"); font.pixelSize: 20; font.weight: Font.Bold } }
    Flickable { id: det; anchors.fill: parent; contentHeight: dc.height + 120; clip: true; enabled: w.it !== null; opacity: w.it !== null ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: 220 } }
        property var a: null; Connections { target: w; function onItChanged() { if (w.it) det.a = w.it } } transform: Translate { y: (1 - det.opacity) * 26 }
        Column { id: dc; x: 32; y: 70; width: det.width - 64; spacing: 22; visible: det.a !== null
            Item { width: parent.width; height: 122
                Image { width: 116; height: 116; source: det.a ? det.a.iconUrl : ""; sourceSize: Qt.size(232, 232); mipmap: true }
                T { x: 140; y: 4; width: parent.width - 140; text: det.a ? det.a.name : ""; font.pixelSize: 28; font.weight: Font.Bold }
                T { x: 140; y: 42; width: parent.width - 140; text: det.a ? det.a.sum : ""; color: w.sub; font.pixelSize: 14 }
                Row { x: 140; y: 78; spacing: 12; visible: det.a !== null
                    Get { big: true; a: det.a || {pkg: "", desk: ""} }
                    Rectangle { visible: det.a !== null && (app.updates, app.have(det.a.pkg)) && app.jobs[det.a.pkg] === undefined; width: 96; height: 34; radius: 17; color: w.fill; Goo {} T { anchors.centerIn: parent; text: qsTr("Удалить"); color: "#ff453a"; font.weight: Font.DemiBold } MouseArea { anchors.fill: parent; onClicked: app.act("remove", det.a.pkg) } } } }
            Row { spacing: 34; Repeater { model: { var r = []; for (var k in w.extra) if (w.extra[k]) r.push([k, w.extra[k]]); if (det.a && det.a.dev) r.push([qsTr("Автор"), det.a.dev]); if (det.a && det.a.lic) r.push([qsTr("Лицензия"), det.a.lic.split(" ")[0]]); return r }
                Column { spacing: 3; T { text: modelData[0]; color: w.sub; font.pixelSize: 11 } T { text: modelData[1]; font.weight: Font.DemiBold; width: Math.min(implicitWidth, 170) } } } }
            ListView { visible: count > 0; width: parent.width; height: 300; orientation: ListView.Horizontal; spacing: 12; clip: true; model: det.a ? det.a.shots : []
                delegate: Rectangle { height: 300; width: si.status === Image.Ready ? Math.min(560, 300 * si.implicitWidth / si.implicitHeight) : 480; radius: 14; color: w.fill; Behavior on width { NumberAnimation { duration: 200 } }
                    Image { id: si; anchors.fill: parent; anchors.margins: 1; source: modelData; asynchronous: true; fillMode: Image.PreserveAspectFit; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 250 } } }
                    Icon { anchors.centerIn: parent; visible: si.status !== Image.Ready; n: "photo"; sz: 34; c: w.sub } } }
            Text { width: parent.width; wrapMode: Text.Wrap; textFormat: Text.StyledText; text: det.a ? det.a.desc : ""; color: w.fg; font.pixelSize: 14; font.family: "Inter"; lineHeight: 1.3 }
            T { visible: det.a !== null && det.a.site !== ""; text: qsTr("Сайт программы"); color: w.accent; MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: app.web(det.a.site) } } } }

    over: [
        GlassTap { visible: w.it !== null; x: 14; y: 14; backdrop: w.layerItem; dark: w.dark; n: "back"; c: w.fg; tip: qsTr("Назад"); onClicked: w.it = null },
        Rectangle { id: tst; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 60; width: tt.implicitWidth + 36; height: 38; radius: 19; color: "#e6202024"; opacity: 0; visible: opacity > 0; Text { id: tt; anchors.centerIn: parent; color: "white"; font.pixelSize: 13; font.family: "Inter" }
            SequentialAnimation { id: tstA; NumberAnimation { target: tst; property: "opacity"; to: 1; duration: 140 } PauseAnimation { duration: 2600 } NumberAnimation { target: tst; property: "opacity"; to: 0; duration: 300 } } }
    ]
}
