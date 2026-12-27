import QtQuick
import QtQuick.Window
import "../../ui"

Window {
    id: w
    visible: true; color: "transparent"; title: qsTr("Калькулятор"); flags: Qt.Window | Qt.FramelessWindowHint
    readonly property bool dk: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark || calc.dark
    readonly property color fg: dk ? "#ffffff" : "#1c1c1e"
    readonly property int m: 16
    readonly property int b: 58; readonly property int gp: 9
    readonly property int baseW: 4 * b + 5 * gp + 8
    readonly property int sciW: 6 * (b + gp) + 4
    property real e: calc.sci ? 1 : 0
    Behavior on e { enabled: w.ready; NumberAnimation { duration: calc.sci ? 460 : 360; easing.type: calc.sci ? Easing.OutQuint : Easing.InOutCubic } }
    property bool ready: false
    Timer { interval: 400; running: true; onTriggered: w.ready = true }
    readonly property bool wideWin: calc.sci || e > 0.001
    property bool second: false; property bool hist: false
    width: baseW + (wideWin ? sciW : 0) + 2 * m; height: 5 * (b + gp) + 162 + 2 * m
    signal flash(string k)
    function press(k) { flash(k); calc.key(k) }
    function area() { blur.setArea(0, 0, width, height, 30, 4); blurT.restart() }
    onWidthChanged: area(); onHeightChanged: area(); Component.onCompleted: { area(); show.start(); keys.forceActiveFocus() }
    Timer { id: blurT; interval: 250; onTriggered: blur.setBlur(plate.x, plate.y, plate.width, plate.height, 30) }

    GlassMark { visible: blur.fx; win: plate.parent; pr: 30; po: plate.opacity
        px: plate.x + plate.width * (1 - plate.scale) / 2; py: plate.y + plate.height * (1 - plate.scale) / 2; pw: plate.width * plate.scale; ph: plate.height * plate.scale }
    ParallelAnimation { id: show
        NumberAnimation { target: plate; property: "scale"; from: 0.92; to: 1; duration: 260; easing.type: Easing.OutCubic }
        NumberAnimation { target: plate; property: "opacity"; from: 0; to: 1; duration: 150 } }

    Item { id: keys; focus: true
        Keys.onPressed: (e) => {
            var ctl = e.modifiers & Qt.ControlModifier
            if (ctl) { if (e.key === Qt.Key_C) calc.copy(); else if (e.key === Qt.Key_V) calc.paste(); else if (e.key === Qt.Key_W || e.key === Qt.Key_Q) w.close()
                       else if (e.key === Qt.Key_1) calc.setSci(false); else if (e.key === Qt.Key_2) calc.setSci(true); else return; e.accepted = true; return }
            var k = {}; k[Qt.Key_Return] = "="; k[Qt.Key_Enter] = "="; k[Qt.Key_Backspace] = "⌫"; k[Qt.Key_Escape] = "AC"; k[Qt.Key_Delete] = "AC"
            var map = {"*": "×", "/": "÷", "-": "−", ".": ",", "ю": ",", "Ю": ",", "p": "π"}
            var v = k[e.key] || map[e.text] || e.text
            if (v !== "" && "0123456789,+−×÷^%!()=eπ⌫AC".indexOf(v) >= 0) { if (e.key === Qt.Key_Escape && w.hist) w.hist = false; else w.press(v); e.accepted = true }
        } }

    Item { id: plate; x: w.m; y: w.m; width: w.baseW + w.sciW * w.e; height: w.height - 2 * w.m
        Repeater { model: 6
            Rectangle { anchors.fill: parent; anchors.margins: -index * 2 - 1; anchors.topMargin: -index * 2 + 2; anchors.bottomMargin: -index * 2 - 4; radius: 30 + index * 2; color: "transparent"; border.width: 2; border.color: Qt.rgba(0, 0, 0, 0.10 - index * 0.016) } }
        Rectangle { anchors.fill: parent; radius: 30; opacity: blur.veil; border.width: 1; border.color: w.dk ? "#38ffffff" : "#73ffffff"
            gradient: Gradient { GradientStop { position: 0; color: blur.fx ? (w.dk ? "#8c242428" : "#a6f6f6fa") : (w.dk ? "#e626262b" : "#ebf2f2f6") }
                                 GradientStop { position: 1; color: blur.fx ? (w.dk ? "#a618181c" : "#b3eeeef4") : (w.dk ? "#f01a1a1e" : "#f5e8e8ee") } } }
        MouseArea { anchors.fill: parent; property real px: 0; property real py: 0; property bool sent: false
            onPressed: (e) => { px = e.x; py = e.y; sent = false; keys.forceActiveFocus() }
            onPositionChanged: (e) => { if (!sent && py < 48 && Math.abs(e.x - px) + Math.abs(e.y - py) > 4) { sent = true; w.startSystemMove() } }
            onDoubleClicked: (e) => { if (e.y > 50 && e.y < 138) calc.copy() } }

        Row { x: 17; y: 17; spacing: 8; id: lights; property bool hov: false; z: 5
            HoverHandler { onHoveredChanged: lights.hov = hovered }
            Repeater { model: [{c: "#ff5f57", g: "\u00d7"}, {c: "#febc2e", g: "\u2212"}, {c: "#28c840", g: "+"}]
                Rectangle { width: 14; height: 14; radius: 7; color: modelData.c; border.width: 1; border.color: "#26000000"
                    Text { visible: lights.hov; anchors.centerIn: parent; text: modelData.g; font.pixelSize: 11; font.bold: true; color: "#8c000000" }
                    MouseArea { anchors.fill: parent; onClicked: index === 0 ? w.close() : index === 1 ? w.showMinimized() : calc.setSci(!calc.sci) } } } }
        Row { anchors.right: parent.right; anchors.rightMargin: 14; y: 11; spacing: 6; z: 5
            Repeater { model: [{t: "ƒ(x)", w: 44}, {t: qsTr("История"), w: 66}]
                Rectangle { width: modelData.w; height: 26; radius: 13; readonly property bool on: index === 0 ? calc.sci : w.hist
                    color: on ? "#ff9f0a" : (w.dk ? "#24ffffff" : "#1f000000"); Behavior on color { ColorAnimation { duration: 140 } }
                    Text { anchors.centerIn: parent; text: modelData.t; font.pixelSize: 12; font.family: "Inter"; font.weight: Font.Medium; color: parent.on ? "white" : w.fg }
                    MouseArea { anchors.fill: parent; onClicked: if (index === 0) calc.setSci(!calc.sci); else w.hist = !w.hist } } } }

        Text { id: above; anchors.right: parent.right; anchors.rightMargin: 20; y: 50; width: parent.width - 40; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft
               text: calc.above; color: w.fg; opacity: 0.6; font.pixelSize: 17; font.family: "Inter" }
        Text { id: disp; anchors.right: parent.right; anchors.rightMargin: 18; y: 72; width: parent.width - 36; height: 62; horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter
               text: calc.text; color: w.fg; font.pixelSize: 50; font.family: "Inter"; font.weight: Font.Light; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 20; elide: Text.ElideLeft }
        Text { x: 20; y: 50; visible: opacity > 0.01; text: (calc.deg ? qsTr("Град") : qsTr("Рад")) + (calc.hasMem ? "  ·  M" : ""); color: w.fg; opacity: 0.6 * Math.max(0, w.e * 2 - 1); font.pixelSize: 13; font.family: "Inter" }

        component Key: Item { id: kb
            property string k: ""; property string label: k; property int kind: 0
            width: w.b; height: w.b
            property real p: 0; Behavior on p { NumberAnimation { duration: kb.p > 0.5 ? 60 : 260; easing.type: Easing.OutCubic } }
            signal hit()
            property real grow: 1; scale: grow
            Goo { press: 0.92; pull: 1.25 }
            Rectangle { id: face; anchors.fill: parent; radius: width / 2
                readonly property color c1: kb.kind === 2 ? "#ffb340" : w.dk ? (kb.kind === 0 ? "#3dffffff" : kb.kind === 1 ? "#66ffffff" : "#26ffffff") : (kb.kind === 0 ? "#ccffffff" : kb.kind === 1 ? "#a6d0d0d8" : "#8cffffff")
                readonly property color c2: kb.kind === 2 ? "#ff9200" : w.dk ? (kb.kind === 0 ? "#24ffffff" : kb.kind === 1 ? "#47ffffff" : "#14ffffff") : (kb.kind === 0 ? "#99ffffff" : kb.kind === 1 ? "#a6b8b8c2" : "#66ffffff")
                gradient: Gradient { GradientStop { position: 0; color: face.c1 } GradientStop { position: 1; color: face.c2 } }
                border.width: 1; border.color: w.dk ? "#2effffff" : "#80ffffff" }
            Rectangle { anchors.fill: parent; radius: width / 2; color: "white"; opacity: (w.dk ? 0.32 : 0.6) * kb.p }
            Text { anchors.centerIn: parent; text: kb.label; font.family: "Inter"; color: kb.kind === 2 ? "white" : w.fg
                   font.pixelSize: kb.kind === 3 ? 16 : kb.kind === 2 ? 30 : (kb.label.length > 1 ? 21 : 27); font.weight: kb.kind === 0 ? Font.Normal : Font.Medium }
            MouseArea { anchors.fill: parent; onPressed: kb.p = 1; onReleased: kb.p = 0; onCanceled: kb.p = 0
                        onClicked: { keys.forceActiveFocus(); if (kb.k !== "") calc.key(kb.k); kb.hit() } }
            Connections { target: w; function onFlash(k) { if (k === kb.k || (k === "AC" && kb.k === "⌫")) { kb.p = 1; up.restart() } } }
            Timer { id: up; interval: 90; onTriggered: kb.p = 0 } }

        Grid { id: sciG; visible: w.e > 0.01; x: w.gp + 4; y: 142; columns: 6; spacing: w.gp
            Repeater { model: { var s = w.second; return [
                ["(", "("], [")", ")"], ["mc", "mc"], ["m+", "m+"], ["m-", "m−"], ["mr", "mr"],
                ["2nd", "2ⁿᵈ"], ["²", "x²"], ["³", "x³"], ["^", "xʸ"], [s ? "2^" : "e^", s ? "2ˣ" : "eˣ"], ["10^", "10ˣ"],
                ["⁻¹", "1/x"], ["√", "√x"], ["∛", "∛x"], ["!", "x!"], ["ln", "ln"], ["log", "log"],
                [s ? "asin" : "sin", s ? "sin⁻¹" : "sin"], [s ? "acos" : "cos", s ? "cos⁻¹" : "cos"], [s ? "atan" : "tan", s ? "tan⁻¹" : "tan"], ["e", "e"], ["EE", "EE"], ["π", "π"],
                [s ? "asinh" : "sinh", s ? "sinh⁻¹" : "sinh"], [s ? "acosh" : "cosh", s ? "cosh⁻¹" : "cosh"], [s ? "atanh" : "tanh", s ? "tanh⁻¹" : "tanh"], ["Rand", "Rand"], ["deg", calc.deg ? qsTr("Рад") : qsTr("Град")], ["%", "%"]] }
                Key { kind: 3
                      readonly property real show: Math.max(0, Math.min(1, (plate.width - w.baseW - (index % 6) * (w.b + w.gp)) / (w.b + w.gp)))
                      opacity: show * show; grow: 0.4 + 0.6 * show
                      readonly property bool own: modelData[0] === "2nd" || modelData[0] === "deg"
                      k: own ? "" : modelData[0]; label: modelData[1]; onHit: { if (modelData[0] === "2nd") w.second = !w.second; else if (modelData[0] === "deg") calc.toggleDeg() }
                      Rectangle { visible: modelData[0] === "2nd" && w.second; anchors.fill: parent; radius: width / 2; color: "#59ffffff" } } } }
        Grid { x: plate.width - 4 * w.b - 4 * w.gp - 4; y: 142; columns: 4; spacing: w.gp
            Repeater { model: [["⌫", 1], ["±", 1], ["%", 1], ["÷", 2], ["7", 0], ["8", 0], ["9", 0], ["×", 2], ["4", 0], ["5", 0], ["6", 0], ["−", 2], ["1", 0], ["2", 0], ["3", 0], ["+", 2], ["(", 0], ["0", 0], [",", 0], ["=", 2]]
                Key { k: index === 0 ? calc.clearLabel : index === 16 ? "" : modelData[0]; label: index === 16 ? "( )" : k; kind: modelData[1]
                      onHit: if (index === 16) { var t = calc.text, o = t.split("(").length, c = t.split(")").length; calc.key(o > c && !/[(+−×÷^]\s*$/.test(t) ? ")" : "(") } } } }

        Rectangle { anchors.fill: parent; anchors.margins: 8; anchors.topMargin: 138; radius: 24; visible: opacity > 0; opacity: w.hist ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 180 } }
            transform: Translate { y: w.hist ? 0 : 60; Behavior on y { NumberAnimation { duration: 340; easing.type: Easing.OutQuint } } }
            color: w.dk ? "#f2202024" : "#f5f6f6fa"; MouseArea { anchors.fill: parent }
            Text { anchors.centerIn: parent; visible: calc.history.length === 0; text: qsTr("Пока пусто"); color: w.fg; opacity: 0.5; font.pixelSize: 15; font.family: "Inter" }
            ListView { anchors.fill: parent; anchors.margins: 12; anchors.bottomMargin: 46; clip: true; model: calc.history; spacing: 4
                delegate: Rectangle { width: ListView.view.width; height: 52; radius: 12; color: hm.containsMouse ? (w.dk ? "#1fffffff" : "#12000000") : "transparent"
                    Text { anchors.right: parent.right; anchors.rightMargin: 10; y: 6; width: parent.width - 20; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft; text: modelData.e; color: w.fg; opacity: 0.6; font.pixelSize: 12; font.family: "Inter" }
                    Text { anchors.right: parent.right; anchors.rightMargin: 10; y: 23; width: parent.width - 20; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; text: modelData.r; color: w.fg; font.pixelSize: 19; font.family: "Inter" }
                    MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; onClicked: { calc.recall(modelData.v); w.hist = false } } } }
            Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 14; anchors.horizontalCenter: parent.horizontalCenter; visible: calc.history.length > 0; text: qsTr("Очистить"); color: "#ff9f0a"; font.pixelSize: 14; font.family: "Inter"
                   MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: calc.clearHistory() } } }
    }
}