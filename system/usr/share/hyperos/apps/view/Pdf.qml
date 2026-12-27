import QtQuick
import QtQuick.Window
import "../../ui"

GlassApp { id: w
    title: app.name || qsTr("Просмотр"); accent: "#e5484d"; hint: qsTr("Найти в документе"); width: 1000; height: 760
    items: w.q !== "" ? [{t: app.hits.length ? qsTr("Найдено на страницах") : qsTr("Ничего не нашлось")}].concat(app.hits.map(h => ({k: "" + h.p, n: h.p + ".  " + h.t, i: "text", b: h.n}))) : app.state === "ok" ? [{t: qsTr("Страниц: ") + app.pages.length}].concat(app.pages.map((x, i) => ({k: "" + (i + 1), n: qsTr("Страница ") + (i + 1), i: "doc"}))) : []
    cur: "" + (at + 1)
    property real zoom: 1; property int at: 0
    onQChanged: app.find(q)
    onPicked: (k) => { list.positionViewAtIndex(parseInt(k) - 1, ListView.Beginning); w.at = parseInt(k) - 1 }
    function setZoom(z) { var i = at, was = zoom; zoom = Math.max(0.4, Math.min(4, z)); if (zoom !== was) Qt.callLater(() => { list.positionViewAtIndex(i, ListView.Beginning); hor.contentX = Math.max(0, (hor.contentWidth - hor.width) / 2) }) }
    onKey: (e) => { var c = e.modifiers & Qt.ControlModifier; e.accepted = true
        if (e.key === Qt.Key_PageDown || e.key === Qt.Key_Space || e.key === Qt.Key_Right) list.positionViewAtIndex(Math.min(list.count - 1, at + 1), ListView.Beginning)
        else if (e.key === Qt.Key_PageUp || e.key === Qt.Key_Left) list.positionViewAtIndex(Math.max(0, at - 1), ListView.Beginning)
        else if (e.key === Qt.Key_Down) list.contentY = Math.min(Math.max(0, list.contentHeight - list.height), list.contentY + 70); else if (e.key === Qt.Key_Up) list.contentY = Math.max(-list.topMargin, list.contentY - 70)
        else if (e.key === Qt.Key_Home) list.positionViewAtBeginning(); else if (e.key === Qt.Key_End) list.positionViewAtEnd()
        else if (c && (e.key === Qt.Key_Equal || e.key === Qt.Key_Plus)) setZoom(zoom * 1.2); else if (c && e.key === Qt.Key_Minus) setZoom(zoom / 1.2); else if (c && e.key === Qt.Key_0) setZoom(1)
        else if (c && e.key === Qt.Key_O) app.pick(); else if (c && e.key === Qt.Key_C) app.copyText(at + 1); else e.accepted = false }
    component T: Text { color: w.fg; font.family: "Inter"; font.pixelSize: 13 }
    Connections { target: app; function onToast(s) { tt.text = s; ta.restart() } function onChanged() { list.positionViewAtBeginning(); w.at = 0; pw.text = "" } }
    Rectangle { anchors.fill: parent; radius: 18; color: w.dark ? "#141416" : "#e9e9ee" }
    DropArea { anchors.fill: parent; onDropped: (d) => { if (d.hasUrls) app.open(d.urls[0].toString()) } }
    Flickable { id: hor; anchors.fill: parent; contentWidth: Math.max(width, list.pw + 40); contentHeight: height; interactive: contentWidth > width; boundsBehavior: Flickable.StopAtBounds; flickableDirection: Flickable.HorizontalFlick
        ListView { id: list; width: hor.contentWidth; height: hor.height; model: app.state === "ok" ? app.pages : []; spacing: 14; topMargin: 70; bottomMargin: 20; cacheBuffer: 1500; boundsBehavior: Flickable.StopAtBounds; reuseItems: false
            readonly property real pw: Math.min(860, hor.width - 40) * w.zoom
            onContentYChanged: { var i = indexAt(width / 2, contentY + Math.min(height / 2, 260)); if (i >= 0) w.at = i }
            delegate: Item { id: pg; width: list.width; height: list.pw * modelData
                readonly property int want: Math.min(3000, Math.ceil(list.pw * Screen.devicePixelRatio / 200) * 200)
                Rectangle { x: (parent.width - width) / 2; width: list.pw; height: parent.height; color: "white"; radius: 3
                    Repeater { model: 3; Rectangle { anchors.fill: parent; anchors.margins: -index - 1; radius: 4 + index; color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.10 - index * 0.03) } }
                    Image { id: a; anchors.fill: parent; smooth: true; mipmap: true; cache: false; asynchronous: true; retainWhileLoading: true; source: "image://pdf/" + app.gen + "/" + (index + 1) + "/" + pg.want }
                    T { anchors.centerIn: parent; visible: a.status === Image.Loading && a.implicitWidth === 0; text: "" + (index + 1); color: "#b0b0b8"; font.pixelSize: 40; font.weight: Font.Bold } } }
            WheelHandler { acceptedModifiers: Qt.ControlModifier; onWheel: (e) => w.setZoom(w.zoom * (e.angleDelta.y > 0 ? 1.12 : 1 / 1.12)) } } }
    Column { anchors.centerIn: parent; spacing: 16; visible: app.state !== "ok"; width: 340
        Icon { anchors.horizontalCenter: parent.horizontalCenter; n: "doc"; sz: 58; c: w.sub }
        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; font.pixelSize: 15; color: w.sub; text: app.state === "locked" ? (app.again ? qsTr("Пароль не подошёл, попробуйте ещё раз") : qsTr("Документ закрыт паролем")) : app.state === "bad" ? qsTr("Файл повреждён или это не PDF") : qsTr("Перетащите PDF сюда или откройте файл") }
        Rectangle { visible: app.state === "locked"; width: parent.width; height: 38; radius: 19; color: w.fill; border.width: 1.5; border.color: w.accent
            TextInput { id: pw; anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; verticalAlignment: TextInput.AlignVCenter; passwordCharacter: "•"; echoMode: TextInput.Password; color: w.fg; font.pixelSize: 14; font.family: "Inter"; clip: true; onAccepted: app.unlock(text); onVisibleChanged: if (visible) forceActiveFocus() } }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: ot.implicitWidth + 44; height: 38; radius: 19; color: w.accent; Goo {} T { id: ot; anchors.centerIn: parent; color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold; text: app.state === "locked" ? qsTr("Открыть") : qsTr("Открыть файл") } MouseArea { anchors.fill: parent; onClicked: app.state === "locked" ? app.unlock(pw.text) : app.pick() } } }
    over: [
        GlassBar { visible: app.state === "ok"; x: (parent.width - width) / 2; y: 12; width: tools.width + 24; height: 44; backdrop: w.layerItem; dark: w.dark
            Row { id: tools; anchors.centerIn: parent; spacing: 4; height: 34
                T { anchors.verticalCenter: parent.verticalCenter; leftPadding: 8; rightPadding: 8; text: (w.at + 1) + " / " + app.pages.length; font.weight: Font.DemiBold; font.features: ({"tnum": 1}) }
                Rectangle { width: 1; height: 20; anchors.verticalCenter: parent.verticalCenter; color: w.line }
                Rectangle { width: 34; height: 34; radius: 17; color: z1.containsMouse ? w.hover : "transparent"; Goo {} Icon { anchors.centerIn: parent; n: "minus"; sz: 17; c: w.fg } MouseArea { id: z1; anchors.fill: parent; hoverEnabled: true; onClicked: w.setZoom(w.zoom / 1.2) } }
                T { width: 48; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; text: Math.round(w.zoom * 100) + " %"; MouseArea { anchors.fill: parent; onClicked: w.setZoom(1) } }
                Rectangle { width: 34; height: 34; radius: 17; color: z2.containsMouse ? w.hover : "transparent"; Goo {} Icon { anchors.centerIn: parent; n: "plus"; sz: 17; c: w.fg } MouseArea { id: z2; anchors.fill: parent; hoverEnabled: true; onClicked: w.setZoom(w.zoom * 1.2) } }
                Rectangle { width: 1; height: 20; anchors.verticalCenter: parent.verticalCenter; color: w.line }
                TapIcon { n: "text"; c: w.fg; tip: qsTr("Скопировать текст страницы"); onClicked: app.copyText(w.at + 1) }
                TapIcon { n: "folder"; c: w.fg; tip: qsTr("Открыть файл"); onClicked: app.pick() }
                Rectangle { width: pf.implicitWidth + 22; height: 34; radius: 17; color: z3.containsMouse ? w.hover : "transparent"; Goo {} T { id: pf; anchors.centerIn: parent; text: qsTr("Печать") } MouseArea { id: z3; anchors.fill: parent; hoverEnabled: true; onClicked: app.browser() } } } },
        Rectangle { id: tst; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 56; width: tt.implicitWidth + 36; height: 38; radius: 19; color: "#e6202024"; opacity: 0; visible: opacity > 0; Text { id: tt; anchors.centerIn: parent; color: "white"; font.pixelSize: 13; font.family: "Inter" }
            SequentialAnimation { id: ta; NumberAnimation { target: tst; property: "opacity"; to: 1; duration: 140 } PauseAnimation { duration: 2200 } NumberAnimation { target: tst; property: "opacity"; to: 0; duration: 300 } } } ]
}
