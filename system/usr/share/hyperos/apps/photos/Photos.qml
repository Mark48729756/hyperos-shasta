import QtQuick
import QtQuick.Window
import "../../ui"

GlassApp {
    id: w
    title: qsTr("Фото"); accent: "#0a84ff"; hint: qsTr("Имя файла"); cur: "all"
    items: { var a = [{t: qsTr("Фото")}, {k: "all", n: qsTr("Медиатека"), i: "photo"}, {k: "fav", n: qsTr("Избранное"), i: "heartf"}]; if (app.albums.length) a.push({t: qsTr("Папки")}); for (var i = 0; i < app.albums.length; i++) a.push({k: app.albums[i].path, n: app.albums[i].name, i: "folder"}); return a }
    property real cell: 150; property int rev: 0
    readonly property var groups: { rev; app.albums; return app.months(q !== "" ? "all" : cur, q) }
    readonly property int count: { var n = 0; for (var i = 0; i < groups.length; i++) n += groups[i].items.length; return n }
    Connections { target: app; function onFavChanged() { w.rev++ } function onShow(l, i) { v.open(l, i, null) } function onToast(s) { tst.text = s; tstA.restart() } }
    onKey: (e) => { if (!v.up) return; e.accepted = true
        if (e.key === Qt.Key_Left) v.step(-1); else if (e.key === Qt.Key_Right || e.key === Qt.Key_Space) v.step(1); else if (e.key === Qt.Key_Escape) v.shut(); else if (e.key === Qt.Key_Delete) v.del()
        else if (e.key === Qt.Key_Plus || e.key === Qt.Key_Equal) v.zoomAt(1.3, v.width / 2, v.height / 2); else if (e.key === Qt.Key_Minus) v.zoomAt(1 / 1.3, v.width / 2, v.height / 2); else if (e.key === Qt.Key_R) v.rot += 90; else if (e.key === Qt.Key_I) v.inf = !v.inf; else if (e.modifiers & Qt.ControlModifier && e.key === Qt.Key_C) app.copy(v.cur.p); else e.accepted = false }

    ListView { id: lib; anchors.fill: parent; model: w.groups; clip: true; cacheBuffer: 900; boundsBehavior: Flickable.StopAtBounds
        header: Item { width: 1; height: 70 } footer: Item { width: 1; height: 80 }
        delegate: Column { id: mon; width: lib.width; readonly property var its: modelData.items; readonly property int cols: Math.max(1, Math.round((width - 24) / w.cell)); readonly property real cw: (width - 24 - (cols - 1) * 3) / cols
            Text { x: 18; height: 42; verticalAlignment: Text.AlignVCenter; text: modelData.title; color: w.fg; font.pixelSize: 17; font.weight: Font.Bold; font.family: "Inter" }
            Item { x: 12; width: mon.width - 24; height: Math.ceil(mon.its.length / mon.cols) * (mon.cw + 3) + 10
                Repeater { model: mon.its
                    Rectangle { id: th; x: (index % mon.cols) * (mon.cw + 3); y: Math.floor(index / mon.cols) * (mon.cw + 3); width: mon.cw; height: mon.cw; color: w.fill; radius: 4
                        Image { id: ti; anchors.fill: parent; source: modelData.u; sourceSize: Qt.size(0, 320); autoTransform: true; asynchronous: true; fillMode: Image.PreserveAspectCrop; clip: true; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 180 } } }
                        Rectangle { anchors.fill: parent; radius: 4; color: "white"; opacity: tm.pressed ? 0.25 : tm.containsMouse ? 0.1 : 0 }
                        Icon { visible: (w.rev, app.isFav(modelData.p)); anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 7; n: "heartf"; sz: 15; c: "white" }
                        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: { var all = []; for (var i = 0; i < w.groups.length; i++) all = all.concat(w.groups[i].items); v.open(all, all.findIndex(x => x.p === modelData.p), th) } } } } } } }
    Column { anchors.centerIn: parent; spacing: 12; visible: w.count === 0
        Icon { anchors.horizontalCenter: parent.horizontalCenter; n: w.cur === "fav" ? "heart" : "photo"; sz: 64; c: w.sub }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: app.busy ? qsTr("Собираю снимки…") : w.q !== "" ? qsTr("Ничего не нашлось") : w.cur === "fav" ? qsTr("Нет избранных снимков") : qsTr("Здесь появятся ваши фото"); color: w.fg; font.pixelSize: 20; font.weight: Font.Bold; font.family: "Inter" }
        Text { anchors.horizontalCenter: parent.horizontalCenter; visible: !app.busy && w.q === "" && w.cur !== "fav"; text: qsTr("Положите снимки в папку «Изображения»"); color: w.sub; font.pixelSize: 13; font.family: "Inter" }
        Rectangle { visible: !app.busy && w.q === "" && w.cur !== "fav"; anchors.horizontalCenter: parent.horizontalCenter; width: 160; height: 36; radius: 18; color: w.accent; Goo {} Text { anchors.centerIn: parent; text: qsTr("Открыть папку"); color: "white"; font.pixelSize: 13; font.weight: Font.DemiBold; font.family: "Inter" } MouseArea { anchors.fill: parent; onClicked: app.openFolder() } } }

    over: [
        GlassBar { x: 14; y: 14; width: ttl.implicitWidth + 36; height: 42; backdrop: w.layerItem; dark: w.dark
            Text { id: ttl; anchors.centerIn: parent; textFormat: Text.StyledText; text: "<b>" + (w.q !== "" ? qsTr("Поиск") : w.cur === "all" ? qsTr("Медиатека") : w.cur === "fav" ? qsTr("Избранное") : (app.albums.find(a => a.path === w.cur) || {name: ""}).name.replace(/</g, "&lt;")) + "</b>  " + w.count; color: w.fg; font.pixelSize: 14; font.family: "Inter" } },
        GlassBar { width: 170; height: 42; x: w.pageW - width - 14; y: 14; backdrop: w.layerItem; dark: w.dark
            Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; n: "photo"; sz: 13; c: w.fg } Icon { anchors.right: parent.right; anchors.rightMargin: 13; anchors.verticalCenter: parent.verticalCenter; n: "photo"; sz: 20; c: w.fg }
            GlassSlider { x: 32; width: parent.width - 72; anchors.verticalCenter: parent.verticalCenter; height: 34; dark: w.dark; accent: w.accent; v: (w.cell - 80) / 240; onMoved: (x) => w.cell = 80 + 240 * x } }
    ]
    top: [
        Item { id: v; anchors.fill: parent; visible: k > 0.001; property bool up: false; property var list: []; property int at: 0; readonly property var cur: list[at] || {p: "", u: "", n: ""}
            property real k: up ? 1 : 0; Behavior on k { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
            property rect from: Qt.rect(width / 2 - 60, height / 2 - 60, 120, 120); property real zm: 1; property real px: 0; property real py: 0; property real rot: 0; property bool inf: false; property var meta: ({})
            Behavior on zm { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } } Behavior on rot { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
            function reset() { zm = 1; px = 0; py = 0; rot = 0; meta = inf ? app.info(cur.p) : {} }
            onInfChanged: if (inf) meta = app.info(cur.p)
            function open(l, i, it) { list = l; at = Math.max(0, i); if (it) { var p = it.mapToItem(v, 0, 0); from = Qt.rect(p.x, p.y, it.width, it.height) } reset(); up = true; w.focusKeys(); strip.positionViewAtIndex(at, ListView.Center) }
            function shut() { if (app.single && app.total === 0) { w.close(); return } zm = 1; px = 0; py = 0; rot = 0; up = false }
            function step(d) { var n = at + d; if (n < 0 || n >= list.length) return; at = n; reset(); strip.positionViewAtIndex(at, ListView.Contain) }
            function del() { if (!app.trash(cur.p)) return; var l = list.slice(); l.splice(at, 1); if (!l.length) { shut(); return } var i = Math.min(at, l.length - 1); list = l; at = i; reset() }
            function zoomAt(f, x, y) { var o = zm, n = Math.max(1, Math.min(12, zm * f)); if (n === o) return; px = (px - (x - width / 2)) * n / o + (x - width / 2); py = (py - (y - height / 2)) * n / o + (y - height / 2); zm = n; if (n === 1) { px = 0; py = 0 } }
            Item { id: stage; anchors.fill: parent
                Rectangle { anchors.fill: parent; radius: w.maxed ? 0 : w.rad; color: w.dark ? "#101013" : "#f3f3f6"; opacity: v.k }
                Item { anchors.fill: parent; clip: true
                    Item { id: box; readonly property real ar: big.implicitHeight > 0 ? big.implicitWidth / big.implicitHeight : 1.5; readonly property bool side: Math.abs(v.rot % 180) > 45; readonly property real aw: v.width - 48; readonly property real ah: v.height - 190
                        readonly property real fw: side ? Math.min(ah, aw * ar) : Math.min(aw, ah * ar, Math.max(big.implicitWidth, 240)); readonly property real fh: fw / ar
                        width: v.from.width + (fw - v.from.width) * v.k; height: v.from.height + (fh - v.from.height) * v.k
                        x: v.from.x + ((v.width - fw) / 2 - v.from.x) * v.k + v.px; y: v.from.y + (72 + (ah - fh) / 2 - v.from.y) * v.k + v.py; scale: v.zm; rotation: v.rot
                        Image { anchors.fill: parent; source: v.cur.u; sourceSize: Qt.size(0, 320); autoTransform: true; fillMode: Image.PreserveAspectCrop; visible: big.status !== Image.Ready }
                        AnimatedImage { id: big; anchors.fill: parent; source: v.cur.u; autoTransform: true; asynchronous: true; fillMode: v.k < 0.99 ? Image.PreserveAspectCrop : Image.PreserveAspectFit; mipmap: true } } } }
            MouseArea { anchors.fill: parent; enabled: v.up; acceptedButtons: Qt.LeftButton; property real sx; property real sy; property bool mv: false
                onPressed: (e) => { sx = e.x - v.px; sy = e.y - v.py; mv = false } onPositionChanged: (e) => { if (v.zm > 1) { v.px = e.x - sx; v.py = e.y - sy; mv = true } }
                onDoubleClicked: (e) => v.zm > 1 ? v.reset() : v.zoomAt(2.5, e.x, e.y); onWheel: (e) => { if (e.angleDelta.y !== 0) v.zoomAt(e.angleDelta.y > 0 ? 1.18 : 1 / 1.18, e.x, e.y) } }
            component VBar: GlassBar { backdrop: stage; dark: w.dark; opacity: v.k }
            GlassTap { x: 16; y: 16; width: 42; height: 42; opacity: v.k; backdrop: stage; dark: w.dark; n: "back"; sz: 18; c: w.fg; tip: qsTr("Назад"); onClicked: v.shut() }
            VBar { width: 252; height: 42; x: v.width - width - 16; y: 16
                Row { anchors.centerIn: parent; spacing: 5
                    TapIcon { n: (w.rev, app.isFav(v.cur.p)) ? "heartf" : "heart"; sz: 19; c: w.fg; on: (w.rev, app.isFav(v.cur.p)); onColor: "#ff375f"; tip: qsTr("В избранное"); onClicked: app.fav(v.cur.p) }
                    TapIcon { n: "rotate"; sz: 18; c: w.fg; tip: qsTr("Повернуть"); onClicked: v.rot += 90 }
                    TapIcon { n: "copy"; sz: 18; c: w.fg; tip: qsTr("Скопировать"); onClicked: app.copy(v.cur.p) }
                    TapIcon { n: "wall"; sz: 18; c: w.fg; tip: qsTr("Сделать обоями"); onClicked: app.wallpaper(v.cur.p) }
                    TapIcon { n: "info"; sz: 19; c: w.fg; on: v.inf; tip: qsTr("Сведения"); onClicked: v.inf = !v.inf }
                    TapIcon { n: "trash"; sz: 19; c: w.fg; tip: qsTr("Удалить"); onClicked: v.del() } } }
            Repeater { model: 2; VBar { width: 42; height: 42; x: index ? v.width - 58 : 16; y: v.height / 2 - 40; visible: index ? v.at < v.list.length - 1 : v.at > 0; TapIcon { anchors.fill: parent; n: index ? "fwd" : "back"; sz: 18; c: w.fg; onClicked: v.step(index ? 1 : -1) } } }
            VBar { id: sbar; visible: v.list.length > 1; height: 66; radius: 20; width: Math.min(v.width - 60, v.list.length * 54 + 14); x: (v.width - width) / 2; y: v.height - height - 18
                ListView { id: strip; anchors.fill: parent; anchors.margins: 8; orientation: ListView.Horizontal; model: v.list; spacing: 4; clip: true; currentIndex: v.at; highlightMoveDuration: 200; cacheBuffer: 300
                    delegate: Item { width: 50; height: 50
                        Image { anchors.fill: parent; anchors.margins: index === v.at ? 0 : 5; Behavior on anchors.margins { NumberAnimation { duration: 160 } } source: modelData.u; sourceSize: Qt.size(0, 100); autoTransform: true; asynchronous: true; fillMode: Image.PreserveAspectCrop; clip: true }
                        MouseArea { anchors.fill: parent; onClicked: { v.at = index; v.reset() } } } } }
            VBar { visible: v.inf; radius: 20; width: 280; height: ic.height + 32; x: v.width - width - 16; y: 70
                Column { id: ic; x: 18; y: 16; width: parent.width - 36; spacing: 8
                    Repeater { model: Object.keys(v.meta); Column { width: ic.width; Text { text: modelData; color: w.sub; font.pixelSize: 11; font.family: "Inter" } Text { width: parent.width; wrapMode: Text.WrapAnywhere; text: v.meta[modelData] || ""; color: w.fg; font.pixelSize: 13; font.family: "Inter" } } } } } },
        Rectangle { id: tst; property alias text: tt.text; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 130; width: tt.implicitWidth + 36; height: 36; radius: 18; color: "#d9202024"; opacity: 0; visible: opacity > 0; Text { id: tt; anchors.centerIn: parent; color: "white"; font.pixelSize: 13; font.family: "Inter" }
            SequentialAnimation { id: tstA; NumberAnimation { target: tst; property: "opacity"; to: 1; duration: 140 } PauseAnimation { duration: 1300 } NumberAnimation { target: tst; property: "opacity"; to: 0; duration: 300 } } }
    ]
}
