import QtQuick
import QtQuick.Window
import "../../ui"

GlassApp { id: w
    title: qsTr("Диспетчер задач"); accent: "#30b650"; hint: qsTr("Поиск"); cur: "apps"; width: 980; height: 660
    items: [{k: "apps", n: qsTr("Программы"), i: "star"}, {k: "mine", n: qsTr("Мои процессы"), i: "person"}, {k: "all", n: qsTr("Все процессы"), i: "list"}]
    onPicked: (k) => { app.section(k); list.contentY = 0 }
    component T: Text { color: w.fg; font.family: "Inter"; font.pixelSize: 13; elide: Text.ElideRight }
    Connections { target: app; function onToast(s) { tt.text = s; ta.restart() } }

    Row { id: top4; x: 18; y: 18; width: parent.width - 36; spacing: 12
        Repeater { model: [{k: "cpu", n: qsTr("Процессор"), c: "#0a84ff"}, {k: "mem", n: qsTr("Память"), c: "#30b650"}, {k: "disk", n: qsTr("Диск"), c: "#ff9f0a"}, {k: "net", n: qsTr("Сеть"), c: "#bf5af2"}]
            Rectangle { id: card; readonly property var m: modelData; width: (top4.width - 36) / 4; height: 116; radius: 18; color: w.fill; clip: true
                T { x: 14; y: 12; text: card.m.n; color: w.sub; font.pixelSize: 12 }
                T { x: 14; y: 28; width: parent.width - 24; font.pixelSize: 22; font.weight: Font.Bold; text: card.m.k === "cpu" ? app.sum.cpu + " %" : card.m.k === "mem" ? app.sum.mem + " %" : app.sum[card.m.k] }
                T { visible: card.m.k === "mem"; anchors.right: parent.right; anchors.rightMargin: 12; y: 12; color: w.sub; font.pixelSize: 11; text: app.sum.used + " / " + app.sum.total }
                Canvas { id: cv; x: 0; y: 62; width: parent.width; height: 54; Connections { target: app; function onChanged() { cv.requestPaint() } }
                    onPaint: { var c = getContext("2d"), R = card.radius, h = app.history(card.m.k), n = h.length, mx = card.m.k === "cpu" || card.m.k === "mem" ? 1 : Math.max(2e5, Math.max.apply(null, h)), X = (i) => i * width / (n - 1), Y = (v) => height - 4 - Math.min(1, v / mx) * (height - 10); c.reset()
                        c.beginPath(); c.moveTo(0, 0); c.lineTo(width, 0); c.lineTo(width, height - R); c.arcTo(width, height, width - R, height, R); c.lineTo(R, height); c.arcTo(0, height, 0, height - R, R); c.closePath(); c.clip()
                        c.beginPath(); c.moveTo(0, height); for (var i = 0; i < n; i++) c.lineTo(X(i), Y(h[i])); c.lineTo(width, height); c.closePath(); c.globalAlpha = 0.18; c.fillStyle = card.m.c; c.fill()
                        c.globalAlpha = 1; c.beginPath(); for (i = 0; i < n; i++) i ? c.lineTo(X(i), Y(h[i])) : c.moveTo(X(i), Y(h[i])); c.lineWidth = 2; c.lineJoin = "round"; c.strokeStyle = card.m.c; c.stroke() } } } } }
    Item { id: hd; x: 18; y: 148; width: parent.width - 36; height: 28
        component H: T { property string k; color: app.sort === k ? w.fg : w.sub; font.pixelSize: 12; font.weight: app.sort === k ? Font.DemiBold : Font.Normal; height: 28; verticalAlignment: Text.AlignVCenter; MouseArea { anchors.fill: parent; onClicked: app.setSort(parent.k) } }
        H { x: 52; k: "name"; text: qsTr("Имя") } H { x: hd.width - 320; width: 90; horizontalAlignment: Text.AlignRight; k: "cpu"; text: qsTr("Процессор") } H { x: hd.width - 220; width: 90; horizontalAlignment: Text.AlignRight; k: "mem"; text: qsTr("Память") }
        Rectangle { y: 28; width: parent.width; height: 1; color: w.line } }
    ListView { id: list; x: 10; y: 178; width: parent.width - 20; height: parent.height - y - 6; clip: true; boundsBehavior: Flickable.StopAtBounds; reuseItems: true
        property var shown: w.q === "" ? app.rows : app.rows.filter(r => r.name.toLowerCase().indexOf(w.q) >= 0)
        onShownChanged: { var y0 = contentY; model = shown; contentY = Math.min(y0, Math.max(0, contentHeight - height)) }
        delegate: Item { id: rw; width: list.width; height: 44; readonly property var r: modelData
            Rectangle { anchors.fill: parent; anchors.margins: 1; radius: 12; color: hv.hovered ? w.hover : "transparent" } HoverHandler { id: hv }
            Image { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; visible: rw.r.icon !== ""; source: visible ? "image://theme/" + rw.r.icon : ""; sourceSize: Qt.size(56, 56); mipmap: true }
            Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; radius: 9; color: w.fill; visible: rw.r.icon === ""; Icon { anchors.centerIn: parent; n: "code"; sz: 15; c: w.sub } }
            T { x: 60; y: rw.r.sub === "" ? 14 : 6; width: parent.width - 410; text: rw.r.name; font.weight: Font.DemiBold }
            T { x: 60; y: 23; width: parent.width - 410; visible: rw.r.sub !== ""; text: rw.r.sub; color: w.sub; font.pixelSize: 11 }
            T { x: parent.width - 320 - 8; width: 90; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: rw.r.cpuT; color: rw.r.cpu > 25 ? "#ff9f0a" : w.fg }
            T { x: parent.width - 220 - 8; width: 90; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: rw.r.memT }
            Rectangle { visible: rw.r.own; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; width: 104; height: 28; radius: 14; color: rw.r.again ? "#ff453a" : w.fill; Goo {}
                T { anchors.centerIn: parent; text: rw.r.again ? qsTr("Принудительно") : qsTr("Завершить"); color: rw.r.again ? "white" : "#ff453a"; font.pixelSize: 12; font.weight: Font.DemiBold } MouseArea { anchors.fill: parent; onClicked: app.stop(rw.r.id) } } } }
    T { anchors.centerIn: list; visible: list.count === 0; text: w.q !== "" ? qsTr("Ничего не нашлось") : qsTr("Программы не запущены"); color: w.sub; font.pixelSize: 15 }
    over: [ Rectangle { id: tst; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 56; width: tt.implicitWidth + 36; height: 38; radius: 19; color: "#e6202024"; opacity: 0; visible: opacity > 0; Text { id: tt; anchors.centerIn: parent; color: "white"; font.pixelSize: 13; font.family: "Inter" }
        SequentialAnimation { id: ta; NumberAnimation { target: tst; property: "opacity"; to: 1; duration: 140 } PauseAnimation { duration: 2200 } NumberAnimation { target: tst; property: "opacity"; to: 0; duration: 300 } } } ]
}
