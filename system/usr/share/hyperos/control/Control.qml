import QtQuick
import QtQuick.Window
import "../ui"

Window {
    id: w
    color: "transparent"; title: "HyperControl"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    property bool ready: false
    property var d: backend.d
    readonly property color fg: "white"
    readonly property color fg2: "#b8ffffff"
    readonly property color cell: "#1affffff"
    readonly property color rim: "#1fffffff"
    readonly property int c: 70
    readonly property int gap: 12
    readonly property int half: 2 * c + gap
    readonly property int full: 4 * c + 3 * gap
    function at(i) { return i * (c + gap) }
    property string page: ""                   // "" | wifi | sound
    property string last: "wifi"
    onPageChanged: { if (page !== "") last = page; backend.setPage(page) }
    property bool still: true
    property real t: page === "" ? 0 : 1
    property real k: page === "" ? 0 : 1
    Behavior on t { enabled: !w.still; NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
    Behavior on k { enabled: !w.still; SpringAnimation { spring: 4.4; damping: 0.40; epsilon: 0.0008 } }
    readonly property bool paged: t > 0.001 || page !== ""
    readonly property real homeOp: Math.max(0, 1 - t * 2)

    x: 0; y: 0; width: Screen.width; height: Screen.height
    visibility: Window.Hidden
    property bool up: false
    property bool arm: false
    onFrameSwapped: if (arm) { arm = false; still = false; openAnim.restart() }
    function present() {
        up = true; ready = false; still = true; page = ""; closeAnim.stop(); backend.setShown(true); blur.reload()
        panel.scale = 0.7; panel.opacity = 0; visibility = Window.FullScreen; raise(); requestActivate(); keys.forceActiveFocus()
        rdyT.restart(); areaT.restart(); arm = true
    }
    function leave() { if (up && !closeAnim.running) { arm = false; openAnim.stop(); closeAnim.start() } }
    function back() { if (page !== "") { page = ""; keys.forceActiveFocus() } else leave() }
    Connections { target: backend; function onCloseMe() { w.leave() } }
    Timer { id: rdyT; interval: 600; onTriggered: w.ready = true }
    onActiveChanged: if (!active && ready) leave()
    MouseArea { anchors.fill: parent; z: -1; acceptedButtons: Qt.AllButtons; onPressed: w.page !== "" && mouseX > panel.x ? w.back() : w.leave() }
    Item { id: keys; focus: true; Keys.onEscapePressed: w.back() }
    Timer { id: areaT; interval: 1; onTriggered: blur.setArea(panel.x - 30, 0, panel.width + 46, 680, 35, 11) }
    GlassPlates { visible: blur.fx; win: panel.parent; plates: [mWifi, mBt, mNight, mMedia, mFocus, mWin, mShot, mDisp, mSnd, mDark, mCalc, mGear, mLock, sheetBox] }

    component Ico: Image { property string n: ""; property real sz: 20; width: sz; height: sz; source: n === "" ? "" : "icons/" + n + ".svg"; sourceSize: Qt.size(sz * 2, sz * 2); smooth: true; fillMode: Image.PreserveAspectFit }
    component Lab: Text { color: w.fg; font.pixelSize: 13; font.weight: Font.DemiBold; font.family: "Inter"; elide: Text.ElideRight }
    component Sub: Text { color: w.fg2; font.pixelSize: 12; font.family: "Inter"; elide: Text.ElideRight }
    component Mod: Rectangle { color: w.cell; border.width: 1; border.color: w.rim; radius: 22 }
    component Plate: Item { id: pl; property real rad: 35; property rect box: Qt.rect(0, 0, width, height); property bool lit: false; property bool source: false
        readonly property real gx: panel.x + panel.width * (1 - panel.scale) + (x + box.x) * panel.scale; readonly property real gy: panel.y + (y + box.y) * panel.scale
        readonly property real gw: box.width * panel.scale; readonly property real gh: box.height * panel.scale; readonly property real gr: rad * panel.scale
        readonly property real go: panel.opacity * (source && w.paged ? 0 : w.homeOp)
        opacity: w.homeOp; visible: opacity > 0; enabled: w.page === ""
        Rectangle { anchors.fill: parent; radius: Math.min(pl.rad, height / 2); visible: !blur.fx; color: "#e03a3a44"; border.width: 1; border.color: "#40ffffff" } }
    component Round: Plate { id: rd; property bool on: false; property string icon: ""; property real isz: 28; property string tip: ""; signal clicked()
        width: w.c; height: w.c; box: goo.box
        Accessible.role: Accessible.Button; Accessible.name: tip
        Rectangle { anchors.fill: parent; radius: width / 2; color: "white"; opacity: rd.on ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 220 } } }
        Ico { anchors.centerIn: parent; sz: rd.isz; n: rd.icon + (rd.on ? "-on" : "") }
        Goo { id: goo; press: 0.9; glow: 0.2 }
        MouseArea { anchors.fill: parent; onClicked: rd.clicked() } }
    component Dot: Rectangle { id: dt; property bool on: false; property string icon: ""; property real isz: width * 0.55; property string tip: ""; signal clicked()
        width: 39; height: width; radius: width / 2; color: on ? "white" : "#38ffffff"; Behavior on color { ColorAnimation { duration: 220 } }
        Accessible.role: Accessible.Button; Accessible.name: tip
        Goo { press: 0.88 }
        Ico { anchors.centerIn: parent; sz: dt.isz; n: dt.icon + (dt.on ? "-on" : "") }
        MouseArea { anchors.fill: parent; onClicked: dt.clicked() } }
    component Capsule: Plate { id: cp; property bool on: false; property string icon: ""; property string label: ""; property string sub: ""; signal toggled(); signal opened()
        width: w.half; height: w.c
        MouseArea { id: cma; anchors.fill: parent; onClicked: cp.opened() }
        Rectangle { anchors.fill: parent; radius: height / 2; color: "white"; opacity: cma.pressed ? 0.12 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
        Dot { x: 15; anchors.verticalCenter: parent.verticalCenter; on: cp.on; icon: cp.icon; tip: cp.label; onClicked: cp.toggled() }
        Column { x: 62; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 8; spacing: 2
            Lab { text: cp.label; width: parent.width; wrapMode: cp.sub === "" ? Text.WordWrap : Text.NoWrap; maximumLineCount: 2; font.pixelSize: cp.sub === "" ? 12 : 13; lineHeight: 0.95 }
            Sub { text: cp.sub; width: parent.width; visible: text !== "" } } }
    component LevelBody: Item { id: lb; property string title; property real value: 0; property string key; property string lo; property string hi; property bool more: false; signal opened()
        Lab { x: 18; y: 13; text: lb.title }
        Ico { x: 16; y: 39; sz: 16; n: lb.lo }
        GlassSlider { x: 39; y: 32; width: parent.width - x - (lb.more ? 79 : 45); height: 30; thumb: false; th: 8; dark: true; rail: "#40ffffff"; accent: "#f2ffffff"; v: lb.value; calm: !w.ready
            onMoved: (x) => backend.setLevel(lb.key, x) }
        Ico { anchors.right: parent.right; anchors.rightMargin: lb.more ? 49 : 15; y: 37; sz: 20; n: lb.hi }
        Dot { visible: lb.more; anchors.right: parent.right; anchors.rightMargin: 14; y: 33; width: 28; isz: 18; icon: "output"; tip: qsTr("Куда выводить звук"); onClicked: lb.opened() } }
    component Toggle: GlassSwitch { auto: false; dark: true }

    Item {
        id: panel
        width: w.full; height: w.at(6) - w.gap; x: w.width - width - 16; y: Math.max(6, 38 - w.y)
        transformOrigin: Item.TopRight
        scale: 0.7; opacity: 0
        layer.enabled: openAnim.running || closeAnim.running || w.arm; layer.smooth: true
        ParallelAnimation { id: openAnim
            NumberAnimation { target: panel; property: "scale"; to: 1; duration: 440; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
            NumberAnimation { target: panel; property: "opacity"; to: 1; duration: 180 } }
        SequentialAnimation { id: closeAnim
            ParallelAnimation {
                NumberAnimation { target: panel; property: "scale"; to: 0.78; duration: 190; easing.type: Easing.InQuad }
                NumberAnimation { target: panel; property: "opacity"; to: 0; duration: 190 } }
            ScriptAction { script: { w.up = false; w.still = true; w.page = ""; w.visibility = Window.Hidden; backend.setShown(false) } } }

        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: w.page !== "" ? w.back() : keys.forceActiveFocus() }
        Capsule { id: mWifi; source: w.last === "wifi"; on: w.d.wifi; icon: w.d.wifi ? "wifi" : "wifi-off"; label: "Wi-Fi"; sub: w.d.ssid || (w.d.wifi ? qsTr("Нет сети") : qsTr("Выкл.")); onToggled: backend.toggle("wifi"); onOpened: w.page = "wifi" }
        Round { id: mBt; y: w.at(1); on: w.d.bt; icon: "bluetooth"; tip: "Bluetooth"; onClicked: backend.toggle("bt") }
        Round { id: mNight; x: w.at(1); y: w.at(1); on: w.d.night === true; icon: "night"; tip: qsTr("Ночной свет"); onClicked: backend.toggle("night") }
        Plate { id: mMedia; x: w.at(2); width: w.half; height: w.half; rad: 30
            Rectangle { x: 15; y: 14; width: 46; height: 46; radius: 10; color: "#33ffffff"; clip: true
                Ico { anchors.centerIn: parent; sz: 26; n: "music"; opacity: 0.8; visible: art.status !== Image.Ready }
                Image { id: art; anchors.fill: parent; source: w.d.art || ""; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(92, 92) } }
            Lab { x: 15; y: 70; width: parent.width - 26; text: w.d.title || qsTr("Не играет") }
            Sub { x: 15; y: 88; width: parent.width - 26; text: w.d.artist || "" }
            Row { anchors.horizontalCenter: parent.horizontalCenter; y: 107; spacing: 6
                Repeater { model: [{a: "previous", i: "prev"}, {a: "play-pause", i: w.d.playing ? "pause" : "play"}, {a: "next", i: "next"}]
                    Rectangle { width: 38; height: 34; radius: 17; color: "transparent"; Goo { press: 0.84; glow: 0.2 }
                        Ico { anchors.centerIn: parent; sz: 23; n: modelData.i }
                        MouseArea { anchors.fill: parent; onClicked: backend.media(modelData.a) } } } } }
        Capsule { id: mFocus; y: w.at(2); on: w.d.focus; icon: "dnd"; label: qsTr("Не беспокоить"); onToggled: backend.toggle("focus"); onOpened: backend.toggle("focus") }
        Round { id: mWin; x: w.at(2); y: w.at(2); icon: "windows"; isz: 32; tip: qsTr("Обзор окон"); onClicked: backend.open("windows") }
        Round { id: mShot; x: w.at(3); y: w.at(2); icon: "screenshot"; isz: 31; tip: qsTr("Снимок экрана"); onClicked: backend.open("shot") }
        Plate { id: mDisp; y: w.at(3); width: w.full; height: w.c; rad: 26
            LevelBody { anchors.fill: parent; title: qsTr("Дисплей"); key: "bright"; lo: "sun-low"; hi: "sun"; value: w.d.bright } }
        Plate { id: mSnd; y: w.at(4); width: w.full; height: w.c; rad: 26; source: w.last === "sound"
            LevelBody { anchors.fill: parent; title: qsTr("Звук"); key: "vol"; lo: w.d.vol > 0.001 ? "speaker-low" : "speaker-mute"; hi: "speaker"; value: w.d.vol; more: true; onOpened: w.page = "sound" } }
        Round { id: mDark; y: w.at(5); on: w.d.dark; icon: "half"; tip: qsTr("Тёмная тема"); onClicked: backend.toggle("dark") }
        Round { id: mCalc; x: w.at(1); y: w.at(5); icon: "calc"; tip: qsTr("Калькулятор"); onClicked: backend.open("calc") }
        Round { id: mGear; x: w.at(2); y: w.at(5); icon: "gear"; isz: 30; tip: qsTr("Настройки"); onClicked: backend.open("settings") }
        Round { id: mLock; x: w.at(3); y: w.at(5); icon: "lock"; isz: 27; tip: qsTr("Заблокировать экран"); onClicked: backend.open("lock") }

        Item { id: sheetBox; visible: w.paged; clip: true
            readonly property Item from: w.last === "wifi" ? mWifi : mSnd
            property real sh: sheet.height + 28; Behavior on sh { enabled: w.page !== "" && w.t > 0.99; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            x: from.x * (1 - w.k); y: from.y * (1 - w.k); width: from.width + (w.full - from.width) * w.k; height: Math.max(40, from.height + (sh - from.height) * w.k)
            readonly property real gx: panel.x + panel.width * (1 - panel.scale) + x * panel.scale; readonly property real gy: panel.y + y * panel.scale
            readonly property real gw: width * panel.scale; readonly property real gh: height * panel.scale; readonly property real gr: 32 * panel.scale; readonly property real go: w.paged ? panel.opacity : 0
            Rectangle { anchors.fill: parent; radius: 32; visible: !blur.fx; color: "#f03a3a44"; border.width: 1; border.color: "#40ffffff" }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: keys.forceActiveFocus() }
            Column { id: sheet; x: 14; y: 14; width: w.full - 28; spacing: 10; enabled: w.page !== ""
                opacity: Math.max(0, w.t * 1.5 - 0.5)
                Item { width: parent.width; height: 34
                    Dot { width: 34; isz: 18; icon: "back"; tip: qsTr("Назад"); onClicked: w.back() }
                    Lab { x: 46; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; text: w.last === "wifi" ? "Wi-Fi" : qsTr("Звук") }
                    Toggle { visible: w.last === "wifi"; anchors.right: parent.right; anchors.rightMargin: 2; anchors.verticalCenter: parent.verticalCenter; on: w.d.wifi; onToggled: backend.toggle("wifi") } }
                // Wi-Fi
                Mod { id: wf; visible: w.last === "wifi"; width: parent.width; height: nets.count > 0 ? Math.min(nets.contentHeight, 330) + 12 : 84; clip: true
                    Behavior on height { enabled: w.page === "wifi" && w.t > 0.99; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    property string sel: ""; property string busy: ""; property string err: ""
                    property var shown: []; readonly property bool hold: sel !== "" || busy !== ""; function sync() { if (!hold) shown = backend.nets } onHoldChanged: sync(); Component.onCompleted: sync()
                    Connections { target: backend; function onNetsChanged() { wf.sync() } }
                    Connections { target: w; function onPageChanged() { wf.sel = ""; wf.err = ""; wf.sync() } }
                    Connections { target: backend; function onWifiDone(ssid, e) { if (wf.busy !== ssid) return; wf.busy = ""; wf.err = e; if (e === "") { wf.sel = ""; keys.forceActiveFocus() } else wf.sel = ssid } }
                    function join(ssid, pw) { if (busy !== "") return; err = ""; busy = ssid; backend.wifiConnect(ssid, pw) }
                    Sub { anchors.centerIn: parent; width: parent.width - 40; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; elide: Text.ElideNone; font.pixelSize: 12; visible: nets.count === 0
                          text: backend.netMsg !== "" ? backend.netMsg : w.d.wifi ? qsTr("Ищу сети…") : qsTr("Wi-Fi выключен") }
                    ListView { id: nets; anchors.fill: parent; anchors.margins: 6; model: wf.shown; clip: true; boundsBehavior: Flickable.DragOverBounds; interactive: contentHeight > height
                        delegate: Item { id: nt; width: nets.width; height: 44 + (open ? 50 + (wf.err !== "" ? 18 : 0) : 0); clip: true
                            readonly property bool open: wf.sel === modelData.ssid
                            onOpenChanged: if (open) { pw.text = ""; pw.forceActiveFocus() }
                            Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                            Rectangle { width: parent.width; height: 44; radius: 20; color: w.fg; opacity: nma.pressed ? 0.12 : nma.containsMouse ? 0.06 : 0; Behavior on opacity { NumberAnimation { duration: 120 } } }
                            Rectangle { x: 8; y: 7; width: 30; height: 30; radius: 15; color: modelData.use ? "white" : "#26ffffff"
                                Ico { anchors.centerIn: parent; sz: 17; n: "wifi" + (modelData.use ? "-on" : ""); opacity: 0.45 + 0.55 * Math.min(1, modelData.sig / 70) } }
                            Lab { x: 48; y: 0; height: 44; verticalAlignment: Text.AlignVCenter; width: parent.width - 48 - 66; text: modelData.ssid; font.weight: modelData.use ? Font.DemiBold : Font.Medium }
                            Ico { visible: modelData.sec && wf.busy !== modelData.ssid; anchors.right: parent.right; anchors.rightMargin: modelData.use ? 34 : 12; y: 15; sz: 14; n: "lock"; opacity: 0.6 }
                            Ico { visible: modelData.use; anchors.right: parent.right; anchors.rightMargin: 10; y: 13; sz: 18; n: "check" }
                            Item { visible: wf.busy === modelData.ssid; anchors.right: parent.right; anchors.rightMargin: 11; y: 13; width: 18; height: 18
                                Repeater { model: 8; Rectangle { width: 2.4; height: 5; radius: 1.2; color: w.fg; x: 7.8; y: 0; opacity: 0.2 + 0.1 * index; transform: Rotation { origin.x: 1.2; origin.y: 9; angle: index * 45 } } }
                                RotationAnimation on rotation { from: 0; to: 360; duration: 900; loops: Animation.Infinite; running: wf.busy === modelData.ssid && w.up } }
                            MouseArea { id: nma; width: parent.width; height: 44; hoverEnabled: true
                                onClicked: { wf.err = ""
                                    if (modelData.use) backend.wifiDisconnect()
                                    else if (!modelData.sec || modelData.saved) wf.join(modelData.ssid, "")
                                    else wf.sel = nt.open ? "" : modelData.ssid } }
                            Item { x: 8; y: 46; width: parent.width - 16; height: 38; opacity: nt.open ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: 200 } }
                                Rectangle { width: parent.width - 46; height: 36; radius: 18; color: "#40000000"; border.width: 1; border.color: wf.err !== "" ? "#ff453a" : pw.activeFocus ? "#0a84ff" : w.rim
                                    TextInput { id: pw; anchors.fill: parent; anchors.leftMargin: 15; anchors.rightMargin: 36; verticalAlignment: TextInput.AlignVCenter; passwordCharacter: "•"; echoMode: eye.on ? TextInput.Normal : TextInput.Password; color: w.fg; selectionColor: "#0a84ff"; font.pixelSize: 13; font.family: "Inter"; clip: true; selectByMouse: true
                                        enabled: nt.open && wf.busy === ""; onTextEdited: wf.err = ""; onAccepted: if (text !== "") wf.join(modelData.ssid, text); Keys.onEscapePressed: { wf.sel = ""; keys.forceActiveFocus() }
                                        Text { anchors.verticalCenter: parent.verticalCenter; visible: pw.text === ""; text: qsTr("Пароль"); color: w.fg2; font: pw.font } }
                                    Ico { id: eye; property bool on: false; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; sz: 17; n: "eye"; opacity: on ? 1 : 0.5
                                        MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: eye.on = !eye.on } } }
                                Rectangle { anchors.right: parent.right; width: 36; height: 36; radius: 18; color: "#0a84ff"; opacity: pw.text === "" || wf.busy !== "" ? 0.45 : 1; Goo {}
                                    Ico { anchors.centerIn: parent; sz: 18; n: "go" }
                                    MouseArea { anchors.fill: parent; onClicked: if (pw.text !== "") wf.join(modelData.ssid, pw.text) } }
                                Text { x: 14; y: 40; text: wf.err; color: "#ffc4bf"; font.weight: Font.DemiBold; font.pixelSize: 11; font.family: "Inter" } } } } }
                Repeater { model: w.last === "sound" ? [{k: "out", n: qsTr("Вывод")}, {k: "in", n: qsTr("Микрофон")}] : []
                    Mod { id: au; width: sheet.width; height: acol.height + 12; readonly property string kind: modelData.k; readonly property var items: kind === "out" ? backend.outs : backend.ins
                        Column { id: acol; x: 6; y: 6; width: parent.width - 12
                            Sub { x: 12; height: 26; verticalAlignment: Text.AlignVCenter; text: modelData.n; font.weight: Font.DemiBold }
                            Sub { visible: au.items.length === 0; x: 12; height: 34; verticalAlignment: Text.AlignVCenter; font.pixelSize: 12; text: au.kind === "out" ? qsTr("Устройств вывода нет") : qsTr("Микрофонов нет") }
                            Repeater { model: au.items
                                Item { width: acol.width; height: 44
                                    Rectangle { anchors.fill: parent; radius: 20; color: w.fg; opacity: ama.pressed ? 0.12 : ama.containsMouse ? 0.06 : 0; Behavior on opacity { NumberAnimation { duration: 120 } } }
                                    Rectangle { x: 8; y: 7; width: 30; height: 30; radius: 15; color: modelData.on ? "white" : "#26ffffff"; Behavior on color { ColorAnimation { duration: 200 } }
                                        Ico { anchors.centerIn: parent; sz: 17; n: modelData.icon + (modelData.on ? "-on" : "") } }
                                    Lab { x: 48; height: 44; verticalAlignment: Text.AlignVCenter; width: parent.width - 48 - 36; text: modelData.name; font.weight: modelData.on ? Font.DemiBold : Font.Medium }
                                    Ico { visible: modelData.on; anchors.right: parent.right; anchors.rightMargin: 10; y: 13; sz: 18; n: "check" }
                                    MouseArea { id: ama; anchors.fill: parent; hoverEnabled: true; onClicked: backend.setAudio(au.kind, modelData.id) } } } } } }
                Mod { visible: w.last === "sound"; width: parent.width; height: w.c
                    LevelBody { anchors.fill: parent; title: qsTr("Громкость"); key: "vol"; lo: w.d.vol > 0.001 ? "speaker-low" : "speaker-mute"; hi: "speaker"; value: w.d.vol } }
                Item { width: parent.width; height: 24
                    Text { anchors.centerIn: parent; text: w.last === "wifi" ? qsTr("Настройки Wi-Fi…") : qsTr("Настройки звука…"); color: w.fg; opacity: stma.pressed ? 0.5 : 0.85; font.pixelSize: 12; font.family: "Inter" }
                    MouseArea { id: stma; anchors.fill: parent; onClicked: backend.open(w.last) } } } }
    }
}
