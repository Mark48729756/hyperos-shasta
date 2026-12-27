import QtQuick
import QtQuick.Window
import "../../ui"

Window {
    id: w
    color: "transparent"; title: "HyperShot"; flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    x: 0; y: 0; width: Screen.width; height: Screen.height
    visibility: shot.start === "full" ? Window.Hidden : Window.FullScreen
    readonly property bool quick: shot.start === "area"
    readonly property bool dk: shot.dark
    readonly property color fg: dk ? "white" : "#1c1c1e"
    property string mode: quick ? "area" : shot.cfg.mode      // screen | window | area
    property rect sel: Qt.rect(0, 0, 0, 0)
    property var hot: null
    property int count: 0; property bool menu: false
    readonly property bool busy: count > 0
    function setMode(m) { mode = m; menu = false; hot = null; if (!quick) shot.set("mode", m); if (m === "window") shot.loadWindows() }
    function quit() { w.visible = false; shot.finish() }
    function pick(px, py) { var l = shot.windows; for (var i = 0; i < l.length; i++) if (px >= l[i].x && px < l[i].x + l[i].gw && py >= l[i].y && py < l[i].y + l[i].gh) return l[i]; return null }
    function capture() {
        menu = false
        if (mode === "area" && (sel.width < 4 || sel.height < 4)) { if (quick) return; var r = shot.cfg.rect; sel = Qt.rect(r[0] * width, r[1] * height, r[2] * width, r[3] * height) }
        if (mode === "window" && hot === null) return
        if (mode === "area" && !quick) shot.set("rect", [sel.x / width, sel.y / height, sel.width / width, sel.height / height])
        if (!quick && shot.cfg.timer > 0) { count = shot.cfg.timer; tick.restart() } else fire()
    }
    function fire() { w.visible = false; wait.start() }
    Timer { id: tick; interval: 1000; repeat: true; onTriggered: if (--w.count <= 0) { stop(); w.fire() } }
    Timer { id: wait; interval: 160; onTriggered: {
        if (w.mode === "window" && w.hot) shot.grabWindow("{" + String(w.hot.id).replace(/[{}]/g, "") + "}")
        else if (w.mode === "area" && shot.start !== "full") shot.grabRect(w.sel.x / w.width, w.sel.y / w.height, w.sel.width / w.width, w.sel.height / w.height)
        else shot.grabRect(0, 0, 1, 1) } }
    Component.onCompleted: { if (shot.start === "full") wait.start(); else keys.forceActiveFocus() }
    Item { id: keys; focus: true
        Keys.onPressed: (e) => {
            if (e.key === Qt.Key_Escape) { if (w.menu) w.menu = false; else w.quit() }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) w.capture()
            else if (e.key === Qt.Key_Space && w.quick) w.setMode(w.mode === "area" ? "window" : "area")
            else return
            e.accepted = true } }

    Item { anchors.fill: parent
        readonly property color c: "#61000000"
        id: dim
        readonly property rect r: w.mode === "area" ? w.sel : Qt.rect(0, 0, 0, 0)
        visible: w.mode === "area" && !w.busy && w.sel.width >= 1
        Rectangle { color: dim.c; width: parent.width; height: dim.r.y }
        Rectangle { color: dim.c; y: dim.r.y + dim.r.height; width: parent.width; height: parent.height - y }
        Rectangle { color: dim.c; y: dim.r.y; width: dim.r.x; height: dim.r.height }
        Rectangle { color: dim.c; x: dim.r.x + dim.r.width; y: dim.r.y; width: parent.width - x; height: dim.r.height } }
    Rectangle { visible: w.mode === "window" && w.hot !== null && !w.busy; color: "#590a84ff"; border.width: 2; border.color: "#cc4aa6ff"; radius: 12
        x: w.hot ? w.hot.x : 0; y: w.hot ? w.hot.y : 0; width: w.hot ? w.hot.gw : 0; height: w.hot ? w.hot.gh : 0 }
    Rectangle { visible: w.mode === "screen" && !w.busy; anchors.fill: parent; color: "transparent"; border.width: 4; border.color: "#0a84ff" }

    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; enabled: !w.busy
        cursorShape: w.mode === "area" ? Qt.CrossCursor : Qt.PointingHandCursor
        property real sx: 0; property real sy: 0; property bool draw: false
        function rectTo(m) { var X = Math.max(0, Math.min(w.width, m.x)), Y = Math.max(0, Math.min(w.height, m.y)); w.sel = Qt.rect(Math.round(Math.min(sx, X)), Math.round(Math.min(sy, Y)), Math.round(Math.abs(X - sx)), Math.round(Math.abs(Y - sy))) }
        onPositionChanged: (m) => { if (w.mode === "window") w.hot = w.pick(m.x, m.y); else if (draw && (Math.abs(m.x - sx) + Math.abs(m.y - sy) > 3)) rectTo(m) }
        onPressed: (m) => { if (w.menu) { w.menu = false; return } if (m.button === Qt.RightButton) { w.quit(); return } if (w.mode === "area") { sx = m.x; sy = m.y; draw = true } }
        onReleased: (m) => { if (!draw) return; draw = false; if (w.sel.width > 3 && w.sel.height > 3) w.capture(); else w.sel = Qt.rect(0, 0, 0, 0) }
        onClicked: (m) => { if (m.button === Qt.LeftButton && (w.mode === "window" || w.mode === "screen")) { if (w.mode === "window") w.hot = w.pick(m.x, m.y); w.capture() } } }

    Item { id: frame; visible: w.mode === "area" && !w.busy && w.sel.width > 0; x: w.sel.x; y: w.sel.y; width: w.sel.width; height: w.sel.height
        Rectangle { anchors.fill: parent; anchors.margins: -1; color: "transparent"; border.width: 1; border.color: "#e6ffffff" }
        MouseArea { anchors.fill: parent; visible: !w.quick; cursorShape: Qt.SizeAllCursor; property real gx; property real gy; property rect s
            onPressed: (m) => { w.menu = false; var g = mapToItem(ma, m.x, m.y); gx = g.x; gy = g.y; s = w.sel }
            onPositionChanged: (m) => { var g = mapToItem(ma, m.x, m.y); w.sel = Qt.rect(Math.round(Math.max(0, Math.min(w.width - s.width, s.x + g.x - gx))), Math.round(Math.max(0, Math.min(w.height - s.height, s.y + g.y - gy))), s.width, s.height) } }
        Repeater { model: w.quick ? [] : [[0, 0], [.5, 0], [1, 0], [0, .5], [1, .5], [0, 1], [.5, 1], [1, 1]]
            Rectangle { width: 12; height: 12; radius: 6; color: "white"; border.width: 1; border.color: "#66000000"; x: modelData[0] * frame.width - 6; y: modelData[1] * frame.height - 6
                MouseArea { anchors.fill: parent; anchors.margins: -7; property rect s
                    cursorShape: modelData[0] === .5 ? Qt.SizeVerCursor : modelData[1] === .5 ? Qt.SizeHorCursor : modelData[0] === modelData[1] ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                    onPressed: s = w.sel
                    onPositionChanged: (m) => { var g = mapToItem(ma, m.x, m.y), l = s.x, t = s.y, r = s.x + s.width, b = s.y + s.height, X = Math.max(0, Math.min(w.width, g.x)), Y = Math.max(0, Math.min(w.height, g.y))
                        if (modelData[0] === 0) l = X; if (modelData[0] === 1) r = X; if (modelData[1] === 0) t = Y; if (modelData[1] === 1) b = Y
                        w.sel = Qt.rect(Math.round(Math.min(l, r)), Math.round(Math.min(t, b)), Math.max(8, Math.round(Math.abs(r - l))), Math.max(8, Math.round(Math.abs(b - t)))) } } } }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: w.sel.y > 40 ? -36 : 10; width: sz.implicitWidth + 20; height: 26; radius: 13; color: "#b3202024"
            Text { id: sz; anchors.centerIn: parent; text: Math.round(w.sel.width * Screen.devicePixelRatio) + " × " + Math.round(w.sel.height * Screen.devicePixelRatio); color: "white"; font.pixelSize: 13; font.family: "Inter" } } }
    Rectangle { visible: (w.quick || w.mode === "area") && !w.busy && !w.menu && w.sel.width < 1 && ma.containsMouse; x: Math.min(w.width - width - 8, ma.mouseX + 18); y: Math.min(w.height - height - 8, ma.mouseY + 18); width: hint.implicitWidth + 18; height: 26; radius: 13; color: "#b3202024"
        Text { id: hint; anchors.centerIn: parent; text: w.mode === "window" ? qsTr("Щёлкните окно") : (w.quick ? qsTr("Обведите область  ·  пробел: окно") : qsTr("Зажмите и обведите область")); color: "white"; font.pixelSize: 12; font.family: "Inter" } }

    Rectangle { visible: w.busy; anchors.centerIn: parent; width: 150; height: 150; radius: 75; color: "#a6202024"; border.width: 1; border.color: "#59ffffff"
        Text { anchors.centerIn: parent; text: w.count; color: "white"; font.pixelSize: 76; font.family: "Inter"; font.weight: Font.Light }
        MouseArea { anchors.fill: parent; onClicked: { tick.stop(); w.count = 0 } } }

    GlassMark { visible: blur.fx && bar.visible; win: bar.parent; px: bar.x; py: bar.y; pw: bar.width; ph: bar.height; pr: 27; po: bar.opacity }
    Item { id: bar; visible: !w.quick && !w.busy; width: row.width + 24; height: 62; x: Math.round((w.width - width) / 2); y: Math.round(w.height - 210) + (1 - opacity) * 14; opacity: 0
        NumberAnimation on opacity { to: 1; duration: 200; easing.type: Easing.OutCubic }
        function area() { if (width > 60) blur.setArea(x - 20, Math.round(w.height - 210) - 12, width + 40, height + 40, 27, 5) }
        onWidthChanged: area(); onXChanged: area(); Component.onCompleted: area()
        Rectangle { anchors.fill: parent; radius: 27; opacity: blur.veil; border.width: 1; border.color: w.dk ? "#40ffffff" : "#8cffffff"; color: blur.fx ? (w.dk ? "#80222226" : "#80f6f6fa") : (w.dk ? "#eb26262a" : "#f0f4f4f8") }
        MouseArea { anchors.fill: parent; onPressed: w.menu = false }
        component Svg: Image { property string d: ""; property color ink: w.fg; width: 30; height: 30; sourceSize: Qt.size(60, 60)
            source: "data:image/svg+xml;utf8," + encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 30 30' fill='none' stroke='" + String(ink) + "' stroke-width='2.6' stroke-linecap='round' stroke-linejoin='round'>" + d + "</svg>") }
        Row { id: row; anchors.centerIn: parent; spacing: 6; height: 46
            Rectangle { width: 34; height: 46; radius: 14; color: xm.containsMouse ? "#26808080" : "transparent"
                Icon { anchors.centerIn: parent; n: "close"; sz: 20; c: w.fg }
                MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; onClicked: w.quit() } }
            Repeater { model: [{m: "screen", t: qsTr("Весь экран"), d: "<rect x='3' y='5' width='24' height='17' rx='3'/><path d='M11 26h8'/>"},
                               {m: "window", t: qsTr("Окно"), d: "<rect x='3' y='5' width='24' height='20' rx='4'/><path d='M3 11h24M7 8h.1M10 8h.1M13 8h.1'/>"},
                               {m: "area", t: qsTr("Область"), d: "<rect x='3' y='5' width='24' height='20' rx='3' stroke-dasharray='4 3.4'/>"}]
                Rectangle { width: Math.max(58, tl.implicitWidth + 18); height: 46; radius: 14; color: w.mode === modelData.m ? (w.dk ? "#40ffffff" : "#29000000") : mm.containsMouse ? "#1f808080" : "transparent"
                    Svg { d: modelData.d; anchors.horizontalCenter: parent.horizontalCenter; y: 3; width: 25; height: 25 }
                    Text { id: tl; anchors.horizontalCenter: parent.horizontalCenter; y: 29; text: modelData.t; color: w.fg; font.pixelSize: 11; font.family: "Inter" }
                    MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; onClicked: w.setMode(modelData.m) } } }
            Rectangle { width: 1; height: 34; anchors.verticalCenter: parent.verticalCenter; color: w.fg; opacity: 0.2 }
            Rectangle { id: optB; width: ot.implicitWidth + 44; height: 46; radius: 14; color: w.menu || om.containsMouse ? "#26808080" : "transparent"
                Icon { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; n: "chev"; sz: 13; c: w.fg }
                Text { id: ot; x: 13; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Параметры"); color: w.fg; font.pixelSize: 14; font.family: "Inter" }
                MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; onClicked: w.menu = !w.menu } }
            Rectangle { width: ct.implicitWidth + 32; height: 38; radius: 19; anchors.verticalCenter: parent.verticalCenter; color: cm.pressed ? "#0068d6" : "#0a84ff"
                Goo {}
                Text { id: ct; anchors.centerIn: parent; text: qsTr("Снять"); color: "white"; font.pixelSize: 15; font.weight: Font.DemiBold; font.family: "Inter" }
                MouseArea { id: cm; anchors.fill: parent; onClicked: { if (w.mode === "window" && w.hot === null && shot.windows.length) w.hot = shot.windows[0]; w.capture() } } } } }
    Rectangle { visible: w.menu && bar.visible; width: 250; height: mc.height + 16; radius: 18; x: Math.min(w.width - width - 10, bar.x + row.x + optB.x - 10); y: bar.y - height - 10
        color: w.dk ? "#f2242428" : "#f7f8f8fb"; border.width: 1; border.color: w.dk ? "#33ffffff" : "#26000000"
        MouseArea { anchors.fill: parent }
        Column { id: mc; x: 8; y: 8; width: parent.width - 16
            Repeater { model: [{h: qsTr("Сохранять в")}, {k: "dest", v: "photos", t: qsTr("Фото")}, {k: "dest", v: "desktop", t: qsTr("Рабочий стол")}, {k: "dest", v: "documents", t: qsTr("Документы")}, {k: "dest", v: "clipboard", t: qsTr("Буфер обмена")},
                               {h: qsTr("Таймер")}, {k: "timer", v: 0, t: qsTr("Без задержки")}, {k: "timer", v: 5, t: qsTr("5 секунд")}, {k: "timer", v: 10, t: qsTr("10 секунд")},
                               {h: qsTr("Вид")}, {k: "clip", b: true, t: qsTr("Копировать в буфер")}, {k: "thumb", b: true, t: qsTr("Показывать миниатюру")}, {k: "cursor", b: true, t: qsTr("Показывать курсор")}]
                Rectangle { width: mc.width; height: modelData.h ? 28 : 30; radius: 9; color: !modelData.h && im.containsMouse ? "#0a84ff" : "transparent"
                    readonly property bool on: !modelData.h && (modelData.b ? shot.cfg[modelData.k] === true : shot.cfg[modelData.k] === modelData.v)
                    Text { x: modelData.h ? 10 : 30; anchors.verticalCenter: parent.verticalCenter; text: modelData.h || modelData.t; color: im.containsMouse && !modelData.h ? "white" : w.fg; opacity: modelData.h ? 0.55 : 1; font.pixelSize: modelData.h ? 12 : 14; font.family: "Inter" }
                    Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; visible: parent.on; n: "check"; sz: 14; c: im.containsMouse ? "white" : w.fg }
                    MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; enabled: !modelData.h; onClicked: shot.set(modelData.k, modelData.b ? !shot.cfg[modelData.k] : modelData.v) } } } } }

    Connections { target: shot
        function onTaken(u, s) { if (!shot.cfg.thumb) { shot.finish(); return } pic.source = u; th.info = s; th.visible = true; slide.to = 0; slide.start(); life.restart() }
        function onFailed(e) { th.info = qsTr("Не получилось: ") + e; pic.source = ""; th.visible = true; slide.to = 0; slide.start(); life.restart() } }
    Window { id: th; property string info: ""; visible: false; color: "transparent"; title: qsTr("Снимок"); transientParent: null
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.ToolTip | Qt.WindowDoesNotAcceptFocus
        readonly property real k: pic.implicitWidth > 0 ? Math.min(220 / pic.implicitWidth, 150 / pic.implicitHeight) : 0
        width: 260; height: 190; x: Screen.width - width; y: Screen.height - height - 110
        Timer { id: life; interval: 5000; onTriggered: if (tm.containsMouse) restart(); else th.away() }
        function away() { slide.to = 280; slide.start() }
        Item { id: tc; width: Math.max(90, pic.implicitWidth * th.k); height: pic.implicitWidth > 0 ? Math.max(40, pic.implicitHeight * th.k) : 60; anchors.bottom: parent.bottom; anchors.bottomMargin: 14; x: parent.width - width - 16 + tx; property real tx: 280
            NumberAnimation { id: slide; target: tc; property: "tx"; duration: 340; easing.type: Easing.OutCubic; onFinished: if (tc.tx > 200) { th.visible = false; shot.finish() } }
            Rectangle { anchors.fill: parent; anchors.margins: -4; radius: 12; color: "#f2ffffff"; border.width: 1; border.color: "#40000000" }
            Image { id: pic; anchors.fill: parent; fillMode: Image.PreserveAspectFit; cache: false; mipmap: true }
            Text { visible: pic.source == ""; anchors.fill: parent; anchors.margins: 6; text: th.info; wrapMode: Text.Wrap; elide: Text.ElideRight; font.pixelSize: 12; font.family: "Inter" }
            Drag.active: tm.drag.active; Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction; Drag.mimeData: ({"text/uri-list": String(pic.source) + "\r\n"})
            MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; drag.target: dummy; acceptedButtons: Qt.LeftButton
                onClicked: { if (pic.source != "") shot.openShot(); th.away() } }
            Item { id: dummy }
            Rectangle { visible: tm.containsMouse || dm.containsMouse; x: -10; y: -10; width: 22; height: 22; radius: 11; color: "#e6303034"; Icon { anchors.centerIn: parent; n: "close"; sz: 12 }
                MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; onClicked: th.away() } } } }
}