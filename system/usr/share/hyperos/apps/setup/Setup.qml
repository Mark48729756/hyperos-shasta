import QtQuick
import QtQuick.Window
import "../../ui"
import "../../ui/Icons.js" as Icons
import "Text.js" as Tx

Window {
    id: w
    visible: true; visibility: Window.FullScreen; color: "black"; title: "HyperOS"; flags: Qt.Window | Qt.FramelessWindowHint
    property string lang: app.sysLang; function t(k) { return Tx.get(lang, k) }
    readonly property color fg: "#1d1d1f"; readonly property color sub: "#5c5c63"; readonly property color blue: "#0a7aff"
    property string full: ""; property string user: ""; property bool userEdited: false; property string pw: ""; property bool nopw: false; property var disk: null; property string tz: "Asia/Almaty"; property bool agreed: false
    readonly property var pages: ["wifi", "terms", "name", "disk", "ready", "run", "end"]
    property int at: -1; property bool ok: true; property string err: ""
    property int pct: 0; property string stage: "PREPARE"; property string detail: ""
    Component.onCompleted: app.hello(lang)
    Connections { target: app
        function onBegin(x, y, bw, bh) { w.go(0, bw > 0 ? Qt.rect(x, y, bw, bh) : Qt.rect(w.width / 2 - 110, w.height * 0.8, 220, 48), true) }
        function onProgress(p, s, d) { if (s !== "ERROR") { w.pct = p; w.stage = s; w.detail = d } }
        function onDone(k, e) { w.ok = k; w.err = e; w.pct = k ? 100 : w.pct; w.go(6, cur.btnRect(), true) } }

    Item { id: wall; anchors.fill: parent
        Image { id: wi; anchors.fill: parent; source: "file://" + app.wallpaper; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(w.width, w.height); scale: 1.06; x: (w.at < 0 ? 0 : (w.at - 3) * -7); Behavior on x { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } } } }
    Rectangle { anchors.fill: parent; color: "black"; opacity: w.at >= 0 ? 0.10 : 0; Behavior on opacity { NumberAnimation { duration: 700 } } }

    property var cur: a; property var old: b
    function go(i, from, fwd) { var n = cur === a ? b : a; old = cur; cur = n; at = i; n.start(pages[i], from, fwd); if (old.pg !== "") old.leave(fwd); app.watchNet(pages[i] === "wifi"); keys.forceActiveFocus() }
    function next(r) { if (at === 2 && pw !== "" && !nopw && pw.length < 4) return; if (at === 4) { pct = 0; stage = "PREPARE"; go(5, r, true); app.install({disk: disk.path, user: user, full: full, pw: nopw ? "" : pw, tz: tz, lang: lang}); return } go(at + 1, r, true) }
    function prev(r) { if (at > 0 && at < 5) go(at - 1, r, false) }
    Item { id: keys; focus: true; Keys.onPressed: (e) => { if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && w.cur.can && w.at >= 0 && w.at !== 4 && w.at < 5) { w.next(w.cur.btnRect()); e.accepted = true } else if (e.key === Qt.Key_Escape) { w.prev(w.cur.btnRect()); e.accepted = true } } }
    Host { id: a } Host { id: b }

    component Host: Item { id: h; anchors.fill: parent; property string pg: ""; property rect from: Qt.rect(0, 0, 200, 48); property bool fwd: true; property real m: 0; property real c: 0; property real out: 0
        readonly property bool can: ld.item ? ld.item.can : false; visible: pg !== "" && out < 1; z: w.cur === h ? 2 : 1; enabled: w.cur === h
        readonly property real cw: Math.min(w.width - 60, 620); property real ch: Math.min(w.height - 90, ld.item ? ld.item.need : 560)
        Behavior on ch { enabled: h.m > 0.98; NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        function start(p, r, f) { anim.stop(); bye.stop(); from = r; fwd = f; m = 0; c = 0; out = 0; pg = ""; pg = p; anim.start() }
        function leave(f) { bye.start() }
        function btnRect() { var p = main.mapToItem(null, 0, 0); return Qt.rect(p.x, p.y, main.width, main.height) }
        ParallelAnimation { id: anim; NumberAnimation { target: h; property: "m"; from: 0; to: 1; duration: 680; easing.type: Easing.OutBack; easing.overshoot: 0.75 } NumberAnimation { target: h; property: "c"; from: 0; to: 1; duration: 560; easing.type: Easing.Linear } }
        SequentialAnimation { id: bye; NumberAnimation { target: h; property: "out"; from: 0; to: 1; duration: 380; easing.type: Easing.OutCubic } ScriptAction { script: h.pg = "" } }
        Item { id: card; readonly property real k: h.m; x: h.from.x + ((w.width - h.cw) / 2 - h.from.x) * k; y: h.from.y + ((w.height - h.ch) / 2 - h.from.y) * k; width: h.from.width + (h.cw - h.from.width) * k; height: h.from.height + (h.ch - h.from.height) * k
            opacity: 1 - h.out; scale: 1 - 0.08 * h.out
            readonly property real rad: Math.min(height / 2, h.from.height / 2 + (38 - h.from.height / 2) * k)
            Repeater { model: 6; Rectangle { anchors.fill: parent; anchors.margins: -index * 3 - 1; anchors.topMargin: -index * 2; anchors.bottomMargin: -index * 4 - 4; radius: card.rad + index * 3; color: "transparent"; border.width: 3; border.color: Qt.rgba(0, 0, 0, 0.05 - index * 0.007) } }
            LiquidGlass { inApp: true; anchors.fill: parent; radius: card.rad; backdrop: wall; backdropRect: Qt.rect(card.x, card.y, card.width, card.height); strength: 26; bevel: 26; blurPx: 26; specular: 1.0; saturation: 1.35; tint: "#a8ffffff" }
            Rectangle { anchors.fill: parent; radius: card.rad; color: "transparent"; border.width: 1; border.color: "#99ffffff" }
            Rectangle { anchors.fill: parent; radius: card.rad; color: h.fwd ? w.blue : "white"; opacity: Math.max(0, 1 - h.c * 2.2) }
            Item { id: inner; width: h.cw; height: h.ch; x: (card.width - width) / 2; y: (card.height - height) / 2; opacity: Math.max(0, Math.min(1, (h.c - 0.34) / 0.4)); clip: h.m < 0.98
                readonly property real rise: (1 - Math.min(1, Math.max(0, (h.c - 0.3) / 0.7))); readonly property real e: rise * rise * rise
                Rectangle { visible: w.at > 0 && w.at < 5; x: 20; y: 20; width: 38; height: 38; radius: 19; color: "#1f000000"; id: bk; Goo { press: 0.86 } Icon { anchors.centerIn: parent; n: "back"; sz: 17; c: w.fg } MouseArea { anchors.fill: parent; onClicked: { var p = bk.mapToItem(null, 0, 0); w.prev(Qt.rect(p.x, p.y, bk.width, bk.height)) } } }
                Column { id: hd; anchors.horizontalCenter: parent.horizontalCenter; y: 40 + inner.e * 26; width: parent.width - 110; spacing: 9; visible: ld.item !== null && ld.item.title !== ""
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 62; height: 62; radius: 18; color: ld.item ? ld.item.tint : w.blue; scale: 0.6 + 0.4 * (1 - inner.e); Icon { anchors.centerIn: parent; n: ld.item ? ld.item.ic : ""; sz: 34; c: "white" } Rectangle { anchors.fill: parent; radius: 18; color: "transparent"; border.width: 1; border.color: "#40ffffff" } }
                    Text { width: parent.width; topPadding: 6; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: ld.item ? ld.item.title : ""; color: w.fg; font.pixelSize: 27; font.weight: Font.Bold; font.family: "Inter" }
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: ld.item ? ld.item.note : ""; visible: text !== ""; color: w.sub; font.pixelSize: 14; font.family: "Inter"; lineHeight: 1.2 } }
                Loader { id: ld; x: 44; width: parent.width - 88; y: (hd.visible ? hd.height + 62 : 40) + inner.e * 46; sourceComponent: ({wifi: pWifi, terms: pTerms, name: pName, disk: pDisk, ready: pReady, run: pRun, end: pEnd})[h.pg] || null }
                Btn { id: main; visible: ld.item !== null && ld.item.next !== ""; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - height - 34 + inner.e * 30; width: 230; height: 48; big: true; label: ld.item ? ld.item.next : ""; color: ld.item && ld.item.red ? "#ff3b30" : w.blue; dim: !h.can; onClicked: { if (!h.can) return; if (ld.item.act) ld.item.act(); else w.next(h.btnRect()) } } } } }

    component Btn: Rectangle { id: bt; property string label; property bool big: false; property bool dim: false; property color ink: "white"; signal clicked(); width: 150; height: 38; radius: height / 2; color: w.blue; opacity: dim ? 0.4 : 1; Behavior on opacity { NumberAnimation { duration: 200 } } Goo { press: 0.94 }
        Text { anchors.centerIn: parent; text: bt.label; color: bt.ink; font.pixelSize: bt.big ? 16 : 13; font.weight: Font.DemiBold; font.family: "Inter" } MouseArea { anchors.fill: parent; onClicked: bt.clicked() } }
    component Field: Rectangle { id: fd; property alias text: ti.text; property string hint: ""; property bool secret: false; property bool bad: false; signal edited(); signal enter(); height: 46; radius: 15; color: "#b3ffffff"; border.width: ti.activeFocus || bad ? 2 : 1; border.color: bad ? "#ff3b30" : ti.activeFocus ? w.blue : "#1f000000"; function grab() { ti.forceActiveFocus() }
        TextInput { id: ti; anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18; verticalAlignment: TextInput.AlignVCenter; color: w.fg; font.pixelSize: 16; font.family: "Inter"; passwordCharacter: "•"; echoMode: fd.secret ? TextInput.Password : TextInput.Normal; clip: true; selectByMouse: true; selectionColor: w.blue; onTextEdited: fd.edited(); onAccepted: fd.enter()
            Text { anchors.verticalCenter: parent.verticalCenter; visible: ti.text === ""; text: fd.hint; color: "#8a8a90"; font: ti.font } } }
    component Group: Rectangle { color: "#8cffffff"; radius: 22; border.width: 1; border.color: "#59ffffff" }
    component Lb: Text { color: w.fg; font.pixelSize: 14; font.family: "Inter"; elide: Text.ElideRight }
    component Page: Item { property string title; property string note: ""; property string ic; property color tint: w.blue; property string next: w.t("next"); property bool can: true; property real need: 560; property bool red: false; property var act: null; width: parent ? parent.width : 0 }

    // ========== 1. Wi-Fi
    Component { id: pWifi; Page { id: p; title: w.t("wifi"); ic: "globe"; readonly property bool on: app.wired || app.nets.some(n => n.use); note: on ? w.t("wifiOk") : app.noWifi ? w.t("wifiNo") : w.t("wifiNote"); next: on ? w.t("next") : w.t("later"); need: 630
        property string sel: ""; property string busy: ""; property string er: ""
        Connections { target: app; function onWifiDone(s, e) { if (p.busy !== s) return; p.busy = ""; p.er = e ? w.t("wifiBad") : ""; p.sel = e ? s : "" } }
        Group { width: parent.width; height: 270; clip: true
            Column { anchors.centerIn: parent; spacing: 10; visible: app.nets.length === 0; Icon { anchors.horizontalCenter: parent.horizontalCenter; n: app.wired ? "check" : "globe"; sz: 46; c: app.wired ? "#34c759" : "#8a8a90" } Lb { anchors.horizontalCenter: parent.horizontalCenter; text: app.wired ? w.t("cable") : app.noWifi ? w.t("noAdapter") : w.t("search"); color: w.sub } }
            ListView { id: nl; anchors.fill: parent; anchors.margins: 8; clip: true; model: app.nets
                delegate: Item { id: nt; readonly property bool open: p.sel === modelData.ssid; width: nl.width; height: open ? 104 : 48; clip: true; Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } onOpenChanged: if (open) { npw.text = ""; npw.grab() }
                    Rectangle { width: parent.width; height: 48; radius: 16; color: nm.containsMouse ? "#12000000" : "transparent" }
                    Image { x: 14; y: 13; width: 22; height: 22; sourceSize: Qt.size(44, 44); source: "../../control/icons/wifi" + (modelData.use ? "-on" : "-ink") + ".svg"; opacity: 0.4 + 0.6 * Math.min(1, modelData.sig / 70) }
                    Lb { x: 50; height: 48; width: parent.width - 120; verticalAlignment: Text.AlignVCenter; text: modelData.ssid; font.weight: modelData.use ? Font.DemiBold : Font.Medium; font.pixelSize: 15 }
                    Icon { visible: modelData.use; anchors.right: parent.right; anchors.rightMargin: 14; y: 15; n: "check"; sz: 19; c: w.blue }
                    Image { visible: modelData.sec && !modelData.use && p.busy !== modelData.ssid; anchors.right: parent.right; anchors.rightMargin: 16; y: 16; width: 15; height: 15; sourceSize: Qt.size(30, 30); source: "../../control/icons/lock-ink.svg"; opacity: 0.5 }
                    Spin { visible: p.busy === modelData.ssid; anchors.right: parent.right; anchors.rightMargin: 14; y: 14 }
                    MouseArea { id: nm; width: parent.width; height: 48; hoverEnabled: true; onClicked: { if (modelData.use || p.busy !== "") return; p.er = ""; if (!modelData.sec || modelData.saved) { p.busy = modelData.ssid; app.join(modelData.ssid, "") } else p.sel = nt.open ? "" : modelData.ssid } }
                    Field { id: npw; x: 8; y: 52; width: parent.width - 146; height: 42; secret: true; hint: p.er !== "" ? p.er : w.t("pass"); bad: p.er !== ""; onEdited: p.er = ""; onEnter: cn.clicked() }
                    Btn { id: cn; anchors.right: parent.right; anchors.rightMargin: 8; y: 54; width: 122; label: w.t("join"); dim: npw.text === "" || p.busy !== ""; onClicked: if (npw.text !== "" && p.busy === "") { p.busy = modelData.ssid; app.join(modelData.ssid, npw.text) } } } } } } }
    component Spin: Item { width: 20; height: 20; Repeater { model: 8; Rectangle { width: 2.6; height: 5.5; radius: 1.3; color: w.fg; x: 8.7; opacity: 0.15 + 0.1 * index; transform: Rotation { origin.x: 1.3; origin.y: 10; angle: index * 45 } } } RotationAnimation on rotation { from: 0; to: 360; duration: 900; loops: Animation.Infinite; running: visible } }
    Component { id: pTerms; Page { title: w.t("terms"); note: w.t("termsNote"); ic: "list"; tint: "#8e8e93"; next: w.t("agree"); need: 660; act: function() { w.agreed = true; w.next(w.cur.btnRect()) }
        Group { width: parent.width; height: 330; Flickable { anchors.fill: parent; anchors.margins: 20; contentHeight: tt.height; clip: true; Text { id: tt; width: parent.width - 6; wrapMode: Text.Wrap; textFormat: Text.StyledText; text: w.t("termsText"); color: w.fg; font.pixelSize: 14; font.family: "Inter"; lineHeight: 1.3 } } } } }
    Component { id: pName; Page { id: p; title: w.full.trim() !== "" ? w.t("hi") + ", " + w.full.trim().split(" ")[0] + "!" : w.t("name"); note: w.t("nameNote"); ic: "person"; tint: "#ff9500"; can: app.loginOk(w.user) && (w.nopw || w.pw.length >= 4 && w.pw === rep.text); need: w.nopw ? 560 : 640
        Component.onCompleted: { rep.text = w.pw; foc.start() } Timer { id: foc; interval: 620; onTriggered: nm.grab() }
        Column { width: parent.width; spacing: 12
            Field { id: nm; width: parent.width; hint: w.t("yourName"); text: w.full; onEdited: { if (text.length && text[0] !== text[0].toUpperCase()) text = text[0].toUpperCase() + text.slice(1); w.full = text; if (!w.userEdited) w.user = app.login(text) } onEnter: w.nopw ? (p.can && w.next(w.cur.btnRect())) : pf.grab() }
            Row { x: 6; spacing: 6; Lb { text: w.t("login"); color: w.sub; font.pixelSize: 13 } TextInput { width: 220; text: w.user; color: app.loginOk(w.user) || w.user === "" ? w.fg : "#ff3b30"; font.pixelSize: 13; font.weight: Font.DemiBold; font.family: "Inter"; selectByMouse: true; onTextEdited: { w.user = text; w.userEdited = text !== "" } } }
            Column { width: parent.width; spacing: 10; visible: !w.nopw
                Field { id: pf; width: parent.width; secret: true; hint: w.t("passNew"); text: w.pw; bad: w.pw !== "" && w.pw.length < 4; onEdited: w.pw = text; onEnter: rep.grab() }
                Field { id: rep; width: parent.width; secret: true; hint: w.t("passRep"); bad: text !== "" && text !== w.pw.slice(0, text.length); onEnter: if (p.can) w.next(w.cur.btnRect()) } }
            Item { width: parent.width; height: 38; Lb { x: 6; anchors.verticalCenter: parent.verticalCenter; text: w.t("nopass") } GlassSwitch { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; on: w.nopw; onToggled: (v) => w.nopw = v } } } } }
    Component { id: pDisk; Page { title: w.t("disk"); note: w.t("diskNote"); ic: "down"; can: w.disk !== null; need: 610
        Component.onCompleted: { app.loadDisks(); if (w.disk === null && app.disks.length && !app.disks[0].small) w.disk = app.disks[0] }
        Connections { target: app; function onDisksChanged() { var d = w.disk && app.disks.find(x => x.path === w.disk.path); w.disk = d || (app.disks.length && !app.disks[0].small ? app.disks[0] : null) } }
        ListView { id: dl; width: parent.width; height: 232; spacing: 10; clip: true; model: app.disks
            Lb { anchors.centerIn: parent; visible: app.disks.length === 0; text: w.t("noDisk"); color: w.sub }
            delegate: Rectangle { readonly property bool on: w.disk !== null && w.disk.path === modelData.path; width: dl.width; height: 72; radius: 22; color: on ? "#d9ffffff" : "#80ffffff"; border.width: on ? 2.5 : 1; border.color: on ? w.blue : "#59ffffff"; opacity: modelData.small ? 0.5 : 1; Behavior on color { ColorAnimation { duration: 180 } } scale: dm.pressed ? 0.98 : 1; Behavior on scale { NumberAnimation { duration: 140 } }
                Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 42; height: 42; radius: 12; gradient: Gradient { GradientStop { position: 0; color: modelData.usb ? "#ffb340" : "#c9ced8" } GradientStop { position: 1; color: modelData.usb ? "#ff8a00" : "#8c93a1" } } Rectangle { x: 28; y: 30; width: 6; height: 6; radius: 3; color: "#34e05a" } }
                Lb { x: 72; y: 16; width: parent.width - 120; text: modelData.name; font.weight: Font.DemiBold; font.pixelSize: 15 }
                Lb { x: 72; y: 38; width: parent.width - 120; color: w.sub; font.pixelSize: 12; text: Math.round(modelData.size / 1e9) + " " + w.t("gb") + "  \u00b7  " + (modelData.small ? w.t("small") : modelData.data ? w.t("hasData") : w.t("empty")) }
                Icon { visible: parent.on; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; n: "check"; sz: 22; c: w.blue }
                MouseArea { id: dm; anchors.fill: parent; enabled: !modelData.small; onClicked: w.disk = modelData } } }
        Lb { y: 246; anchors.horizontalCenter: parent.horizontalCenter; text: w.t("manual"); color: w.blue; font.pixelSize: 13; MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: app.manual(w.lang) } } } }
    Component { id: pReady; Page { title: w.t("ready"); note: ""; ic: "trash"; tint: "#ff3b30"; red: true; next: w.t("erase"); need: 520
        Group { width: parent.width; height: 196
            Column { x: 22; y: 20; width: parent.width - 44; spacing: 14
                Text { width: parent.width; wrapMode: Text.Wrap; textFormat: Text.StyledText; color: w.fg; font.pixelSize: 15; font.family: "Inter"; lineHeight: 1.25; text: w.disk ? w.t(w.disk.data ? "warnData" : "warn").replace("%1", "<b>" + w.disk.name.replace(/</g, "&lt;") + ", " + Math.round(w.disk.size / 1e9) + " " + w.t("gb") + "</b>") : "" }
                Rectangle { width: parent.width; height: 1; color: "#1a000000" }
                Lb { width: parent.width; text: w.t("userIs") + "  " + (w.full.trim() || w.user) + "  (" + w.user + ")"; color: w.sub }
                Lb { width: parent.width; text: w.nopw || w.pw === "" ? w.t("willNoPass") : w.t("willPass"); color: w.sub } } } } }
    Component { id: pRun; Page { id: p; title: ""; next: ""; can: false; need: 520; property real shown: w.pct; Behavior on shown { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } } property int tip: 0
        Timer { interval: 6500; repeat: true; running: true; onTriggered: p.tip = (p.tip + 1) % 5 }
        Canvas { id: ring; anchors.horizontalCenter: parent.horizontalCenter; y: 16; width: 176; height: 176; property real v: p.shown; onVChanged: requestPaint(); property real spin: 0; NumberAnimation on spin { from: 0; to: Math.PI * 2; duration: 2600; loops: Animation.Infinite } onSpinChanged: requestPaint()
            onPaint: { var c = getContext("2d"), r = width / 2, a0 = -Math.PI / 2, a1 = a0 + Math.PI * 2 * Math.max(0.012, v / 100); c.reset(); c.lineCap = "round"; c.lineWidth = 13; c.strokeStyle = "rgba(0,0,0,0.08)"; c.beginPath(); c.arc(r, r, r - 10, 0, 7); c.stroke(); var g = c.createLinearGradient(0, 0, width, height); g.addColorStop(0, "#4cc3ff"); g.addColorStop(1, "#0a5cff"); c.strokeStyle = g; c.beginPath(); c.arc(r, r, r - 10, a0, a1); c.stroke()
                var q = a0 + (spin % (a1 - a0 + 0.0001)); c.globalAlpha = 0.55; c.strokeStyle = "white"; c.lineWidth = 5; c.beginPath(); c.arc(r, r, r - 10, q, Math.min(a1, q + 0.22)); c.stroke() } }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 76; text: Math.round(p.shown) + "%"; color: w.fg; font.pixelSize: 42; font.weight: Font.Bold; font.family: "Inter" }
        Text { width: parent.width; y: 212; horizontalAlignment: Text.AlignHCenter; text: w.t("st_" + w.stage); color: w.fg; font.pixelSize: 21; font.weight: Font.Bold; font.family: "Inter" }
        Text { width: parent.width; y: 242; horizontalAlignment: Text.AlignHCenter; text: w.t("dontOff"); color: w.sub; font.pixelSize: 13; font.family: "Inter" }
        Group { width: parent.width; y: 284; height: 112; clip: true
            Repeater { model: 5; Item { anchors.fill: parent; opacity: p.tip === index ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 500 } } x: p.tip === index ? 0 : 30; Behavior on x { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                Rectangle { x: 22; anchors.verticalCenter: parent.verticalCenter; width: 58; height: 58; radius: 18; color: ["#0a7aff", "#fa2d48", "#5e5ce6", "#ff9500", "#34c759"][index]; Icon { anchors.centerIn: parent; n: ["star", "note", "photo", "down", "search"][index]; sz: 30; c: "white" } }
                Column { x: 98; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 118; spacing: 4; Lb { width: parent.width; text: w.t("tip" + index); font.weight: Font.DemiBold; font.pixelSize: 15 } Text { width: parent.width; wrapMode: Text.Wrap; text: w.t("tipt" + index); color: w.sub; font.pixelSize: 13; font.family: "Inter" } } } } } } }
    Component { id: pEnd; Page { id: p; title: w.t(w.ok ? "done" : "fail"); note: w.ok ? w.t("doneNote") : w.t("failNote") + (w.err !== "" ? "\n" + w.err : ""); ic: w.ok ? "check" : "close"; tint: w.ok ? "#34c759" : "#ff3b30"; next: w.ok ? w.t("reboot") : w.t("again"); need: w.ok ? 430 : 560; act: function() { if (w.ok) app.reboot(); else { w.go(3, w.cur.btnRect(), false) } }
        Lb { visible: w.ok; anchors.horizontalCenter: parent.horizontalCenter; y: 6; text: w.t("stay"); color: w.blue; font.pixelSize: 13; MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: app.live() } }
        Group { visible: !w.ok; width: parent.width; height: 170; Flickable { anchors.fill: parent; anchors.margins: 14; contentHeight: lg.height; contentY: Math.max(0, contentHeight - height); clip: true; Text { id: lg; width: parent.width; wrapMode: Text.WrapAnywhere; text: w.ok ? "" : app.log(); font.family: "monospace"; font.pixelSize: 11; color: w.sub } } } } }

    Row { anchors.horizontalCenter: parent.horizontalCenter; y: w.height - 30; spacing: 8; opacity: w.at >= 0 && w.at < 5 ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 400 } }
        Repeater { model: 5; Rectangle { height: 7; radius: 3.5; width: index === w.at ? 26 : 7; color: "white"; opacity: index <= w.at ? 1 : 0.45; Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.OutBack } } } } }
    Row { x: w.width - width - 20; y: 18; spacing: 10; opacity: w.at >= 0 && w.at < 5 ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 500 } } z: 5
        component Pill: Item { id: pi; property string label; property var opts: []; property var names: []; property string val; property bool open: false; signal pick(string v); width: Math.max(84, pt.implicitWidth + 34); height: 36
            LiquidGlass { inApp: true; width: open2.width; height: open2.height; radius: 18; backdrop: wall; backdropRect: Qt.rect(pi.parent.x + pi.x, pi.parent.y, width, height); strength: 14; bevel: 12; blurPx: 14; tint: "#80ffffff" }
            Item { id: open2; width: parent.width; height: pi.open ? 36 + Math.min(6, pi.opts.length) * 34 + 6 : 36; Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutBack; easing.overshoot: 0.8 } } clip: true
                Rectangle { anchors.fill: parent; radius: 18; color: "transparent"; border.width: 1; border.color: "#80ffffff" }
                Lb { id: pt; width: parent.width; height: 36; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: pi.label; font.pixelSize: 13; font.weight: Font.DemiBold } MouseArea { width: parent.width; height: 36; onClicked: pi.open = !pi.open }
                ListView { y: 36; width: parent.width; height: Math.min(6, pi.opts.length) * 34; model: pi.opts; clip: true; delegate: Item { width: ListView.view.width; height: 34; Rectangle { anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; radius: 12; color: om.containsMouse ? "#1f000000" : "transparent" } Lb { anchors.centerIn: parent; text: pi.names[index]; font.pixelSize: 13; font.weight: modelData === pi.val ? Font.DemiBold : Font.Normal; color: modelData === pi.val ? w.blue : w.fg } MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; onClicked: { pi.open = false; pi.pick(modelData) } } } } } }
        Pill { width: 150; val: w.tz; opts: Tx.zones.map(z => z[0]); names: Tx.zones.map((z, i) => Tx.city(w.lang, i)); label: { var i = Tx.zones.findIndex(q => q[0] === w.tz); return i >= 0 ? Tx.city(w.lang, i) : w.tz } onPick: (v) => w.tz = v }
        Pill { width: 110; val: w.lang; opts: ["ru", "uk", "kk", "en"]; names: ["Русский", "Українська", "Қазақша", "English"]; label: ({ru: "Русский", uk: "Українська", kk: "Қазақша", en: "English"})[w.lang]; onPick: (v) => w.lang = v } }
    Item { x: 20; y: 18; width: Math.ceil(tryT.implicitWidth) + 36; height: 36; opacity: w.at >= 0 && w.at < 5 ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 500 } } z: 5
        LiquidGlass { inApp: true; anchors.fill: parent; radius: 18; backdrop: wall; backdropRect: Qt.rect(20, 18, width, height); strength: 14; bevel: 12; blurPx: 14; tint: "#80ffffff" } Lb { id: tryT; anchors.centerIn: parent; text: w.t("tryLive"); font.pixelSize: 13; font.weight: Font.DemiBold } MouseArea { anchors.fill: parent; onClicked: app.live() } }
    Rectangle { id: veil; anchors.fill: parent; color: "black"; opacity: 0; z: 9 }
}
