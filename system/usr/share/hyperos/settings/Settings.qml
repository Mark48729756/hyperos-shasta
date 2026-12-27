import QtQuick
import QtQuick.Window
import "../ui"
import "../lockscreen"
import "../gate"

Window {
    id: w
    visible: true; width: 980; height: 680; minimumWidth: 600; minimumHeight: 480; title: qsTr("Системные настройки")
    color: "transparent"
    flags: Qt.Window | Qt.FramelessWindowHint
    property bool dark: backend.darkNow
    property string cur: backend.startPane
    property string ltab: "clock"
    onLtabChanged: { if (ltab !== "pass") gate.stop(); var o = ["clock", "wall", "pass"], a = o.indexOf(ltab0), b = o.indexOf(ltab); ltab0 = ltab; swap(a === 2 || b === 2, b > a ? 1 : -1) }
    property string ltab0: "clock"
    property real pageA: 1; property real tabA: 1; property real titleA: 1; property int pageDir: 1; property int tabDir: 1
    property string vis0: ""; property string atab0: "theme"; property Item segItem: null
    onVisChanged: { var a = paneIdx(vis0), b = paneIdx(vis); vis0 = vis; titleA = 0; titleAn.restart(); swap(true, b >= a ? 1 : -1) }
    onAtabChanged: { var o = ["theme", "wall", "dock", "desk", "panel"], a = o.indexOf(atab0), b = o.indexOf(atab); atab0 = atab; if (a !== b) swap(false, b > a ? 1 : -1) }
    function paneIdx(k) { for (var i = 0; i < panes.length; i++) if (panes[i].k === k) return i; return -1 }
    function swap(page, dir) {
        if (page) { pageAn.stop(); tabAn.stop(); tabA = 1; pageDir = dir; pageA = 0 } else { if (pageA < 1) return; tabAn.stop(); tabDir = dir; tabA = 0 }
        enter.n = 0; enter.restart()
    }
    NumberAnimation { id: pageAn; target: w; property: "pageA"; to: 1; duration: 260; easing.type: Easing.OutCubic }
    NumberAnimation { id: tabAn; target: w; property: "tabA"; to: 1; duration: 240; easing.type: Easing.OutCubic }
    NumberAnimation { id: titleAn; target: w; property: "titleA"; to: 1; duration: 220; easing.type: Easing.OutCubic }
    Timer { id: enter; interval: 16; repeat: true; property int n: 0
        onTriggered: { n++; if (n < 25) for (var i = 0; i < pane.children.length; i++) if (pane.children[i].status === Loader.Loading) return
            stop(); if (w.pageA < 1) pageAn.restart(); if (w.tabA < 1) tabAn.restart() } }
    property string atab: "theme"
    function normPane() { var m = {wallpaper: "wall", dock: "dock", desktop: "desk", panel: "panel"}; if (m[cur] !== undefined) { atab = m[cur]; cur = "appearance" } }
    onCurChanged: { normPane(); if (vis !== "gate") gate.stop() }
    readonly property string vis: ["account", "applock", "security", "boot"].indexOf(cur) >= 0 && !backend.gateOpen ? "gate" : cur
    property var wallSel: null; property string wallNote: ""; property string deskWall: backend.currentWallpaper()
    Connections { target: backend; function onWallReady(m) { w.wallSel = m } function onWallMsg(t) { w.wallNote = t } }
    property string wallOverride: ""
    readonly property color paneBg: dark ? "#ff1c1c20" : "#fffcfcfe"
    readonly property color card: dark ? "#2a2a2f" : "#f0f0f5"
    readonly property color fg: dark ? "#f2f2f5" : "#1d1d1f"
    readonly property color sub: dark ? "#a0a0a8" : "#6e6e73"
    readonly property color line: dark ? "#1affffff" : "#14000000"
    readonly property color hair: dark ? "#14ffffff" : "#1a000000"
    readonly property color selBg: dark ? "#33ffffff" : "#1f000000"
    readonly property int tbH: 56
    readonly property var panes: [
        {k: "wifi", n: "Wi-Fi", c: "#0a84ff", ic: "wifi"},
        {k: "bluetooth", n: "Bluetooth", c: "#0a84ff", ic: "bluetooth"},
        {sep: true},
        {k: "display", n: qsTr("Дисплеи"), c: "#0a84ff", ic: "display"},
        {k: "sound", n: qsTr("Звук"), c: "#ff453a", ic: "sound"},
        {k: "keyboard", n: qsTr("Клавиатура"), c: "#8e8e93", ic: "keyboard"},
        {sep: true},
        {k: "appearance", n: qsTr("Внешний вид"), c: "#32ade6", ic: "half"},
        {sep: true},
        {k: "account", up: "about", n: qsTr("Учётная запись"), c: "#ff9f0a", ic: "person"},
        {k: "lock", n: qsTr("Экран блокировки"), c: "#5e5ce6", ic: "lock"},
        {k: "applock", n: qsTr("Блокировка приложений"), c: "#bf5af2", ic: "apps"},
        {sep: true},
        {k: "security", up: "about", n: qsTr("Безопасность"), c: "#0a84ff", ic: "shield"},
        {k: "boot", up: "about", n: qsTr("Загрузка"), c: "#30b650", ic: "power"},
        {k: "lang", up: "about", n: qsTr("Язык"), c: "#0a84ff", ic: "globe"},
        {k: "update", up: "about", n: qsTr("Обновление ПО"), c: "#8e8e93", ic: "refresh"},
        {k: "about", n: qsTr("Основные"), c: "#8e8e93", ic: "gear"}]
    property string q: ""
    readonly property bool compact: width < 760
    readonly property int sideW: Math.round(Math.max(214, Math.min(244, width * 0.27)))
    readonly property int pad: compact ? 18 : 28
    readonly property string curUp: { for (var i = 0; i < panes.length; i++) if (panes[i].k === cur) return panes[i].up || ""; return "" }
    readonly property string curName: { for (var i = 0; i < panes.length; i++) if (panes[i].k === cur) return panes[i].n; return "" }
    Component.onCompleted: { normPane(); if (backend.startFile !== "") backend.takeWall(backend.startFile) }

    Image { id: wall; source: "file://" + (w.wallOverride !== "" ? w.wallOverride : backend.wallpaper); visible: false; asynchronous: true; cache: false
            sourceSize: Qt.size(Screen.width, Screen.height); x: -w.x; y: -w.y
            width: Screen.width; height: Screen.height; fillMode: Image.PreserveAspectCrop }

    readonly property bool maxed: visibility === Window.Maximized || visibility === Window.FullScreen
    readonly property int rad: maxed ? 1 : 22
    function glassArea() { blur.setArea(0, 0, width, height, rad, 14) }
    onWidthChanged: glassArea(); onHeightChanged: glassArea(); onRadChanged: glassArea()
    Timer { interval: 1; running: true; onTriggered: w.glassArea() }
    GlassMark { visible: blur.fx; win: frame.parent; pr: w.rad; px: 0; py: 0; pw: w.width; ph: w.height }
    Rectangle { id: frame; anchors.fill: parent; radius: w.maxed ? 0 : 22; border.width: w.maxed ? 0 : 1; border.color: w.dark ? "#3dffffff" : "#80ffffff"
        color: blur.fx ? (w.dark ? "#c71c1c22" : "#99f2f2f7") : (w.dark ? "#ff26262b" : "#fff0f0f5") }

    Item { id: viewLayer; x: w.sideW + 16; y: 0; width: parent.width - x - 8; height: parent.height - 8
        Rectangle { id: viewBg; x: 0; y: 8; width: parent.width; height: parent.height - 8; radius: 16; color: w.paneBg; border.width: 1; border.color: w.hair }
        Item { x: 0; y: 8; width: parent.width; height: viewBg.height; clip: true
            Item { id: head; z: 4; x: 1; y: 1; width: parent.width - 2; height: 70; visible: pageFlick.contentY > 0.5; readonly property color back: w.paneBg
                Rectangle { width: parent.width; height: 40; radius: 15; color: head.back }
                Rectangle { y: 18; width: parent.width; height: 34; color: head.back }
                Rectangle { y: 52; width: parent.width; height: 18; gradient: Gradient { GradientStop { position: 0; color: head.back } GradientStop { position: 1; color: Qt.rgba(head.back.r, head.back.g, head.back.b, 0) } } } }
            Rectangle { id: veil; z: 3; x: 1; width: parent.width - 2; y: w.pageA < 1 || !w.segItem ? 1 : Math.max(1, (pageFlick.contentY, pageFlick.contentHeight, w.segItem.mapToItem(parent, 0, w.segItem.height + 6).y)); height: Math.max(0, parent.height - 1 - y); radius: 15; color: w.paneBg
                visible: opacity > 0.003; opacity: 1 - Math.min(w.pageA, w.tabA) }
            Flickable { id: pageFlick; anchors.fill: parent; anchors.topMargin: 2; anchors.bottomMargin: 2; contentHeight: pane.y + pane.implicitHeight + 48; clip: true; boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick; interactive: contentHeight > height
                Connections { target: w; function onCurChanged() { pageFlick.contentY = 0 } }
                WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; target: null
                    onWheel: (e) => { wheelFade.restart(); var dy = e.pixelDelta.y !== 0 ? e.pixelDelta.y : e.angleDelta.y / 2.4
                        pageFlick.contentY = Math.max(0, Math.min(Math.max(0, pageFlick.contentHeight - pageFlick.height), pageFlick.contentY - dy)) } }
                Rectangle { parent: pageFlick; z: 5; anchors.right: parent.right; anchors.rightMargin: 3
                    y: 3 + (pageFlick.height - 6) * (pageFlick.contentY / Math.max(1, pageFlick.contentHeight))
                    width: 5; radius: 2.5; height: Math.max(36, (pageFlick.height - 6) * pageFlick.height / Math.max(pageFlick.height, pageFlick.contentHeight))
                    color: w.dark ? "#80ffffff" : "#66000000"; visible: pageFlick.contentHeight > pageFlick.height + 2
                    opacity: pageFlick.moving || wheelFade.running ? 1 : 0.0; Behavior on opacity { NumberAnimation { duration: 400 } } }
                Timer { id: wheelFade; interval: 900 }
                Column { id: pane; x: w.pad; y: 66; width: parent.width - 2 * w.pad; spacing: 16; transform: Translate { y: (1 - w.pageA) * 16 * w.pageDir }
            component Seg: Rectangle { id: sg; property var tabs: []; property string sel: ""; signal pick(string k); width: parent ? parent.width : 0; height: 38; radius: 10; color: w.card
                property real pos: { for (var i = 0; i < tabs.length; i++) if (tabs[i].k === sel) return i; return 0 }
                property bool live: false; Behavior on pos { enabled: sg.live; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                readonly property real cell: (width - 6) / Math.max(1, tabs.length)
                Component.onCompleted: { live = true; w.segItem = sg } Component.onDestruction: if (w.segItem === sg) w.segItem = null
                Rectangle { x: 3 + sg.pos * sg.cell; y: 3; width: sg.cell; height: sg.height - 6; radius: 8; color: w.dark ? "#4a4a52" : "white"; border.width: 1; border.color: w.hair }
                Repeater { model: sg.tabs
                    Item { x: 3 + index * sg.cell; y: 3; width: sg.cell; height: sg.height - 6
                        Text { anchors.fill: parent; anchors.margins: 4; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; text: modelData.n; color: w.fg; font.pixelSize: 13; font.family: "Inter"; font.weight: sg.sel === modelData.k ? Font.DemiBold : Font.Normal }
                        MouseArea { anchors.fill: parent; onClicked: sg.pick(modelData.k) } } } }
            component Card: Item { id: cd; default property alias content: col.data; width: pane.width; height: col.height + 8
                readonly property rect br: { pageFlick.contentY; pane.y; cd.y; cd.height; w.x; w.y; w.width; w.height
                    var p = cd.mapToItem(null, 0, 0); return Qt.rect(w.x + p.x, w.y + p.y, cd.width, cd.height) }
                Rectangle { anchors.fill: parent; radius: 16; color: w.card }
                Column { id: col; y: 4; width: parent.width } }
            component Row2: Item { property string title; property string value: ""; width: parent ? parent.width : 0; height: 48
                Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: title; color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width * 0.42; elide: Text.ElideRight }
                Text { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: value; color: w.sub; font.pixelSize: 14; font.family: "Inter"
                       width: Math.min(implicitWidth, parent.width * 0.52); elide: Text.ElideRight; horizontalAlignment: Text.AlignRight }
                Rectangle { visible: { var c = parent.parent ? parent.parent.children : [], n = -1; for (var q = 0; q < c.length; q++) if (c[q].visible && c[q].height > 0 && c[q].width > 0) n = q; return n >= 0 && c[n] !== parent }
                    x: 16; width: parent.width - 16; height: 1; y: parent.height - 1; color: w.line } }
            component Sw: GlassSwitch { dark: w.dark }
            component Bar: GlassSlider { x: 16; width: parent ? parent.width - 32 : 0; height: 48; dark: w.dark }
            component Btn: Rectangle { property string label; signal clicked(); Goo {} height: 32; width: t.implicitWidth + 28; radius: 16; color: "#0a6cff"
                Text { id: t; anchors.centerIn: parent; text: label; color: "white"; font.pixelSize: 13; font.family: "Inter" }
                MouseArea { anchors.fill: parent; onClicked: parent.clicked() } }

            // ---- Wi-Fi
            Loader { visible: active; asynchronous: true; active: w.cur === "wifi"; width: parent.width; sourceComponent: Column { spacing: 16; width: parent.width
                property var nets: []
                property string msg: ""
                property string status: ""
                property bool busy: false
                function refresh() { status = backend.wifiStatus(); var n = backend.wifiList(); if (JSON.stringify(n) !== JSON.stringify(nets)) nets = n }
                Connections { target: backend; function onRevChanged() { refresh() } }
                Component.onCompleted: { backend.wifiRescan(); refresh() }
                Timer { interval: 5000; running: true; repeat: true; onTriggered: { backend.wifiRescan(); refresh() } }
                Connections { target: backend
                    function onWifiResult(r) { busy = false; msg = r === "ok" ? qsTr("Подключено") : r; if (r === "ok") sel = ""; refresh() } }
                Card { Item { width: parent.width; height: 52
                    Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "Wi-Fi"; color: w.fg; font.pixelSize: 15; font.family: "Inter" }
                    Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: backend.wifiOn(); onToggled: (v) => { backend.setWifi(v); msg = "" } } } }
                Text { visible: status !== ""; text: status; color: "#ff9f0a"; font.pixelSize: 13; font.family: "Inter"; wrapMode: Text.Wrap; width: parent.width }
                property string sel: ""
                property var selNet: null
                Card { visible: nets.length > 0; Repeater { model: nets
                    Item { width: parent.width; height: 48
                        Icon { x: 15; anchors.verticalCenter: parent.verticalCenter; visible: !!modelData.use; n: "check"; sz: 15; c: "#0a84ff" }
                        Text { x: modelData.use ? 38 : 16; anchors.verticalCenter: parent.verticalCenter; text: modelData.ssid; color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 100; elide: Text.ElideRight }
                        Row { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                            Icon { visible: !!modelData.sec; anchors.verticalCenter: parent.verticalCenter; n: "lock"; sz: 13; c: w.sub }
                            Text { color: w.sub; font.pixelSize: 13; font.family: "Inter"; text: modelData.sig + "%" } }
                        MouseArea { anchors.fill: parent; onClicked: {
                            msg = ""; sel = (sel === modelData.ssid) ? "" : modelData.ssid; selNet = modelData
                            if (sel !== "" && modelData.sec && !modelData.use && !backend.wifiSaved(modelData.ssid)) wifiDlg.ask(modelData.ssid, false) } } } } }
                Card { visible: sel !== "" && selNet !== null; Column { width: parent.width; spacing: 8; topPadding: 8; bottomPadding: 8
                    Text { x: 16; text: sel; color: w.fg; font.pixelSize: 15; font.weight: Font.DemiBold; font.family: "Inter"; width: parent.width - 32; elide: Text.ElideRight }
                    Text { x: 16; width: parent.width - 32; wrapMode: Text.Wrap; color: w.sub; font.pixelSize: 12; font.family: "Inter"
                           text: (selNet && selNet.use ? qsTr("Уже подключено • ") : "") + qsTr("Сигнал ") + (selNet ? selNet.sig : 0) + "%"
                                 + " • " + (selNet && selNet.sec ? qsTr("Защищена (") + selNet.sec + ")" : qsTr("Открытая сеть, без пароля")) }
                    Row { x: 16; spacing: 10; visible: !(selNet && selNet.use)
                        Btn { label: qsTr("Ввести пароль…"); visible: !!(selNet && selNet.sec) && !(backend.rev, backend.wifiSaved(sel)); onClicked: wifiDlg.ask(sel, false) }
                        Btn { label: qsTr("Подключиться"); visible: !(selNet && selNet.sec) || (backend.rev, backend.wifiSaved(sel))
                              onClicked: { busy = true; msg = qsTr("Подключение…"); backend.wifiConnect(sel, "") } }
                        Btn { label: qsTr("Забыть сеть"); visible: backend.wifiSaved(sel); onClicked: { backend.wifiForget(sel); sel = "" } }
                        Btn { label: qsTr("Закрыть"); onClicked: sel = "" } }
                    Row { x: 16; spacing: 10; visible: !!(selNet && selNet.use)
                        Btn { label: qsTr("Отключиться"); onClicked: { backend.wifiDisconnect(); sel = "" } }
                        Btn { label: qsTr("Забыть сеть"); onClicked: { backend.wifiForget(sel); sel = "" } }
                        Btn { label: qsTr("Закрыть"); onClicked: sel = "" } } } }
                Card { Item { width: parent.width; height: 48
                    Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Другая сеть…"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                    Icon { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; n: "fwd"; sz: 13; c: w.sub }
                    MouseArea { anchors.fill: parent; onClicked: wifiDlg.ask("", true) } } }
                Text { text: msg; color: msg === qsTr("Подключено") ? "#34c759" : w.sub; visible: msg !== ""; font.pixelSize: 13; font.family: "Inter"; wrapMode: Text.Wrap; width: parent.width }
            } }
            // ---- Bluetooth
            Loader { visible: active; asynchronous: true; active: w.cur === "bluetooth"; width: parent.width; sourceComponent: Column { id: btPage; spacing: 16; width: parent.width
                property var devs: []
                property string msg: ""
                property string status: ""
                property bool scanning: false
                property bool on: (backend.rev, backend.btOn())
                function refresh() { status = backend.btStatus(); on = backend.btOn(); var n = backend.btDevices(); if (JSON.stringify(n) !== JSON.stringify(devs)) devs = n }
                Connections { target: backend; function onRevChanged() { btPage.refresh() } }
                Component.onCompleted: { refresh(); if (on) { scanning = true; backend.btScan() } }
                Timer { interval: 4000; running: true; repeat: true; onTriggered: refresh() }
                Connections { target: backend
                    function onBtChanged() { scanning = false; refresh() }
                    function onBtResult(r) { msg = r } }
                Card { Item { width: parent.width; height: 52
                    Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "Bluetooth"; color: w.fg; font.pixelSize: 15; font.family: "Inter" }
                    Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: btPage.on
                         onToggled: (v) => { backend.setBt(v); msg = ""; if (v) { scanning = true; backend.btScan() } } } } }
                Text { visible: status !== ""; text: status; color: "#ff9f0a"; font.pixelSize: 13; font.family: "Inter"; wrapMode: Text.Wrap; width: parent.width }
                Text { visible: on && status === ""; text: qsTr("Мои устройства"); color: w.sub; font.pixelSize: 12; font.family: "Inter"; x: 4 }
                Card { visible: on && mine.count > 0
                    Repeater { id: mine; model: devs.filter(function (d) { return d.paired })
                        Item { width: parent.width; height: 56
                            Text { x: 16; y: 9; text: modelData.name; color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 220; elide: Text.ElideRight }
                            Text { x: 16; y: 31; text: modelData.connected ? qsTr("Подключено") : qsTr("Не подключено"); color: modelData.connected ? "#34c759" : w.sub; font.pixelSize: 12; font.family: "Inter" }
                            Row { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                                Btn { label: modelData.connected ? qsTr("Отключить") : qsTr("Подключить"); onClicked: { msg = modelData.connected ? qsTr("Отключение…") : qsTr("Подключение…"); if (modelData.connected) backend.btDisconnect(modelData.mac); else backend.btConnect(modelData.mac) } }
                                Btn { label: qsTr("Забыть"); onClicked: backend.btForget(modelData.mac) } } } } }
                Row { visible: on && status === ""; spacing: 10; x: 4
                    Text { anchors.verticalCenter: parent.verticalCenter; text: qsTr("Устройства рядом"); color: w.sub; font.pixelSize: 12; font.family: "Inter" }
                    Btn { label: scanning ? qsTr("Поиск…") : qsTr("Искать"); onClicked: if (!scanning) { scanning = true; msg = ""; backend.btScan() } } }
                Card { visible: on && near.count > 0
                    Repeater { id: near; model: devs.filter(function (d) { return !d.paired })
                        Item { width: parent.width; height: 48
                            Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: modelData.name; color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 150; elide: Text.ElideRight }
                            Btn { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; label: qsTr("Подключить")
                                  onClicked: { msg = qsTr("Сопряжение…"); backend.btConnect(modelData.mac) } } } } }
                Text { visible: on && status === "" && !scanning && near.count === 0 && mine.count === 0; text: qsTr("Устройств не найдено. Включите устройство, переведите его в режим сопряжения и нажмите «Искать».")
                       color: w.sub; font.pixelSize: 13; font.family: "Inter"; wrapMode: Text.Wrap; width: parent.width }
                Text { text: msg; color: (msg === qsTr("Подключено")) ? "#34c759" : w.sub; visible: msg !== ""; font.pixelSize: 13; font.family: "Inter"; wrapMode: Text.Wrap; width: parent.width }
            } }
            Loader { visible: active; asynchronous: true; active: w.cur === "display"; width: parent.width; sourceComponent: Column { spacing: 16; width: parent.width
                Card { Text { x: 16; text: qsTr("Яркость"); color: w.sub; font.pixelSize: 13; height: 28; verticalAlignment: Text.AlignBottom }
                       Bar { v: backend.brightness(); onMoved: (x) => backend.setBrightness(x) } }
                Card { Text { x: 16; width: parent.width - 32; wrapMode: Text.Wrap; text: (backend.rev, backend.displays()); color: w.sub; font.pixelSize: 12; font.family: "monospace"; padding: 6 } }
                Btn { label: qsTr("Разрешение и расположение…"); onClicked: backend.openDisplayTool() } } }
            Loader { visible: active; asynchronous: true; active: w.cur === "sound"; width: parent.width; sourceComponent: Card {
                Text { x: 16; text: qsTr("Громкость"); color: w.sub; font.pixelSize: 13; height: 28; verticalAlignment: Text.AlignBottom }
                Bar { v: backend.volume(); onMoved: (x) => backend.setVolume(x) } } }
            Loader { visible: active; asynchronous: true; active: w.cur === "appearance"; width: parent.width; sourceComponent: Seg { tabs: [{k: "theme", n: qsTr("Тема")}, {k: "wall", n: qsTr("Обои")}, {k: "dock", n: qsTr("Док")}, {k: "desk", n: qsTr("Рабочий стол")}, {k: "panel", n: qsTr("Панель")}]; sel: w.atab; onPick: (k) => { w.atab = k; pageFlick.contentY = 0 } } }
            Loader { visible: active; asynchronous: true; active: w.cur === "appearance" && w.atab === "theme"; width: parent.width; transform: Translate { x: (1 - w.tabA) * 18 * w.tabDir } sourceComponent: Column { spacing: 16; width: parent.width
                property string wstyle: backend.windowStyle()
                Flow { spacing: 18; width: parent.width
                    Repeater { model: [{n: qsTr("Светлое"), d: false}, {n: qsTr("Тёмное"), d: true}]
                        Column { spacing: 8
                            Rectangle { width: 150; height: 100; radius: 14; color: modelData.d ? "#2b2b2f" : "#f5f5f7"; border.width: w.dark === modelData.d ? 3 : 1; border.color: w.dark === modelData.d ? "#0a6cff" : w.line
                                Rectangle { x: 14; y: 14; width: 70; height: 50; radius: 8; color: modelData.d ? "#3a3a3e" : "white" }
                                MouseArea { anchors.fill: parent; onClicked: backend.setDark(modelData.d) } }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.n; color: w.fg; font.pixelSize: 13; font.family: "Inter" } } } }
                Card { Item { width: parent.width; height: 64
                        Text { x: 16; y: 10; text: qsTr("Кнопки окон «светофор»"); color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Text { x: 16; y: 34; text: qsTr("Выкл.: стандартная рамка Breeze."); color: w.sub; font.pixelSize: 12; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: wstyle === "traffic"
                            onToggled: (v) => { wstyle = v ? "traffic" : "breeze"; backend.setWindowStyle(wstyle) } } } }
                property string curFont: (backend.rev, backend.currentFont())
                Card {
                    Text { x: 16; text: qsTr("Шрифт системы"); color: w.sub; font.pixelSize: 13; height: 30; verticalAlignment: Text.AlignBottom }
                    ListView { x: 16; width: parent.width - 32; height: 180; clip: true; boundsBehavior: Flickable.StopAtBounds; reuseItems: true
                        model: (backend.rev, backend.fonts())
                        delegate: Item { width: ListView.view.width; height: 36
                            Text { x: 2; anchors.verticalCenter: parent.verticalCenter; text: modelData; font.family: modelData; font.pixelSize: 14
                                   color: modelData === curFont ? "#0a84ff" : w.fg; width: parent.width - 30; elide: Text.ElideRight }
                            Icon { visible: modelData === curFont; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; n: "check"; sz: 14; c: "#0a84ff" }
                            MouseArea { anchors.fill: parent; onClicked: { backend.setFont(modelData); curFont = modelData } } } } } } }
            component WallGrid: Column { id: wg; spacing: 16; width: parent ? parent.width : 0; property int rev: 0
                Connections { target: backend; function onWallsChanged() { wg.rev++ } }
                Row { spacing: 10
                    Btn { label: qsTr("Добавить картинку или видео…"); opacity: backend.wallJob.on ? 0.5 : 1; enabled: !backend.wallJob.on; onClicked: { w.wallNote = ""; backend.addWall() } }
                    Btn { label: qsTr("Папка с обоями"); onClicked: backend.openWallpaperFolder() } }
                Card { visible: backend.wallJob.on; Item { width: parent.width; height: 62
                    Text { x: 16; y: 11; width: parent.width - 130; elide: Text.ElideMiddle; text: qsTr("Готовлю живые обои: ") + backend.wallJob.name; color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                    Rectangle { x: 16; y: 40; width: parent.width - 130; height: 6; radius: 3; color: w.dark ? "#33ffffff" : "#1f000000"; Rectangle { height: 6; radius: 3; color: "#0a6cff"; width: Math.max(6, parent.width * backend.wallJob.p); Behavior on width { NumberAnimation { duration: 200 } } } }
                    Btn { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; label: qsTr("Отмена"); onClicked: backend.cancelJob() } } }
                Text { visible: w.wallNote !== ""; width: parent.width; wrapMode: Text.Wrap; text: w.wallNote; color: "#ff453a"; font.pixelSize: 13; font.family: "Inter" }
                Flow { id: wf; spacing: 14; width: parent.width; readonly property int cols: Math.max(2, Math.floor((width + 14) / 214)); readonly property real cw: Math.floor((width - (cols - 1) * 14) / cols)
                    Repeater { model: { wg.rev; return backend.wallpapers() }
                        Column { id: wt; spacing: 6; readonly property var m: modelData
                            readonly property bool onDesk: w.deskWall === m.path || (m.dir !== "" && w.deskWall.indexOf(m.dir + "/") === 0); readonly property bool onLock: (backend.lockRev, backend.lockInfo()).wall === m.path
                            Rectangle { width: wf.cw; height: Math.round(wf.cw * 9 / 16); radius: 14; color: w.card; border.width: 3; border.color: wt.onDesk || wt.onLock ? "#0a6cff" : "transparent"; Goo { press: 0.97; pull: 0 }
                                Image { id: wi; anchors.fill: parent; anchors.margins: 4; source: "file://" + wt.m.path.split("/").map(encodeURIComponent).join("/"); sourceSize.width: 460; fillMode: Image.PreserveAspectCrop; asynchronous: true
                                    Corners { r: 11; anchors.margins: -8; radius: 19; border.width: 8 } }
                                Rectangle { anchors.fill: parent; radius: 14; color: "transparent"; border.width: 3; border.color: parent.border.color }
                                
                                Rectangle { visible: wt.m.live !== ""; x: 12; y: 12; width: lv.implicitWidth + 34; height: 24; radius: 12; color: "#99000000"; Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; n: "play"; sz: 11; c: "white" } Text { id: lv; x: 24; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Живые"); color: "white"; font.pixelSize: 11; font.weight: Font.DemiBold; font.family: "Inter" } }
                                MouseArea { anchors.fill: parent; onClicked: { w.wallNote = ""; w.wallSel = wt.m } } }
                            Text { width: wf.cw; elide: Text.ElideRight; text: wt.m.name; color: w.fg; font.pixelSize: 13; font.family: "Inter" }
                            Text { width: wf.cw; elide: Text.ElideRight; text: wt.onDesk && wt.onLock ? qsTr("Оба экрана") : wt.onDesk ? qsTr("Рабочий стол") : wt.onLock ? qsTr("Экран блокировки") : " "; color: "#0a84ff"; font.pixelSize: 12; font.family: "Inter" } } } } }
            Loader { visible: active; asynchronous: true; active: w.cur === "appearance" && w.atab === "wall"; width: parent.width; transform: Translate { x: (1 - w.tabA) * 18 * w.tabDir } sourceComponent: Column { spacing: 16; width: parent.width
                Text { width: parent.width; wrapMode: Text.Wrap; color: w.sub; font.pixelSize: 13; font.family: "Inter"; text: qsTr("Нажмите на обои и выберите, куда их поставить. Из видео получатся живые обои: они идут без звука и останавливаются, когда их не видно.") }
                WallGrid {} } }
            // ---- Dock
            Loader { visible: active; asynchronous: true; active: w.cur === "keyboard"; width: parent.width; sourceComponent: Column { spacing: 16; width: parent.width
                property string mode: (backend.rev, backend.layoutIndicator())
                Card {
                    Item { width: parent.width; height: 44
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Индикатор раскладки в панели"); color: w.fg; font.pixelSize: 14; font.weight: Font.DemiBold; font.family: "Inter" } }
                    Item { width: parent.width; height: 52
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Текст (RU / EN)"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        Icon { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; visible: mode === "text"; n: "check"; sz: 17; c: "#0a84ff" }
                        Rectangle { x: 16; width: parent.width - 16; height: 1; y: parent.height - 1; color: w.line }
                        MouseArea { anchors.fill: parent; onClicked: { backend.setLayoutIndicator("text"); mode = "text" } } }
                    Item { width: parent.width; height: 52
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Флаг страны"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        Icon { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; visible: mode === "flag"; n: "check"; sz: 17; c: "#0a84ff" }
                        MouseArea { anchors.fill: parent; onClicked: { backend.setLayoutIndicator("flag"); mode = "flag" } } } }
                Card {
                    Item { width: parent.width; height: 64
                        Text { x: 16; y: 12; text: qsTr("Прокрутка с зажатым колесом"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        Text { x: 16; y: 34; width: parent.width - 100; elide: Text.ElideRight; text: qsTr("Зажмите колесо и ведите мышь: чем дальше, тем быстрее"); color: w.sub; font.pixelSize: 12; font.family: "Inter" }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: backend.wheelDrag(); onToggled: (v) => backend.setWheelDrag(v) } } } } }
            Loader { visible: active; asynchronous: true; active: w.cur === "appearance" && w.atab === "dock"; width: parent.width; transform: Translate { x: (1 - w.tabA) * 18 * w.tabDir } sourceComponent: Column { spacing: 16; width: parent.width
                property var d: backend.dock()
                component Lbl: Item { property string caption; property string lo: ""; property string hi: ""; property real v: 0; property bool live: true; signal moved(real x)
                    width: parent ? parent.width : 0; height: 78; opacity: live ? 1 : 0.4
                    Text { x: 16; y: 10; text: caption; color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                    Bar { y: 14; v: parent.v; onMoved: (x) => { if (parent.live) parent.moved(x) } }
                    Text { x: 16; y: 56; text: lo; color: w.sub; font.pixelSize: 12; font.family: "Inter" }
                    Text { anchors.right: parent.right; anchors.rightMargin: 16; y: 56; text: hi; color: w.sub; font.pixelSize: 12; font.family: "Inter" } }
                Card {
                    Item { width: parent.width; height: 52
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Авто размер под экран"); color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: d.autoSize !== false
                            onToggled: (v) => { backend.setDock("autoSize", v); d = backend.dock() } } }
                    Item { width: parent.width; height: 34
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 100; wrapMode: Text.Wrap; font.pixelSize: 12; font.family: "Inter"; color: w.sub; text: backend.scaleInfo() }
                        Text { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Обновить"); color: "#0a84ff"; font.pixelSize: 12; font.family: "Inter"
                               MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: { backend.rescanScale(); rescanT.start() } } }
                        Timer { id: rescanT; interval: 900; onTriggered: d = backend.dock() } } }
                Card {
                    Lbl { caption: qsTr("Размер"); lo: qsTr("Меньше"); hi: qsTr("Больше"); v: (d.size - 48) / 64; onMoved: (x) => backend.setDock("size", Math.round(48 + 64 * x)) }
                    Item { width: parent.width; height: 52
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Увеличение при наведении"); color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Sw { id: magsw; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: d.magnification
                            onToggled: (v) => { backend.setDock("magnification", v); d = backend.dock() } } }
                    Lbl { caption: qsTr("Сила увеличения"); lo: qsTr("Слабее"); hi: qsTr("Сильнее"); live: magsw.on; v: d.magStrength; onMoved: (x) => backend.setDock("magStrength", Math.round(x * 100) / 100) } }
                Card {
                    Lbl { caption: qsTr("Скорость анимации"); lo: qsTr("Медленно"); hi: qsTr("Быстро"); v: (Math.log(d.speed / 0.4) / Math.log(3 / 0.4))
                        onMoved: (x) => backend.setDock("speed", Math.round(0.4 * Math.pow(3 / 0.4, x) * 100) / 100) }
                    Item { width: parent.width; height: 52
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Автоматически скрывать и показывать док"); color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: d.autohide; onToggled: (v) => backend.setDock("autohide", v) } }
                    Item { width: parent.width; height: 64
                        Text { x: 16; y: 10; text: qsTr("Умное скрытие"); color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Text { x: 16; y: 34; text: qsTr("Док уходит вниз, когда окно заходит на него; вернуть — подвести курсор к нижнему краю"); color: w.sub; font.pixelSize: 12; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: d.smartHide === true; onToggled: (v) => { backend.setDock("smartHide", v); d = backend.dock() } } }
                    Item { width: parent.width; height: 64
                        Text { x: 16; y: 10; text: qsTr("Открытые приложения справа от разделителя"); color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Text { x: 16; y: 34; text: qsTr("Не закреплённые приложения; ПКМ по значку — «Оставить в доке»"); color: w.sub; font.pixelSize: 12; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: d.showRunning !== false; onToggled: (v) => { backend.setDock("showRunning", v); d = backend.dock() } } } }
                Card {
                    Text { x: 16; text: qsTr("Стиль значков"); color: w.sub; font.pixelSize: 13; height: 30; verticalAlignment: Text.AlignBottom }
                    Flow { x: 16; width: parent.width - 32; spacing: 14
                        Repeater { model: [{k: "auto", n: qsTr("Авто")}, {k: "default", n: qsTr("Обычный")}, {k: "dark", n: qsTr("Тёмный")}, {k: "clear", n: qsTr("Прозрачный")}, {k: "tinted", n: qsTr("Цветной")}]
                            Column { spacing: 6
                                Rectangle { width: 84; height: 84; radius: 18; color: "#8a9bb0"; clip: true
                                    border.width: d.iconStyle === modelData.k ? 3 : 0; border.color: "#0a6cff"
                                    Image { anchors.centerIn: parent; width: 64; height: 64; sourceSize: Qt.size(128, 128)
                                        source: "image://theme/hyperfiles?" + (modelData.k === "auto" ? (w.dark ? "dark" : "default") : modelData.k) + "|" + d.iconTint }
                                    MouseArea { anchors.fill: parent; onClicked: { backend.setDock("iconStyle", modelData.k); d = backend.dock() } } }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.n; color: w.fg; font.pixelSize: 12; font.family: "Inter" } } } }
                    Item { width: parent.width; height: Math.max(52, Math.ceil(8 * 34 / Math.max(1, parent.width - 120)) * 34 + 18); opacity: d.iconStyle === "tinted" ? 1 : 0.4
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Цвет"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        Flow { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 10; width: Math.min(parent.width - 120, 8 * 34)
                            layoutDirection: Qt.RightToLeft
                            Repeater { model: ["#0a84ff", "#bf5af2", "#ff375f", "#ff9f0a", "#30d158", "#64d2ff", "#ffd60a", "#8e8e93"]
                                Rectangle { width: 24; height: 24; radius: 12; color: modelData
                                    border.width: d.iconTint === modelData ? 3 : 1; border.color: d.iconTint === modelData ? w.fg : w.line
                                    MouseArea { anchors.fill: parent; enabled: d.iconStyle === "tinted"
                                        onClicked: { backend.setDock("iconTint", modelData); d = backend.dock() } } } } } } }
                Card {
                    Text { x: 16; text: qsTr("Стиль отдельных значков"); color: w.sub; font.pixelSize: 13; height: 30; verticalAlignment: Text.AlignBottom }
                    Repeater { model: backend.dockApps()
                        Item { id: orow; width: parent.width; height: 48
                            property string cs: (d.iconOverrides && d.iconOverrides[modelData.id]) || ""
                            readonly property var order: ["", "default", "dark", "clear", "tinted"]
                            readonly property var names: [qsTr("Как у всех"), qsTr("Обычный"), qsTr("Тёмный"), qsTr("Прозрачный"), qsTr("Цветной")]
                            Image { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; sourceSize: Qt.size(96, 96)
                                source: "image://theme/" + modelData.icon + "?" + ((cs || d.iconStyle) === "auto" ? (w.dark ? "dark" : "default") : (cs || d.iconStyle)) + "|" + d.iconTint }
                            Text { x: 60; anchors.verticalCenter: parent.verticalCenter; text: modelData.name; color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 220; elide: Text.ElideRight }
                            Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                                label: orow.names[orow.order.indexOf(orow.cs)]
                                onClicked: { backend.setIconOverride(modelData.id, orow.order[(orow.order.indexOf(orow.cs) + 1) % 5]); d = backend.dock() } } } } }
                Text { text: qsTr("Изменения применяются сразу."); color: w.sub; font.pixelSize: 12; font.family: "Inter" } } }
            Loader { visible: active; asynchronous: true; active: w.cur === "appearance" && w.atab === "desk"; width: parent.width; transform: Translate { x: (1 - w.tabA) * 18 * w.tabDir } sourceComponent: Column { spacing: 16; width: parent.width
                property var d: backend.dock()
                Card {
                    Item { width: parent.width; height: 58
                        Text { x: 16; y: 9; text: qsTr("Жидкое стекло"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        Text { x: 16; y: 32; text: qsTr("Одна настройка для дока, меню, поиска и окон. Док меняется сразу"); color: w.sub; font.pixelSize: 12; font.family: "Inter"; width: parent.width - 32; elide: Text.ElideRight } }
                    Item { width: parent.width; height: 74; opacity: d.glass === 0 ? 0.4 : 1; enabled: d.glass !== 0
                        Bar { v: d.density === undefined ? 0.5 : d.density; ticks: 3; snap: 0.5; onMoved: (x) => backend.setGlassDensity(x) }
                        Text { x: 16; y: 50; text: qsTr("Прозрачнее"); color: w.sub; font.pixelSize: 12; font.family: "Inter" }
                        Text { anchors.right: parent.right; anchors.rightMargin: 16; y: 50; text: qsTr("Плотнее"); color: w.sub; font.pixelSize: 12; font.family: "Inter" } }
                    Repeater { model: [{k: 2, n: qsTr("Полное"), s: qsTr("Преломление и блики")}, {k: 1, n: qsTr("Упрощённое"), s: qsTr("Только размытие: меньше нагрузка на видеокарту")}, {k: 0, n: qsTr("Без прозрачности"), s: qsTr("Сплошные панели: для слабых компьютеров и виртуальных машин")}]
                        Item { width: parent.width; height: 52
                            readonly property bool on: (d.glass === undefined ? 2 : d.glass) === modelData.k
                            Rectangle { x: 16; width: parent.width - 16; height: 1; color: w.line }
                            Text { x: 16; y: 8; text: modelData.n; color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                            Text { x: 16; y: 28; text: modelData.s; color: w.sub; font.pixelSize: 12; font.family: "Inter"; width: parent.width - 70; elide: Text.ElideRight }
                            Icon { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; visible: parent.on; n: "check"; sz: 17; c: "#0a84ff" }
                            MouseArea { anchors.fill: parent; onClicked: { backend.setDock("glass", modelData.k); d = backend.dock() } } } } }
                Card {
                    Item { width: parent.width; height: 64
                        Text { x: 16; y: 10; text: qsTr("Колышущиеся окна"); color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Text { x: 16; y: 34; text: qsTr("Окно слегка покачивается, когда его тянут и отпускают"); color: w.sub; font.pixelSize: 12; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: d.wobbly !== false; onToggled: (v) => { backend.setDock("wobbly", v); d = backend.dock() } } }
                    Item { width: parent.width; height: 64
                        Text { x: 16; y: 10; text: qsTr("Переключение окон «Листы бумаги»"); color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Text { x: 16; y: 34; text: qsTr("Выкл.: Flip 3D (Alt+Tab)"); color: w.sub; font.pixelSize: 12; font.family: "Inter"; width: parent.width - 90; elide: Text.ElideRight }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: d.paper === true; onToggled: (v) => { backend.setDock("paper", v); d = backend.dock() } } } } } }
            Loader { visible: active; asynchronous: true; active: w.cur === "appearance" && w.atab === "panel"; width: parent.width; transform: Translate { x: (1 - w.tabA) * 18 * w.tabDir } sourceComponent: Column { spacing: 16; width: parent.width
                property string mode: (backend.rev, backend.layoutIndicator())
                Card {
                    Item { width: parent.width; height: 44
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Индикатор раскладки"); color: w.fg; font.pixelSize: 14; font.weight: Font.DemiBold; font.family: "Inter" } }
                    Repeater { model: [{k: "text", n: qsTr("Текст (RU / EN)")}, {k: "flag", n: qsTr("Флаг страны")}]
                        Item { width: parent.width; height: 52
                            Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: modelData.n; color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                            Icon { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; visible: mode === modelData.k; n: "check"; sz: 17; c: "#0a84ff" }
                            MouseArea { anchors.fill: parent; onClicked: { backend.setLayoutIndicator(modelData.k); mode = modelData.k } } } } } } }
            Loader { visible: active; active: w.vis === "gate"; width: parent.width; height: active ? 420 : 0; sourceComponent: Item {
                GateCard { anchors.horizontalCenter: parent.horizontalCenter; y: 40; dark: w.dark; title: w.curName; note: gate.face ? qsTr("Посмотрите в камеру или введите пароль") : qsTr("Введите пароль, чтобы открыть") } } }
            Loader { visible: active; asynchronous: true; active: w.vis === "account"; width: parent.width; sourceComponent: Column { id: ac; spacing: 18; width: parent.width; property string msg: ""
                Connections { target: backend; function onSecResult(r) { ac.msg = r } }
                Item { width: parent.width; height: 128
                    Avatar { id: av; width: 116; height: 116; src: backend.avatar }
                    Column { x: 140; anchors.verticalCenter: av.verticalCenter; spacing: 10; width: parent.width - 140
                        Rectangle { width: Math.min(340, parent.width); height: 40; radius: 12; color: w.card; border.width: 1; border.color: nf.activeFocus ? "#0a6cff" : w.line
                            TextInput { id: nf; anchors.fill: parent; anchors.margins: 11; verticalAlignment: TextInput.AlignVCenter; text: backend.fullName(); color: w.fg; font.pixelSize: 17; font.weight: Font.DemiBold; font.family: "Inter"; clip: true; selectByMouse: true; maximumLength: 60; onAccepted: { backend.setFullName(text); focus = false } } }
                        Row { spacing: 10; Btn { label: qsTr("Выбрать картинку…"); onClicked: { ac.msg = ""; backend.pickAvatar() } } Btn { visible: nf.text.trim() !== "" && nf.text !== backend.fullName(); label: qsTr("Сохранить имя"); onClicked: { backend.setFullName(nf.text); nf.focus = false } } } } }
                Flow { width: parent.width; spacing: 14
                    Repeater { model: backend.avatars()
                        Item { width: 72; height: 72; Avatar { anchors.fill: parent; anchors.margins: 3; src: modelData } Rectangle { anchors.fill: parent; radius: 36; color: "transparent"; border.width: 3; border.color: am.containsMouse ? "#0a6cff" : "transparent" } Goo { press: 0.92 }
                            MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; onClicked: { ac.msg = ""; backend.setAvatar(modelData) } } } } }
                Text { width: parent.width; wrapMode: Text.Wrap; color: w.sub; font.pixelSize: 13; font.family: "Inter"; text: ac.msg !== "" ? ac.msg : qsTr("Картинка и имя видны на экране входа и на экране блокировки.") } } }
            Loader { visible: active; asynchronous: true; active: w.vis === "boot"; width: parent.width; sourceComponent: Column { id: bt; spacing: 16; width: parent.width; property string msg: ""; property bool busy: false
                property var st: (backend.rev, backend.bootInfo())
                property bool menu: st.menu; property int wait: st.timeout; property string def: st["default"]; property bool other: st.other; readonly property bool changed: menu !== st.menu || wait !== st.timeout || def !== st["default"] || other !== st.other
                onStChanged: { menu = st.menu; wait = st.timeout; def = st["default"]; other = st.other }
                Connections { target: backend; function onSecResult(r) { bt.busy = false; bt.msg = r } }
                Text { visible: bt.st.live; width: parent.width; wrapMode: Text.Wrap; color: w.sub; font.pixelSize: 14; font.family: "Inter"; text: qsTr("Меню загрузки появится здесь после установки системы на диск.") }
                Card { visible: !bt.st.live
                    Item { width: parent.width; height: 66
                        Column { x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 2; width: parent.width - 100
                            Text { text: qsTr("Показывать меню при включении"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                            Text { width: parent.width; wrapMode: Text.Wrap; color: w.sub; font.pixelSize: 12; font.family: "Inter"; text: bt.menu ? qsTr("Можно выбрать, какую систему запустить.") : qsTr("Сразу запускается выбранная система. Чтобы открыть меню, нажмите Esc сразу после включения.") } }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: bt.menu; onToggled: (v) => bt.menu = v } }
                    Item { visible: bt.menu; width: parent.width; height: visible ? 60 : 0
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Ждать выбора"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        Row { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                            Repeater { model: [3, 5, 10, 30]
                                Rectangle { readonly property bool on: bt.wait === modelData; width: wt.implicitWidth + 24; height: 32; radius: 16; color: on ? "#0a6cff" : (w.dark ? "#26ffffff" : "#14000000"); Goo {}
                                    Text { id: wt; anchors.centerIn: parent; text: modelData + qsTr(" с"); color: parent.on ? "white" : w.fg; font.pixelSize: 13; font.family: "Inter" }
                                    MouseArea { anchors.fill: parent; onClicked: bt.wait = modelData } } } } }
                    Item { visible: bt.st.entries.some(e => e.other); width: parent.width; height: visible ? 52 : 0
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Другие системы в начале списка"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: bt.other; onToggled: (v) => bt.other = v } } }
                Text { visible: !bt.st.live && bt.st.entries.length > 1; text: qsTr("Запускать по умолчанию"); color: w.fg; font.pixelSize: 15; font.weight: Font.DemiBold; font.family: "Inter" }
                Card { visible: !bt.st.live && bt.st.entries.length > 1
                    Repeater { model: bt.st.entries
                        Item { width: parent ? parent.width : 0; height: 48; readonly property bool on: bt.def === modelData.id || (bt.def === "" && index === 0)
                            Text { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 70; elide: Text.ElideRight; text: modelData.name; color: w.fg; font.pixelSize: 14; font.family: "Inter"; font.weight: parent.on ? Font.DemiBold : Font.Normal }
                            Icon { visible: parent.on; anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; n: "check"; sz: 19; c: "#0a6cff" }
                            MouseArea { anchors.fill: parent; onClicked: bt.def = modelData.id } } } }
                Btn { visible: bt.changed && !bt.busy && !bt.st.live; label: qsTr("Применить"); onClicked: { bt.busy = true; bt.msg = qsTr("Ожидание пароля администратора…"); backend.setBoot(bt.menu, bt.wait, bt.def, bt.other) } }
                Text { visible: text !== ""; width: parent.width; wrapMode: Text.Wrap; color: w.sub; font.pixelSize: 13; font.family: "Inter"; text: bt.msg } } }
            Loader { visible: active; asynchronous: true; active: w.cur === "lang"; width: parent.width; sourceComponent: Column { id: lg; spacing: 16; width: parent.width; property string sel: backend.curLang(); property string msg: ""
                Connections { target: backend; function onSecResult(r) { lg.msg = r } }
                Card { Repeater { model: [{k: "ru", n: "Русский"}, {k: "uk", n: "Українська"}, {k: "en", n: "English"}, {k: "kk", n: "Қазақша"}]
                    Item { width: parent ? parent.width : 0; height: 50
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: modelData.n; color: w.fg; font.pixelSize: 15; font.family: "Inter"; font.weight: lg.sel === modelData.k ? Font.DemiBold : Font.Normal }
                        Icon { visible: lg.sel === modelData.k; anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; n: "check"; sz: 19; c: "#0a6cff" }
                        MouseArea { anchors.fill: parent; onClicked: if (lg.sel !== modelData.k) { lg.sel = modelData.k; lg.msg = ""; backend.setLang(modelData.k) } } } } }
                Text { width: parent.width; wrapMode: Text.Wrap; color: w.sub; font.pixelSize: 13; font.family: "Inter"; text: lg.msg !== "" ? lg.msg : qsTr("Меняются меню, программы, экран входа и экран блокировки. Чтобы язык сменился везде, выйдите из системы и войдите снова.") } } }
            Loader { visible: active; asynchronous: true; active: w.vis === "lock"; width: parent.width; sourceComponent: Column { id: lk; spacing: 16; width: parent.width
                property var st: (backend.lockRev, backend.lockInfo())
                property var fid: (backend.rev, backend.faceIdInfo())
                property string msg: ""; property bool busy: false
                property bool hasPw: backend.hasPassword(); property bool askNew: false; property string npErr: ""
                function trySetPassword() {
                    if (np1.text.length < 4) { npErr = qsTr("Пароль слишком короткий: минимум 4 символа"); return }
                    if (np1.text !== np2.text) { npErr = qsTr("Пароли не совпадают"); return }
                    npErr = ""; busy = true; msg = qsTr("Подтвердите действие вашим текущим паролем…"); backend.setPassword(np1.text)
                }
                Connections { target: backend
                    function onPassResult(ok, r) { lk.busy = false; lk.msg = r; np1.text = ""; np2.text = ""; lk.npErr = ""
                        if (ok) lk.askNew = false; lk.hasPw = backend.hasPassword() } }
                Item { id: pv; visible: w.ltab !== "pass"; width: parent.width; height: Math.round(Math.min(width, 620) * 9 / 16)
                    Item { id: pvIn; clip: true; width: Math.min(parent.width, 620); height: parent.height; anchors.horizontalCenter: parent.horizontalCenter
                        Item { id: pvSrc; anchors.fill: parent
                            LockFace { id: pvFace; anchors.fill: parent; type: lk.st.type; glass: lk.st.glass; wall: lk.st.crop !== "" ? lk.st.crop : lk.st.wall; video: lk.st.video; front: lk.st.front; dy: lk.st.dy; lang: backend.lang; Behavior on dy { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                                Timer { interval: 1000; running: true; repeat: true; onTriggered: pvFace.now = new Date() } }
                            Column { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.66; spacing: parent.height * 0.028
                                Avatar { anchors.horizontalCenter: parent.horizontalCenter; width: pvSrc.height * 0.11; height: width; src: backend.avatar }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: backend.fullName(); color: "#ffffff"; font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: Math.max(7, pvSrc.height * 0.024) }
                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: pvSrc.height * 0.36; height: pvSrc.height * 0.052; radius: height / 2; color: "#40ffffff"; border.width: 1; border.color: "#66ffffff"; Text { anchors.centerIn: parent; text: qsTr("Введите пароль"); color: "#c8ffffff"; font.family: "Inter"; font.pixelSize: Math.max(7, pvSrc.height * 0.022) } } } }
                        Corners { r: 20 }
                        Rectangle { anchors.fill: parent; radius: 20; color: "transparent"; border.width: 1; border.color: w.hair } } }
                Seg { tabs: [{k: "clock", n: qsTr("Часы")}, {k: "wall", n: qsTr("Обои")}, {k: "pass", n: qsTr("Пароль")}]; sel: w.ltab; onPick: (k) => w.ltab = k }
                Column { visible: w.ltab === "clock"; width: parent.width; spacing: 16; transform: Translate { x: (1 - w.tabA) * 18 * w.tabDir }
                    Grid { id: cr; width: parent.width; spacing: 12; columns: 3
                        Repeater { model: ["helv", "round", "space", "book", "neon", "two"]
                            Item { id: ct; property real radius: 15; width: (cr.width - 24) / 3; height: Math.round(width * 0.54); readonly property bool on: lk.st.type === modelData; readonly property bool tall: modelData === "two"; Goo { press: 0.97; pull: 0 }
                                Item { anchors.fill: parent; anchors.margins: 4; clip: true
                                    LockFace { height: ct.height * (ct.tall ? 2.35 : modelData === "space" ? 2.2 : modelData === "neon" ? 2.45 : 2.75); width: height * 16 / 9; x: (parent.width - width) / 2; y: parent.height / 2 - height * (ct.tall ? 0.313 : 0.234); bare: true; type: modelData; glass: lk.st.glass; wall: lk.st.wall; now: pvFace.now; lang: backend.lang }
                                    Corners { r: 12; anchors.margins: -8; radius: 20; border.width: 8 } }
                                Rectangle { anchors.fill: parent; radius: 15; color: "transparent"; border.width: 3; border.color: ct.on ? "#0a6cff" : "transparent" }
                                MouseArea { anchors.fill: parent; onClicked: backend.setLock("type", modelData) } } } }
                    Card { Item { width: parent.width; height: 54
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Стекло"); color: w.fg; font.pixelSize: 15; font.family: "Inter" }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: lk.st.glass; onToggled: (v) => backend.setLock("glass", v ? "1" : "0") } Rectangle { visible: lk.st.video === ""; x: 16; width: parent.width - 16; height: 1; y: parent.height - 1; color: w.line } }
                    Item { visible: lk.st.video === ""; width: parent.width; height: visible ? 66 : 0
                        Column { x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 2; width: parent.width - 100
                            Text { text: qsTr("Эффект глубины"); color: w.fg; font.pixelSize: 15; font.family: "Inter" }
                            Text { width: parent.width; wrapMode: Text.Wrap; color: w.sub; font.pixelSize: 12; font.family: "Inter"
                                text: !lk.st.want || lk.st.state === "on" ? qsTr("Люди и горы на обоях слегка заходят на часы.") : lk.st.state === "busy" ? qsTr("Отделяю передний план…") : lk.st.state === "cover" ? qsTr("Сейчас выключен: на этих обоях закрылось бы время.") : qsTr("На этих обоях его не видно.") } }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: lk.st.want; onToggled: (v) => backend.setLock("want", v ? "1" : "0") } } } }
                Column { visible: w.ltab === "wall"; width: parent.width; spacing: 16; transform: Translate { x: (1 - w.tabA) * 18 * w.tabDir }
                    WallGrid {} }
                Loader { visible: active; active: w.ltab === "pass" && !backend.gateOpen; width: parent.width; height: active ? 330 : 0; sourceComponent: Item {
                    GateCard { anchors.horizontalCenter: parent.horizontalCenter; y: 14; dark: w.dark; title: qsTr("Пароль"); note: gate.face ? qsTr("Посмотрите в камеру или введите пароль") : qsTr("Введите пароль, чтобы открыть") } } }
                Column { visible: w.ltab === "pass" && backend.gateOpen; width: parent.width; spacing: 16
                Card {
                    Row2 { title: qsTr("Пароль учётной записи «") + backend.userName() + "»"; value: lk.hasPw ? qsTr("\u25cf Задан") : qsTr("\u25cb Не задан") }
                    Item { width: parent.width; height: 64
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 190; wrapMode: Text.Wrap; color: w.sub; font.pixelSize: 12; font.family: "Inter"
                            text: lk.hasPw ? qsTr("Экран блокировки открывается только этим паролем: неверный пароль не пропускается.")
                                            : qsTr("Сейчас экран блокировки открывается кнопкой «Войти» без пароля. Задайте пароль, и разблокировать можно будет только им.") }
                        Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                            label: lk.hasPw ? qsTr("Сменить пароль") : qsTr("Задать пароль")
                            onClicked: { lk.askNew = !lk.askNew; lk.msg = ""; lk.npErr = ""; if (lk.askNew) np1.forceActiveFocus() } } } }
                Item { parent: w.contentItem; anchors.fill: parent; visible: lk.askNew; z: 1000
                    Rectangle { anchors.fill: parent; color: "#99000000"; MouseArea { anchors.fill: parent } }
                    Rectangle { anchors.centerIn: parent; width: Math.min(440, parent.width - 60); height: dlgN.implicitHeight + 8; radius: 18; color: w.paneBg; border.width: 1; border.color: w.line
                    Column { id: dlgN; width: parent.width; spacing: 8; topPadding: 16; bottomPadding: 16
                    Text { x: 16; text: lk.hasPw ? qsTr("Смена пароля") : qsTr("Задать пароль"); color: w.fg; font.pixelSize: 18; font.weight: Font.DemiBold; font.family: "Inter" }
                    Text { x: 16; text: qsTr("Новый пароль (минимум 4 символа)"); color: w.sub; font.pixelSize: 13; font.family: "Inter"; width: parent.width - 32; wrapMode: Text.Wrap }
                    Rectangle { x: 16; width: parent.width - 32; height: 38; radius: 10; color: w.card; border.width: 1; border.color: np1.activeFocus ? "#0a6cff" : w.line
                        TextInput { id: np1; anchors.fill: parent; anchors.margins: 10; verticalAlignment: TextInput.AlignVCenter; passwordCharacter: "•"; echoMode: TextInput.Password
                            color: w.fg; font.pixelSize: 14; font.family: "Inter"; clip: true; enabled: !lk.busy; KeyNavigation.tab: np2 } }
                    Text { x: 16; text: qsTr("Повторите пароль"); color: w.sub; font.pixelSize: 13; font.family: "Inter" }
                    Rectangle { x: 16; width: parent.width - 32; height: 38; radius: 10; color: w.card; border.width: 1; border.color: np2.activeFocus ? "#0a6cff" : w.line
                        TextInput { id: np2; anchors.fill: parent; anchors.margins: 10; verticalAlignment: TextInput.AlignVCenter; passwordCharacter: "•"; echoMode: TextInput.Password
                            color: w.fg; font.pixelSize: 14; font.family: "Inter"; clip: true; enabled: !lk.busy; onAccepted: lk.trySetPassword() } }
                    Text { visible: lk.npErr !== ""; x: 16; text: lk.npErr; color: "#ff453a"; font.pixelSize: 13; font.family: "Inter"; width: parent.width - 32; wrapMode: Text.Wrap }
                    Row { x: 16; spacing: 10
                        Btn { label: lk.hasPw ? qsTr("Сменить пароль") : qsTr("Установить пароль"); onClicked: lk.trySetPassword() }
                        Btn { label: qsTr("Отмена"); onClicked: { lk.askNew = false; np1.text = ""; np2.text = ""; lk.npErr = "" } } } } } }
                Timer { interval: 1500; running: true; repeat: true; onTriggered: lk.fid = backend.faceIdInfo() }
                Card {
                    Row2 { title: "HyperID"; value: lk.fid.enrolled ? qsTr("\u25cf Лицо записано") : qsTr("\u25cb Не настроено") }
                    Item { width: parent.width; height: 64
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 200; wrapMode: Text.Wrap; color: w.sub; font.pixelSize: 12; font.family: "Inter"
                            text: !lk.fid.camera ? qsTr("Камера не найдена: HyperID недоступен.")
                                : !lk.fid.ready ? qsTr("Компоненты HyperID доустанавливаются автоматически при подключении к интернету. Подождите несколько минут.")
                                : !lk.hasPw ? qsTr("Сначала задайте пароль учётной записи: HyperID работает только вместе с ним.")
                                : qsTr("Разблокировка экрана по лицу с проверкой «живого» человека (не фото и не экран телефона). После перезагрузки и выхода из системы всегда нужен пароль.") }
                        Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                            visible: lk.fid.camera && lk.fid.ready && lk.hasPw; label: lk.fid.enrolled ? qsTr("Записать заново") : qsTr("Настроить HyperID")
                            onClicked: backend.faceIdEnroll() } }
                    Item { visible: lk.fid.enrolled; width: parent.width; height: visible ? 52 : 0
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Разблокировать по лицу"); color: w.fg; font.pixelSize: 15; font.family: "Inter" }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: lk.fid.enabled
                            onToggled: (v) => { backend.faceIdSet("enabled", v); lk.fid = backend.faceIdInfo() } } }
                    Item { visible: lk.fid.enrolled; width: parent.width; height: visible ? 64 : 0
                        Column { x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                            Text { text: qsTr("Строгая проверка"); color: w.fg; font.pixelSize: 15; font.family: "Inter" }
                            Text { text: qsTr("Случайное задание (повернуть голову) защищает от записанного видео."); color: w.sub; font.pixelSize: 12; font.family: "Inter"; width: lk.width - 110; wrapMode: Text.Wrap } }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: lk.fid.strict
                            onToggled: (v) => { backend.faceIdSet("strict", v); lk.fid = backend.faceIdInfo() } } }
                    Item { visible: lk.fid.enrolled; width: parent.width; height: visible ? 52 : 0
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Удалить сохранённое лицо"); color: "#ff453a"; font.pixelSize: 15; font.family: "Inter" }
                        Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; label: qsTr("Удалить")
                            onClicked: { backend.faceIdRemove(); lk.fid = backend.faceIdInfo() } } }
                }
                Card {
                    Item { width: parent.width; height: 60
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Блокировать при простое"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        Row { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                            Repeater { model: [{k: 0, n: qsTr("Никогда")}, {k: 5, n: qsTr("5 мин")}, {k: 10, n: qsTr("10 мин")}, {k: 30, n: qsTr("30 мин")}]
                                Rectangle { readonly property bool on: lk.st.idle === modelData.k; width: it2.implicitWidth + 24; height: 32; radius: 16; color: on ? "#0a6cff" : (w.dark ? "#26ffffff" : "#14000000"); Goo {}
                                    Text { id: it2; anchors.centerIn: parent; text: modelData.n; color: parent.on ? "white" : w.fg; font.pixelSize: 13; font.family: "Inter" }
                                    MouseArea { anchors.fill: parent; onClicked: backend.setLock("idle", String(modelData.k)) } } } } }
                    Item { width: parent.width; height: 52
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Блокировать после сна"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: lk.st.resume; onToggled: (v) => backend.setLock("resume", v ? "1" : "0") } } }
                Text { text: lk.msg; visible: lk.msg !== ""; color: lk.busy ? w.sub : w.fg; font.pixelSize: 13; font.family: "Inter"; wrapMode: Text.Wrap; width: parent.width }
                Btn { label: qsTr("Заблокировать сейчас"); onClicked: backend.lockNow() } } } }
            Loader { visible: active; asynchronous: true; active: w.vis === "applock"; width: parent.width; sourceComponent: Column { id: al; spacing: 16; width: parent.width; readonly property bool ok: backend.hasPassword()
                Text { width: parent.width; wrapMode: Text.Wrap; color: w.sub; font.pixelSize: 13; font.family: "Inter"; text: al.ok ? qsTr("Перед запуском программы спросят лицо или пароль.") : backend.live ? qsTr("Заработает после установки системы: в пробном режиме пароля нет.") : qsTr("Сначала задайте пароль в разделе «Экран блокировки».") }
                Btn { visible: !al.ok && !backend.live; label: qsTr("Задать пароль"); onClicked: w.cur = "lock" }
                Card { opacity: al.ok ? 1 : 0.5; enabled: al.ok; Repeater { model: backend.lockApps()
                    Item { width: parent ? parent.width : 0; height: 54
                        Image { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; source: "image://theme/" + modelData.icon; sourceSize: Qt.size(68, 68); mipmap: true }
                        Text { x: 60; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 150; elide: Text.ElideRight; text: modelData.name; color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        Rectangle { x: 60; width: parent.width - 60; height: 1; y: parent.height - 1; color: w.line }
                        Sw { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: modelData.on; onToggled: (v) => backend.setAppLock(modelData.id, v) } } } } } }
            Loader { visible: active; asynchronous: true; active: w.vis === "security"; width: parent.width; sourceComponent: Column { id: sec; spacing: 16; width: parent.width
                property int rev: 0
                property string msg: ""
                property bool busy: false
                property bool askPw: false
                property string pwErr: ""
                function refreshSw() { fwSw.on = backend.firewallOn(); rootSw.on = backend.rootOn(); rev++ }
                function tryEnableRoot() {
                    if (rp1.text.length < 4) { pwErr = qsTr("Пароль root обязателен: минимум 4 символа"); return }
                    if (rp1.text !== rp2.text) { pwErr = qsTr("Пароли не совпадают"); return }
                    pwErr = ""; busy = true; msg = qsTr("Ожидание пароля администратора…"); backend.setRoot(true, rp1.text)
                }
                Connections { target: backend
                    function onSecResult(r) { sec.busy = false; sec.msg = r; sec.askPw = false; rp1.text = ""; rp2.text = ""; sec.pwErr = ""; sec.refreshSw() } }
                Card { Repeater { model: { sec.rev; return (backend.rev, backend.security()) }
                    Row2 { title: modelData.name; value: (modelData.ok ? "\u25cf " : "\u25cb ") + modelData.text } } }
                Card {
                    Item { width: parent.width; height: 52
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Брандмауэр"); color: w.fg; font.pixelSize: 15; font.family: "Inter" }
                        Sw { id: fwSw; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: (backend.rev, backend.firewallOn())
                            onToggled: (v) => { sec.busy = true; sec.msg = qsTr("Ожидание пароля администратора…"); backend.setFirewall(v) } } }
                    Item { width: parent.width; height: 64
                        Column { x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                            Text { text: qsTr("Учётная запись root"); color: w.fg; font.pixelSize: 15; font.family: "Inter" }
                            Text { text: qsTr("По умолчанию отключена. Чтобы включить, нужно задать пароль."); color: w.sub; font.pixelSize: 12; font.family: "Inter"; width: sec.width - 110; wrapMode: Text.Wrap } }
                        Sw { id: rootSw; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; on: backend.rootOn()
                            onToggled: (v) => { if (v) { sec.askPw = true; sec.msg = ""; rp1.forceActiveFocus() } else { sec.askPw = false; sec.busy = true; sec.msg = qsTr("Ожидание пароля администратора…"); backend.setRoot(false, "") } } } } }
                Item { parent: w.contentItem; anchors.fill: parent; visible: sec.askPw; z: 1000
                    Rectangle { anchors.fill: parent; color: "#99000000"; MouseArea { anchors.fill: parent } }
                    Rectangle { anchors.centerIn: parent; width: Math.min(440, parent.width - 60); height: dlgP.implicitHeight + 8; radius: 18; color: w.paneBg; border.width: 1; border.color: w.line
                    Column { id: dlgP; width: parent.width; spacing: 8; topPadding: 16; bottomPadding: 16
                    Text { x: 16; text: qsTr("Включить root"); color: w.fg; font.pixelSize: 18; font.weight: Font.DemiBold; font.family: "Inter" }
                    Text { x: 16; text: qsTr("Придумайте пароль root (минимум 4 символа)"); color: w.sub; font.pixelSize: 13; font.family: "Inter"; width: parent.width - 32; wrapMode: Text.Wrap }
                    Rectangle { x: 16; width: parent.width - 32; height: 38; radius: 10; color: w.card; border.width: 1; border.color: rp1.activeFocus ? "#0a6cff" : w.line
                        TextInput { id: rp1; anchors.fill: parent; anchors.margins: 10; verticalAlignment: TextInput.AlignVCenter; passwordCharacter: "•"; echoMode: TextInput.Password
                            color: w.fg; font.pixelSize: 14; font.family: "Inter"; clip: true; KeyNavigation.tab: rp2 } }
                    Text { x: 16; text: qsTr("Повторите пароль"); color: w.sub; font.pixelSize: 13; font.family: "Inter" }
                    Rectangle { x: 16; width: parent.width - 32; height: 38; radius: 10; color: w.card; border.width: 1; border.color: rp2.activeFocus ? "#0a6cff" : w.line
                        TextInput { id: rp2; anchors.fill: parent; anchors.margins: 10; verticalAlignment: TextInput.AlignVCenter; passwordCharacter: "•"; echoMode: TextInput.Password
                            color: w.fg; font.pixelSize: 14; font.family: "Inter"; clip: true; onAccepted: sec.tryEnableRoot() } }
                    Text { visible: sec.pwErr !== ""; x: 16; text: sec.pwErr; color: "#ff453a"; font.pixelSize: 13; font.family: "Inter"; width: parent.width - 32; wrapMode: Text.Wrap }
                    Row { x: 16; spacing: 10
                        Btn { label: qsTr("Включить root"); onClicked: sec.tryEnableRoot() }
                        Btn { label: qsTr("Отмена"); onClicked: { sec.askPw = false; rp1.text = ""; rp2.text = ""; sec.pwErr = ""; rootSw.on = false } } } } } }
                Card {
                    Item { width: parent.width; height: 56
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Браузер в режиме блокировки (AppArmor)"); color: w.fg; font.pixelSize: 14; font.family: "Inter"; width: parent.width - 190; elide: Text.ElideRight }
                        Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                            label: { sec.rev; return backend.apparmorMode() === "complain" ? qsTr("Включить enforce") : qsTr("Вернуть complain") }
                            onClicked: { sec.busy = true; sec.msg = qsTr("Ожидание пароля администратора…"); backend.setApparmor(backend.apparmorMode() === "complain" ? "enforce" : "complain") } } }
                    Item { width: parent.width; height: 56
                        Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Неизменяемая система"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        Row { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                            Btn { label: { sec.rev; return (backend.rev, backend.immutableState()) === "off" ? qsTr("Включить") : qsTr("Выключить") }
                                onClicked: { sec.busy = true; sec.msg = qsTr("Ожидание пароля администратора…"); backend.setImmutable(backend.immutableState() === "off") } }
                            Btn { label: qsTr("Обновить систему"); onClicked: { sec.busy = true; sec.msg = qsTr("Обновление… это может занять время"); backend.immutableUpdate() } } } } }
                Text { text: qsTr("Неизменяемая система: корень защищён от записи, изменения живут только в памяти и пропадают после перезагрузки. Обновления ставит кнопка «Обновить систему». Включается только если /home лежит на отдельном разделе.")
                       color: w.sub; font.pixelSize: 12; font.family: "Inter"; wrapMode: Text.Wrap; width: parent.width }
                Text { text: sec.msg; visible: sec.msg !== ""; color: sec.busy ? w.sub : w.fg; font.pixelSize: 13; font.family: "Inter"; wrapMode: Text.Wrap; width: parent.width } } }
            Loader { visible: active; asynchronous: true; active: w.cur === "update"; width: parent.width; sourceComponent: Column { spacing: 16; width: parent.width
                Card { Row2 { title: qsTr("Обновления"); value: (backend.rev, backend.updates()) } }
                Btn { label: qsTr("Обновить сейчас"); onClicked: backend.installUpdates() } } }
            Loader { visible: active; asynchronous: true; active: w.cur === "about"; width: parent.width; sourceComponent: Column { spacing: 16; width: parent.width
                Card { Repeater { model: w.panes.filter(function(x) { return x.up === "about" })
                    Item { width: parent ? parent.width : 0; height: 50
                        Rectangle { anchors.fill: parent; radius: 14; color: sm.containsMouse ? (w.dark ? "#14ffffff" : "#0a000000") : "transparent" }
                        Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; radius: 8; color: modelData.c; Icon { anchors.centerIn: parent; sz: 18; n: modelData.ic } }
                        Text { x: 54; anchors.verticalCenter: parent.verticalCenter; text: modelData.n; color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        Icon { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; n: "fwd"; sz: 13; c: w.sub }
                        Rectangle { visible: index < 4; x: 54; width: parent.width - 54; height: 1; y: parent.height - 1; color: w.line }
                        MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; onClicked: w.cur = modelData.k } } } }
                Card { Repeater { model: backend.about(); Row2 { title: modelData.k; value: modelData.v } } } } }
                }
            }
        }
    }

    Rectangle { id: side; x: 8; y: 8; width: w.sideW; height: parent.height - 16; radius: 18
        color: "transparent"
        LiquidGlass { visible: false; anchors.fill: parent; radius: 18; backdrop: wall; backdropRect: Qt.rect(w.x + side.x, w.y + side.y, side.width, side.height)
            strength: 16; bevel: 22; blurPx: 5; specular: 0.9; saturation: 1.25; tint: w.dark ? "#30202026" : "#38ffffff"; dark: w.dark }
        Item { width: parent.width; height: 42; DragHandler { target: null; onActiveChanged: if (active) w.startSystemMove() } }
        Row { x: 16; y: 16; spacing: 8; id: lights; property bool hov: false
            HoverHandler { onHoveredChanged: lights.hov = hovered }
            Repeater { model: [{c: "#ff5f57", g: "\u00d7"}, {c: "#febc2e", g: "\u2212"}, {c: "#28c840", g: "+"}]
                Rectangle { width: 14; height: 14; radius: 7; color: modelData.c; border.width: 1; border.color: "#26000000"
                    Text { visible: lights.hov; anchors.centerIn: parent; text: modelData.g; font.pixelSize: 11; font.bold: true; color: "#8c000000" }
                    MouseArea { anchors.fill: parent; onClicked: index === 0 ? w.close() : index === 1 ? w.showMinimized() : (w.visibility === Window.Maximized ? w.showNormal() : w.showMaximized()) } } } }
        Rectangle { x: 10; y: 44; width: parent.width - 20; height: 32; radius: 16; color: w.dark ? "#26ffffff" : "#14000000"
            TextInput { x: 34; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 46; color: w.fg; font.pixelSize: 13; font.family: "Inter"; clip: true; selectByMouse: true
                onTextChanged: w.q = text.toLowerCase()
                Text { visible: !parent.text; text: qsTr("Поиск"); color: w.sub; font: parent.font } }
            Icon { x: 11; anchors.verticalCenter: parent.verticalCenter; n: "search"; sz: 15; c: w.sub } }
        Flickable { x: 8; y: 88; width: parent.width - 16; height: parent.height - 96; contentHeight: sideCol.height + 16; clip: true; boundsBehavior: Flickable.StopAtBounds
            Column { id: sideCol; width: parent.width; spacing: 2
                Repeater { model: w.panes
                    Item { width: sideCol.width; height: modelData.sep ? (w.q === "" ? 12 : 0) : (w.q === "" ? modelData.up === undefined : modelData.n.toLowerCase().indexOf(w.q) >= 0) ? 32 : 0; visible: height > 0; clip: true
                        Rectangle { visible: !modelData.sep; anchors.fill: parent; radius: 10
                            color: w.cur === modelData.k || w.curUp === modelData.k ? w.selBg : (ma.containsMouse ? (w.dark ? "#20ffffff" : "#12000000") : "transparent"); Behavior on color { ColorAnimation { duration: 140 } }
                            Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 6; border.width: 1; border.color: "#3a000000"
                                gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(modelData.c || "gray", 1.3) } GradientStop { position: 1; color: modelData.c || "gray" } }
                                Rectangle { x: 3; y: 1; width: parent.width - 6; height: 1; radius: 0.5; color: "#78ffffff" }
                                Icon { anchors.centerIn: parent; sz: 15; n: modelData.ic || "" } }
                            Text { x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 46; elide: Text.ElideRight; text: modelData.n || ""
                                color: w.fg; font.pixelSize: 13; font.family: "Inter"; font.weight: w.cur === modelData.k ? Font.DemiBold : Font.Normal }
                            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: w.cur = modelData.k } } } } } }
    }

    Item { id: toolbar; x: w.sideW + 16; y: 8; width: parent.width - x - 8; height: w.tbH - 4; z: 5
        DragHandler { target: null; onActiveChanged: if (active) w.startSystemMove() }
        TapHandler { acceptedButtons: Qt.LeftButton; gesturePolicy: TapHandler.ReleaseWithinBounds; onDoubleTapped: w.visibility === Window.Maximized ? w.showNormal() : w.showMaximized() }
        Rectangle { visible: w.curUp !== ""; x: 14; y: 9; width: 34; height: 34; radius: 17; color: bk.containsMouse ? (w.dark ? "#3dffffff" : "#1f000000") : (w.dark ? "#26ffffff" : "#12000000"); Behavior on color { ColorAnimation { duration: 120 } } Goo { press: 0.88 }
            Icon { anchors.centerIn: parent; n: "back"; sz: 15; c: w.fg } MouseArea { id: bk; anchors.fill: parent; hoverEnabled: true; onClicked: w.cur = w.curUp } }
        Text { x: w.curUp !== "" ? 60 : w.pad; y: 9; width: parent.width - x - 20; height: 34; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; text: w.curName; opacity: w.titleA; color: w.fg; font.pixelSize: 19; font.weight: Font.Bold; font.family: "Inter" }
    }

    Item { id: ws; anchors.fill: parent; z: 85; visible: k > 0.004; readonly property bool open: w.wallSel !== null; property var m: ({name: "", path: "", live: "", own: false}); onOpenChanged: if (open) m = w.wallSel
        property real k: open ? 1 : 0; Behavior on k { NumberAnimation { duration: ws.open ? 240 : 170; easing.type: Easing.OutCubic } }
        function put(where) { if (where !== "lock") { w.deskWall = m.path; w.wallOverride = m.path } backend.applyWall(m.path, m.live, where); w.wallSel = null }
        Rectangle { anchors.fill: parent; radius: w.rad; color: "#000000"; opacity: 0.45 * ws.k; MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: w.wallSel = null; onWheel: (e) => e.accepted = true } }
        Rectangle { id: wsb; anchors.centerIn: parent; width: Math.min(660, parent.width - 48); height: wsc.height + 40; radius: 26; opacity: ws.k; scale: 0.94 + 0.06 * ws.k; color: w.dark ? "#2a2a30" : "#fafafc"; border.width: 1; border.color: w.hair
            MouseArea { anchors.fill: parent }
            Column { id: wsc; x: 20; y: 20; width: parent.width - 40; spacing: 14
                Item { clip: true; width: parent.width; height: Math.round(Math.min(width * 9 / 16, ws.height - 230))
                    Item { id: wsv; anchors.fill: parent
                        Image { anchors.fill: parent; source: ws.m.path === "" ? "" : "file://" + ws.m.path.split("/").map(encodeURIComponent).join("/"); sourceSize.width: 1280; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                        Loader { anchors.fill: parent; active: ws.visible && ws.m.live !== ""; source: "../lockscreen/LockVideo.qml"; onLoaded: item.src = Qt.binding(() => "file://" + ws.m.live.split("/").map(encodeURIComponent).join("/")) } }
                    Corners { r: 16; back: wsb.color }
                    Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12; width: 32; height: 32; radius: 16; color: "#99000000"; Goo {} Text { anchors.centerIn: parent; text: "\u00d7"; color: "white"; font.pixelSize: 19 } MouseArea { anchors.fill: parent; onClicked: w.wallSel = null } } }
                Item { width: parent.width; height: 24
                    Text { width: parent.width - 110; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideMiddle; text: ws.m.name; color: w.fg; font.pixelSize: 17; font.weight: Font.DemiBold; font.family: "Inter" }
                    Text { visible: ws.m.own === true; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Удалить"); color: "#ff453a"; font.pixelSize: 14; font.family: "Inter"; MouseArea { anchors.fill: parent; anchors.margins: -10; onClicked: { backend.removeWall(ws.m.path, ws.m.live); w.wallSel = null } } } }
                Row { id: wsr; width: parent.width; spacing: 10
                    Repeater { model: [{k: "desktop", n: qsTr("Рабочий стол")}, {k: "lock", n: qsTr("Экран блокировки")}, {k: "both", n: qsTr("Оба экрана")}]
                        Rectangle { width: (wsr.width - 20) / 3; height: 44; radius: 22; color: modelData.k === "both" ? "#0a6cff" : (w.dark ? "#33ffffff" : "#17000000"); Goo {}
                            Text { anchors.centerIn: parent; width: parent.width - 16; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: modelData.n; color: modelData.k === "both" ? "white" : w.fg; font.pixelSize: 14; font.weight: Font.DemiBold; font.family: "Inter" }
                            MouseArea { anchors.fill: parent; onClicked: ws.put(modelData.k) } } } } } } }

    property string btKind: ""
    property string btName: ""
    property string btCode: ""
    Connections { target: backend
        function onBtPrompt(kind, name, code) { w.btKind = kind; w.btName = name; w.btCode = code; btIn.text = "" ; if (kind === "pin" || kind === "passkey") btIn.forceActiveFocus() }
        function onBtPromptClose() { w.btKind = "" } }
    Rectangle { anchors.fill: parent; z: 100; visible: w.btKind !== ""; radius: w.maxed ? 0 : 22; color: "#59000000"
        MouseArea { anchors.fill: parent }
        Rectangle { anchors.centerIn: parent; width: 360; height: dlgCol.height + 40; radius: 20; color: w.dark ? "#f02a2a30" : "#f8fbfbfd"; border.width: 1; border.color: w.hair
            Column { id: dlgCol; x: 20; y: 20; width: parent.width - 40; spacing: 12
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: w.fg; font.pixelSize: 16; font.weight: Font.Bold; font.family: "Inter"
                    text: w.btKind === "confirm" ? qsTr("Сопряжение с «") + w.btName + "»" : (w.btKind === "display" ? qsTr("Введите код на устройстве") : qsTr("Сопряжение с «") + w.btName + "»") }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: w.sub; font.pixelSize: 13; font.family: "Inter"
                    text: w.btKind === "pin" ? qsTr("Введите PIN-код устройства (обычно 0000 или 1234; у некоторых — код из инструкции).")
                        : w.btKind === "passkey" ? qsTr("Введите код доступа, который показывает устройство.")
                        : w.btKind === "confirm" ? qsTr("Совпадает ли этот код с тем, что показано на устройстве?")
                        : qsTr("Наберите этот код на клавиатуре «") + w.btName + qsTr("» и нажмите Enter.") }
                Text { visible: w.btKind === "confirm" || w.btKind === "display"; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: w.btCode; color: w.fg
                    font.pixelSize: 34; font.weight: Font.Bold; font.family: "Inter"; font.letterSpacing: 4 }
                Rectangle { visible: w.btKind === "pin" || w.btKind === "passkey"; width: parent.width; height: 40; radius: 10; color: w.paneBg; border.width: 1; border.color: btIn.activeFocus ? "#0a6cff" : w.line
                    TextInput { id: btIn; anchors.fill: parent; anchors.margins: 10; verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignHCenter; color: w.fg; font.pixelSize: 18; font.family: "Inter"; clip: true
                        maximumLength: 16; inputMethodHints: Qt.ImhDigitsOnly | Qt.ImhNoPredictiveText
                        onAccepted: if (text.length > 0) { backend.btAnswer(text); w.btKind = "" } } }
                Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
                    Btn { visible: w.btKind === "pin" || w.btKind === "passkey"; label: qsTr("Готово"); onClicked: if (btIn.text.length > 0) { backend.btAnswer(btIn.text); w.btKind = "" } }
                    Btn { visible: w.btKind === "confirm"; label: qsTr("Совпадает"); onClicked: { backend.btAnswer("yes"); w.btKind = "" } }
                    Btn { label: w.btKind === "confirm" ? qsTr("Не совпадает") : qsTr("Отмена"); onClicked: { backend.btAnswer(w.btKind === "confirm" ? "no" : ""); w.btKind = "" } } } } } }

    component Corners: Rectangle { property real r: 14; property color back: w.paneBg; anchors.fill: parent; anchors.margins: -12; radius: r + 12; color: "transparent"; border.width: 12; border.color: back }
    component Edge: MouseArea { property int edges; hoverEnabled: true
        cursorShape: (edges === Qt.LeftEdge || edges === Qt.RightEdge) ? Qt.SizeHorCursor : (edges === Qt.TopEdge || edges === Qt.BottomEdge) ? Qt.SizeVerCursor
            : (edges === (Qt.LeftEdge | Qt.TopEdge) || edges === (Qt.RightEdge | Qt.BottomEdge)) ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
        onPressed: w.startSystemResize(edges) }
    Item { id: wifiDlg; anchors.fill: parent; z: 80; visible: k > 0.004
        property string ssid: ""; property bool hiddenNet: false; property bool open: false; property bool busy: false; property string err: ""
        property real k: open ? 1 : 0; Behavior on k { NumberAnimation { duration: wifiDlg.open ? 240 : 170; easing.type: Easing.OutCubic } }
        function ask(name, hid) { ssid = name; hiddenNet = hid; err = ""; busy = false; wfName.text = ""; wfPw.text = ""; wfPw.echoMode = TextInput.Password; open = true; if (hid) wfName.forceActiveFocus(); else wfPw.forceActiveFocus() }
        function go() {
            if (busy || (hiddenNet ? wfName.text.trim() === "" : wfPw.text === "")) return
            busy = true; err = ""; if (hiddenNet) backend.wifiConnectHidden(wfName.text, wfPw.text); else backend.wifiConnect(ssid, wfPw.text) }
        Connections { target: backend; function onWifiResult(r) { if (!wifiDlg.open || !wifiDlg.busy) return; wifiDlg.busy = false
            if (r === "ok") wifiDlg.open = false; else { wifiDlg.err = r; shakeW.restart(); wfPw.selectAll(); wfPw.forceActiveFocus() } } }
        Rectangle { anchors.fill: parent; radius: 18; color: "#000000"; opacity: 0.34 * wifiDlg.k; MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: if (!wifiDlg.busy) wifiDlg.open = false } }
        Rectangle { id: wfCard; width: 380; height: wfCol.height + 44; radius: 24; anchors.centerIn: parent; anchors.horizontalCenterOffset: sx
            property real sx: 0; opacity: wifiDlg.k; scale: 0.9 + 0.1 * wifiDlg.k
            color: w.dark ? "#f52a2a30" : "#fafafafc"; border.width: 1; border.color: w.dark ? "#33ffffff" : "#1a000000"
            SequentialAnimation { id: shakeW; NumberAnimation { target: wfCard; property: "sx"; to: -12; duration: 50 } NumberAnimation { target: wfCard; property: "sx"; to: 11; duration: 80 } NumberAnimation { target: wfCard; property: "sx"; to: -7; duration: 70 } NumberAnimation { target: wfCard; property: "sx"; to: 0; duration: 60 } }
            MouseArea { anchors.fill: parent }
            Column { id: wfCol; x: 24; y: 22; width: parent.width - 48; spacing: 12
                Rectangle { width: 52; height: 52; radius: 26; color: "#0a84ff"; anchors.horizontalCenter: parent.horizontalCenter
                    Image { anchors.centerIn: parent; width: 28; height: 28; sourceSize: Qt.size(56, 56); source: "../control/icons/wifi.svg" } }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: w.fg; font.pixelSize: 16; font.weight: Font.DemiBold; font.family: "Inter"
                       text: wifiDlg.hiddenNet ? qsTr("Подключение к другой сети") : qsTr("Для сети «") + wifiDlg.ssid + qsTr("» нужен пароль") }
                Rectangle { visible: wifiDlg.hiddenNet; width: parent.width; height: 40; radius: 12; color: w.dark ? "#1fffffff" : "#0d000000"; border.width: 1; border.color: wfName.activeFocus ? "#0a84ff" : "transparent"
                    TextInput { id: wfName; anchors.fill: parent; anchors.margins: 11; verticalAlignment: TextInput.AlignVCenter; color: w.fg; font.pixelSize: 14; font.family: "Inter"; clip: true; selectByMouse: true
                        onAccepted: wfPw.forceActiveFocus(); KeyNavigation.tab: wfPw; Keys.onEscapePressed: wifiDlg.open = false
                        Text { visible: !parent.text; text: qsTr("Имя сети"); color: w.sub; font: parent.font } } }
                Rectangle { width: parent.width; height: 40; radius: 12; color: w.dark ? "#1fffffff" : "#0d000000"; border.width: 1; border.color: wfPw.activeFocus ? "#0a84ff" : "transparent"
                    TextInput { id: wfPw; anchors.fill: parent; anchors.margins: 11; anchors.rightMargin: 84; verticalAlignment: TextInput.AlignVCenter; passwordCharacter: "•"; echoMode: TextInput.Password; color: w.fg; font.pixelSize: 14; font.family: "Inter"; clip: true; selectByMouse: true; enabled: !wifiDlg.busy
                        onAccepted: wifiDlg.go(); Keys.onEscapePressed: wifiDlg.open = false
                        Text { visible: !parent.text; text: qsTr("Пароль"); color: w.sub; font: parent.font } }
                    Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: wfPw.echoMode === TextInput.Password ? qsTr("Показать") : qsTr("Скрыть"); color: "#0a84ff"; font.pixelSize: 12; font.family: "Inter"
                        MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: { wfPw.echoMode = wfPw.echoMode === TextInput.Password ? TextInput.Normal : TextInput.Password; wfPw.forceActiveFocus() } } } }
                Text { width: parent.width; visible: text !== ""; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; font.pixelSize: 12; font.family: "Inter"; color: wifiDlg.err !== "" ? "#ff453a" : w.sub; text: wifiDlg.err !== "" ? wifiDlg.err : wifiDlg.busy ? qsTr("Подключение…") : "" }
                Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 10; topPadding: 4
                    Rectangle { Goo {}
                        width: 150; height: 38; radius: 19; color: w.dark ? "#33ffffff" : "#17000000"; Text { anchors.centerIn: parent; text: qsTr("Отмена"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                        MouseArea { anchors.fill: parent; onClicked: wifiDlg.open = false } }
                    Rectangle { Goo {}
                        width: 150; height: 38; radius: 19; color: "#0a84ff"; opacity: wifiDlg.busy || (wifiDlg.hiddenNet ? wfName.text === "" : wfPw.text === "") ? 0.5 : 1; Text { anchors.centerIn: parent; text: qsTr("Подключить"); color: "white"; font.pixelSize: 14; font.weight: Font.Medium; font.family: "Inter" }
                        MouseArea { anchors.fill: parent; onClicked: wifiDlg.go() } } } } } }
    Edge { edges: Qt.LeftEdge; x: 0; y: 10; width: 5; height: parent.height - 20; z: 90 }
    Edge { edges: Qt.RightEdge; x: parent.width - 5; y: 10; width: 5; height: parent.height - 20; z: 90 }
    Edge { edges: Qt.TopEdge; x: 10; y: 0; width: parent.width - 20; height: 5; z: 90 }
    Edge { edges: Qt.BottomEdge; x: 10; y: parent.height - 5; width: parent.width - 20; height: 5; z: 90 }
    Edge { edges: Qt.LeftEdge | Qt.TopEdge; x: 0; y: 0; width: 10; height: 10; z: 91 }
    Edge { edges: Qt.RightEdge | Qt.TopEdge; x: parent.width - 10; y: 0; width: 10; height: 10; z: 91 }
    Edge { edges: Qt.LeftEdge | Qt.BottomEdge; x: 0; y: parent.height - 10; width: 10; height: 10; z: 91 }
    Edge { edges: Qt.RightEdge | Qt.BottomEdge; x: parent.width - 10; y: parent.height - 10; width: 10; height: 10; z: 91 }
}
