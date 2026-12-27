import QtQuick
import QtQuick.Window
import org.kde.kwin as KWin
KWin.TabBoxSwitcher {
    id: box
    readonly property Window decoy: Window {
        visible: box.visible && win.open > 0.99
        color: "transparent"; flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint | Qt.WindowTransparentForInput
        x: box.screenGeometry.x; y: box.screenGeometry.y; width: box.screenGeometry.width; height: box.screenGeometry.height
    }
    Window {
        id: win
        readonly property bool single: n < 2
        visible: !single && (box.visible || open > 0.001 || veil > 0.001)
        color: "transparent"
        flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint
        x: box.screenGeometry.x; y: box.screenGeometry.y
        width: box.screenGeometry.width; height: box.screenGeometry.height

        readonly property real cam: width * 1.15
        readonly property real vx: width * 0.5
        readonly property real vy: height * 0.42
        readonly property real tilt: 38 * Math.PI / 180
        readonly property int n: rep.count
        readonly property real gapZ: width * 0.17 * Math.min(1, 7 / Math.max(n - 1, 1))

        property real veil: 0
        NumberAnimation { id: veilA; target: win; property: "veil"; easing.type: Easing.OutQuad }
        property real open: 0
        property real cur: 0
        property real target: 0
        NumberAnimation { id: openA; target: win; property: "open"; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.0, 0.12, 1.0, 1.0, 1.0]
            onFinished: if (win.open < 0.001 && !box.visible) { veilA.to = 0; veilA.duration = 110; veilA.restart() } }
        NumberAnimation { id: curA; target: win; property: "cur"; to: win.target; duration: 300; easing.type: Easing.OutQuart }
        NumberAnimation { id: firstA; target: win; property: "cur"; to: win.target; duration: 380; easing.type: Easing.InOutCubic }
        function mod(a, m) { return m > 0 ? ((a % m) + m) % m : 0 }
        function reset() { curA.stop(); firstA.stop(); target = Math.max(0, box.currentIndex); cur = target }
        function step() {
            if (!box.visible) { if (open < 0.001 && veil < 0.001) reset(); return }
            if (n < 1 || box.currentIndex < 0) { reset(); return }
            var d = mod(box.currentIndex - target, n)
            if (d > n / 2) d -= n
            if (d === 0) return
            target += d; if (warm > 0) return; firstA.stop(); curA.restart()
        }
        property int warm: 0
        onFrameSwapped: if (warm > 0 && --warm === 0) { warmT.stop(); begin() }
        function begin() { veilA.to = 1; veilA.duration = 90; veilA.restart(); openA.start(); if (cur !== target) firstA.start() }
        Timer { id: warmT; interval: 70; onTriggered: { win.warm = 0; win.begin() } }
        function toggle() {
            openA.stop(); veilA.stop(); warmT.stop(); warm = 0
            if (box.visible) { openA.to = 1; openA.duration = 340; if (open < 0.01 && veil < 0.01) { reset(); cur = 0; if (target === n - 1 && n > 2) target = -1; warm = 1; warmT.start(); update(); return } }
            else { if (veil > 0) veil = 1; openA.to = 0; openA.duration = Math.round(140 + 220 * open) }
            openA.start()
        }
        onNChanged: if (box.visible || (open < 0.001 && veil < 0.001)) reset()
        Component.onCompleted: { reset(); if (box.visible) toggle() }
        Connections { target: box
            function onVisibleChanged() { win.toggle() }
            function onCurrentIndexChanged() { win.step() } }

        Item { id: scene; anchors.fill: parent; opacity: win.veil; layer.enabled: win.veil < 0.999 && win.veil > 0.001
        Rectangle { anchors.fill: parent
            visible: desk.status !== Loader.Ready
            gradient: Gradient { GradientStop { position: 0; color: "#1b2a3d" } GradientStop { position: 1; color: "#0b1018" } } }
        Loader { id: desk; anchors.fill: parent; source: "Backdrop.qml"; visible: status === Loader.Ready }
        Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.38 * win.open }

        Repeater {
            id: rep; model: box.model
            Item {
                id: card
                readonly property string title: caption
                readonly property var c: thumb.client
                readonly property real ww: c && c.width > 0 ? c.width : (thumb.implicitWidth > 0 ? thumb.implicitWidth : win.width * 0.6)
                readonly property real wh: c && c.height > 0 ? c.height : (thumb.implicitHeight > 0 ? thumb.implicitHeight : win.height * 0.6)
                readonly property real homeX: c && c.width > 0 ? c.x - win.x + ww / 2 : win.width / 2
                readonly property real homeY: c && c.height > 0 ? c.y - win.y + wh / 2 : win.height / 2
                readonly property bool hiddenHome: !!(c && c.minimized)

                readonly property real raw: win.mod(index - win.cur, win.n)
                readonly property real fly: raw > win.n - 1 ? win.n - raw : 0
                readonly property bool out: fly > 0 && fly < 0.6
                readonly property real d: fly === 0 ? raw : (out ? -fly / 0.6 : win.n - 1)
                readonly property real fade: fly === 0 ? 1 : (out ? 1 - fly / 0.6 : (fly - 0.6) / 0.4)

                readonly property real o: win.open
                readonly property real fit: Math.min(0.62, win.width * 0.56 / ww, win.height * 0.60 / wh)
                readonly property real s: 1 + (fit - 1) * o
                readonly property real a: win.tilt * o
                readonly property real dist: d * win.gapZ
                readonly property real px: homeX - win.vx + (win.width * 0.13 - dist * Math.sin(win.tilt) - (homeX - win.vx)) * o
                readonly property real py: homeY - win.vy + (win.height * 0.15 - dist * 0.17 - (homeY - win.vy)) * o
                readonly property real pz: -dist * Math.cos(win.tilt) * o

                width: ww + 4; height: wh + 4
                z: !box.visible && win.open < 0.4 ? (d < 0.5 ? 1000 : 500 - index) : 500 - d
                opacity: fade * (hiddenHome ? o : 1)
                visible: opacity > 0.004
                layer.enabled: true; layer.smooth: true
                transform: Matrix4x4 {
                    readonly property real cs: Math.cos(card.a) * card.s
                    readonly property real k: Math.sin(card.a) * card.s / win.cam
                    readonly property real w0: 1 - card.pz / win.cam - k * card.width / 2
                    matrix: Qt.matrix4x4(
                        cs + win.vx * k, 0, 0, card.px - cs * card.width / 2 + win.vx * w0,
                        win.vy * k, card.s, 0, card.py - card.s * card.height / 2 + win.vy * w0,
                        0, 0, 1, 0,
                        k, 0, 0, w0)
                }
                KWin.WindowThumbnail { id: thumb; anchors.fill: parent; anchors.margins: 2; wId: windowId }
                MouseArea { anchors.fill: parent; onClicked: box.currentIndex = index }
            }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.92; z: 1000; opacity: win.open
            visible: name.text !== ""
            width: Math.min(name.implicitWidth, parent.width * 0.6) + 36; height: 40; radius: 20; color: "#b3202024"
            Text { id: name; anchors.centerIn: parent; width: parent.width - 36; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
                color: "white"; font.pixelSize: 17; text: rep.count && rep.itemAt(box.currentIndex) ? rep.itemAt(box.currentIndex).title : "" }
        }
        }
    }
}