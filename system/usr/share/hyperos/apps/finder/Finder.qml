import QtQuick
import QtQuick.Window
import "../../ui"

Window {
    id: win
    width: 1060; height: 680; minimumWidth: 760; minimumHeight: 460
    visible: true; title: picking ? (pk.title || qsTr("Выберите файл")) : qsTr("Проводник"); color: "transparent"
    readonly property var pk: backend.picker; readonly property bool picking: pk.mode !== undefined; readonly property int pickH: picking ? 58 : 0
    flags: Qt.Window | Qt.FramelessWindowHint

    property bool dark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
    readonly property color fg: dark ? "#f2f2f5" : "#1d1d1f"
    readonly property color sub: dark ? "#a0a0a8" : "#6e6e73"
    readonly property color hair: dark ? "#33ffffff" : "#1f000000"
    readonly property color accent: "#0a6cff"
    readonly property color pane: dark ? "#ff1f1f23" : "#fffbfbfd"
    readonly property color selBg: dark ? "#4d0a6cff" : "#330a6cff"
    readonly property int sideW: 216
    readonly property int tbH: 56
    property var ents: backend.entries
    property var selected: []
    property int lastIdx: -1
    property string renaming: ""
    property int iconPx: 84
    property string toastText: ""
    property var infoData: ({})
    property var colPaths: [backend.path]
    function isSel(p) { return selected.indexOf(p) >= 0 }
    function pathOf(i) { return ents[i] ? ents[i].path : "" }
    function pick(idx, mods) {
        var e = ents[idx]; if (!e) return
        if (mods & Qt.ControlModifier) { var s = selected.slice(), k = s.indexOf(e.path); if (k >= 0) s.splice(k, 1); else s.push(e.path); selected = s }
        else if ((mods & Qt.ShiftModifier) && lastIdx >= 0) { var a = Math.min(lastIdx, idx), b = Math.max(lastIdx, idx), r = []; for (var i = a; i <= b; i++) r.push(ents[i].path); selected = r; return }
        else selected = [e.path]
        lastIdx = idx
    }
    function selEntries() { var o = []; for (var i = 0; i < ents.length; i++) if (isSel(ents[i].path)) o.push(ents[i]); return o }
    function iconSrc(e) { return e.kind === "app" ? "image://theme/" + e.icon : e.kind === "dir" ? "image://fi/" + (backend.inTrash ? "trash/" : "dir/") : e.arc ? "image://fi/arc/" : e.img ? "file://" + e.path : "image://fi/file/" + e.ext }
    function startRename(p) { if (p && !backend.inTrash && !backend.inApps && !backend.inArc) renaming = p }
    function commitRename(p, text) {
        renaming = ""
        if (text !== "" && backend.rename(p, text)) selected = [p.substring(0, p.lastIndexOf("/") + 1) + text.trim()]
    }
    function move(d, cols) {
        if (!ents.length) return
        var i = lastIdx < 0 ? (d > 0 ? -1 : ents.length) : lastIdx
        var j = Math.max(0, Math.min(ents.length - 1, i + (Math.abs(d) === 1 ? d : d * cols)))
        selected = [ents[j].path]; lastIdx = j
    }
    function colChoose(ci, e) {
        selected = [e.path]
        if (e.kind === "dir") { colSelFile = ({col: -1, path: ""}); colPaths = colPaths.slice(0, ci + 1).concat([e.path]) }
        else { colSelFile = ({col: ci, path: e.path}); colPaths = colPaths.slice(0, ci + 1) }
    }
    function uriList(paths) { var o = []; for (var i = 0; i < paths.length; i++) o.push(backend.url(paths[i])); return o.join("\r\n") }
    function toPaths(urls) { var o = []; for (var i = 0; i < urls.length; i++) { var u = urls[i].toString(); o.push(u.indexOf("hyperarc:") === 0 ? "arc:" + decodeURIComponent(u.slice(9)) : decodeURIComponent(u.replace("file://", ""))) }; return o }
    function dropOn(d, target) { if (d.hasUrls) backend.moveInto(toPaths(d.urls), target, d.proposedAction === Qt.CopyAction) }
    Connections { target: backend
        function onChanged() { var keep = []; for (var i = 0; i < ents.length; i++) if (isSel(ents[i].path)) keep.push(ents[i].path); selected = keep; if (colPaths[0] !== backend.path) colPaths = [backend.path] }
        function onToast(t) { toastText = t; toastTimer.restart() }
        function onMade(l) { win.selected = l }
        function onNeedPassword(n, again) { askPw.wrong = again; askPw.name = n; pwIn.text = ""; askPw.visible = true; pwIn.forceActiveFocus() } }
    onEntsChanged: lastIdx = -1

    readonly property bool maxed: visibility === Window.Maximized || visibility === Window.FullScreen
    readonly property int rad: maxed ? 1 : 24
    function area() { blur.setArea(0, 0, width, height, rad, 14); blurT.restart() }
    onWidthChanged: area(); onHeightChanged: area(); onRadChanged: area(); Component.onCompleted: area()
    Timer { id: blurT; interval: 250; onTriggered: blur.setBlur(0, 0, win.width, win.height, win.rad) }
    GlassMark { visible: blur.fx; win: frame.parent; pr: win.rad; px: 0; py: 0; pw: frame.width; ph: frame.height }
    Rectangle { id: frame; anchors.fill: parent; radius: win.maxed ? 0 : win.rad; border.width: win.maxed ? 0 : 1; border.color: win.dark ? "#3dffffff" : "#80ffffff"
        color: blur.fx ? (win.dark ? "#c71c1c22" : "#99f2f2f7") : (win.dark ? "#f0202024" : "#f2f4f4f8") }

    Item { id: viewLayer; x: win.sideW + 16; y: 0; width: parent.width - x - 8; height: parent.height - 8
        Rectangle { id: viewBg; x: 0; y: 8; width: parent.width; height: parent.height - 8 - 34 - win.pickH; radius: 16; color: win.pane; border.width: 1; border.color: win.hair }
        Item { id: viewArea; x: 0; y: 8; width: parent.width; height: viewBg.height; clip: true
            DropArea { anchors.fill: parent; keys: ["text/uri-list"]; onDropped: (d) => { if (!backend.inApps) win.dropOn(d, backend.path) } }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; z: -1
                onClicked: (m) => { win.selected = []; win.renaming = ""; keys.forceActiveFocus(); if (m.button === Qt.RightButton) ctx.openAt(m.x + viewLayer.x, m.y + viewLayer.y + 8, true) } }

            GridView { id: grid; anchors.fill: parent; anchors.topMargin: win.tbH - 8; anchors.margins: 10; anchors.bottomMargin: 6
                visible: backend.view === "icons"; clip: true; model: win.ents; cellWidth: win.iconPx + 34; cellHeight: win.iconPx + 44; boundsBehavior: Flickable.StopAtBounds
                topMargin: 0
                delegate: Item { id: cell; width: grid.cellWidth; height: grid.cellHeight
                    property var e: modelData
                    Rectangle { anchors.fill: parent; anchors.margins: 3; radius: 12; color: win.isSel(e.path) ? win.selBg : (dz.containsDrag ? "#330a6cff" : "transparent") }
                    Item { id: ic; width: win.iconPx; height: win.iconPx; anchors.horizontalCenter: parent.horizontalCenter; y: 8
                        Image { anchors.fill: parent; fillMode: Image.PreserveAspectFit; asynchronous: true; smooth: true; sourceSize: Qt.size(256, 256); source: win.iconSrc(e) }
                        Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction | Qt.MoveAction; Drag.proposedAction: Qt.MoveAction
                        Drag.active: ma.drag.active; Drag.mimeData: ({ "text/uri-list": win.uriList(win.isSel(e.path) ? win.selected : [e.path]) }) }
                    Item { id: lblBox; anchors.horizontalCenter: parent.horizontalCenter; y: ic.y + ic.height + 6; width: parent.width - 10; height: 32
                        Rectangle { visible: win.renaming !== e.path; anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(lbl.implicitWidth + 12, parent.width); height: lbl.implicitHeight + 4; radius: 7
                            color: win.isSel(e.path) ? win.accent : "transparent"
                            Text { id: lbl; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 8); text: e.name; elide: Text.ElideMiddle; wrapMode: Text.NoWrap; horizontalAlignment: Text.AlignHCenter
                                font.pixelSize: 12; font.family: "Inter"; color: win.isSel(e.path) ? "white" : win.fg } }
                        RenameField { visible: win.renaming === e.path; width: parent.width; entry: e } }
                    MouseArea { id: ma; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; drag.target: ic; drag.threshold: 12; enabled: win.renaming !== e.path
                        onPressed: (m) => { keys.forceActiveFocus(); if (!win.isSel(e.path) || (m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) win.pick(index, m.modifiers) }
                        onClicked: (m) => { if (m.button === Qt.RightButton) { if (!win.isSel(e.path)) win.pick(index, 0); ctx.openAt(cell.mapToItem(win.contentItem, m.x, m.y).x, cell.mapToItem(win.contentItem, m.x, m.y).y, false) } }
                        onDoubleClicked: (m) => { if (m.button === Qt.LeftButton) backend.open(e.path) }
                        onReleased: { ic.x = 0; ic.y = 8; ic.x = (cell.width - ic.width) / 2 } }
                    DropArea { id: dz; anchors.fill: parent; keys: ["text/uri-list"]; enabled: e.kind === "dir" || backend.inTrash; onDropped: (d) => { win.dropOn(d, e.path); d.accept() } } } }

            Item { id: listV; anchors.fill: parent; anchors.topMargin: win.tbH - 8; visible: backend.view === "list"
                Row { id: lh; x: 14; width: parent.width - 28; height: 26
                    Repeater { model: [{k: "name", t: qsTr("Имя"), w: 0.46}, {k: "date", t: qsTr("Дата изменения"), w: 0.24}, {k: "size", t: qsTr("Размер"), w: 0.12}, {k: "kind", t: qsTr("Вид"), w: 0.18}]
                        Item { width: lh.width * modelData.w; height: lh.height
                            Icon { x: hdT.x + hdT.implicitWidth + 6; anchors.verticalCenter: parent.verticalCenter; visible: backend.sortKey === modelData.k; n: backend.asc ? "up" : "dn"; sz: 11; c: win.sub }
                Text { id: hdT; x: modelData.k === "name" ? 30 : 4; anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: win.sub; font.pixelSize: 12; font.family: "Inter"; font.weight: Font.Medium }
                            MouseArea { anchors.fill: parent; onClicked: backend.setSort(modelData.k) } } } }
                Rectangle { y: lh.height; x: 14; width: parent.width - 28; height: 1; color: win.hair }
                ListView { id: lv; y: lh.height + 1; width: parent.width; height: parent.height - y; model: win.ents; clip: true; boundsBehavior: Flickable.StopAtBounds
                    delegate: Item { id: row; width: lv.width; height: 30; property var e: modelData
                        Rectangle { x: 8; width: parent.width - 16; height: parent.height; radius: 8; color: win.isSel(e.path) ? win.selBg : (dzr.containsDrag ? "#330a6cff" : (index % 2 ? (win.dark ? "#0dffffff" : "#08000000") : "transparent")) }
                        Row { x: 14; width: parent.width - 28; height: parent.height
                            Item { width: lh.width * 0.46; height: parent.height
                                Image { id: rim; x: 2; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize: Qt.size(64, 64); source: win.iconSrc(e)
                                    Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction | Qt.MoveAction; Drag.proposedAction: Qt.MoveAction
                                    Drag.active: mar.drag.active; Drag.mimeData: ({ "text/uri-list": win.uriList(win.isSel(e.path) ? win.selected : [e.path]) }) }
                                Text { visible: win.renaming !== e.path; x: 30; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 36; text: e.name; elide: Text.ElideMiddle; color: win.fg; font.pixelSize: 13; font.family: "Inter" }
                                RenameField { visible: win.renaming === e.path; x: 28; width: parent.width - 34; entry: e; flat: true } }
                            Text { width: lh.width * 0.24; anchors.verticalCenter: parent.verticalCenter; text: e.date; color: win.sub; font.pixelSize: 12; font.family: "Inter"; elide: Text.ElideRight }
                            Text { width: lh.width * 0.12; anchors.verticalCenter: parent.verticalCenter; text: e.sizeText; color: win.sub; font.pixelSize: 12; font.family: "Inter" }
                            Text { width: lh.width * 0.18; anchors.verticalCenter: parent.verticalCenter; text: e.type; color: win.sub; font.pixelSize: 12; font.family: "Inter"; elide: Text.ElideRight } }
                        MouseArea { id: mar; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; drag.target: rim; drag.threshold: 12; enabled: win.renaming !== e.path
                            onPressed: (m) => { keys.forceActiveFocus(); if (!win.isSel(e.path) || (m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) win.pick(index, m.modifiers) }
                            onClicked: (m) => { if (m.button === Qt.RightButton) { if (!win.isSel(e.path)) win.pick(index, 0); var p = row.mapToItem(win.contentItem, m.x, m.y); ctx.openAt(p.x, p.y, false) } }
                            onDoubleClicked: (m) => { if (m.button === Qt.LeftButton) backend.open(e.path) }
                            onReleased: { rim.x = 2; rim.y = (30 - 22) / 2 } }
                        DropArea { id: dzr; anchors.fill: parent; keys: ["text/uri-list"]; enabled: e.kind === "dir"; onDropped: (d) => { win.dropOn(d, e.path); d.accept() } } } } }

            Flickable { id: colF; anchors.fill: parent; anchors.topMargin: win.tbH - 8; visible: backend.view === "columns"; contentWidth: colRow.width; contentHeight: height; clip: true; boundsBehavior: Flickable.StopAtBounds
                onContentWidthChanged: contentX = Math.max(0, contentWidth - width)
                Row { id: colRow; height: parent.height
                    Repeater { model: win.colPaths.length
                        Item { id: col; width: 232; height: colRow.height; property int ci: index
                            property var items: { backend.entries; return backend.listDir(win.colPaths[ci]) }
                            property string chosen: ci + 1 < win.colPaths.length ? win.colPaths[ci + 1] : (win.colSelFile.col === ci ? win.colSelFile.path : "")
                            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: win.hair }
                            ListView { anchors.fill: parent; anchors.margins: 6; anchors.rightMargin: 7; model: col.items; clip: true; boundsBehavior: Flickable.StopAtBounds
                                delegate: Item { width: ListView.view.width; height: 28; property var e: modelData
                                    Rectangle { anchors.fill: parent; radius: 7; color: col.chosen === e.path ? (col.ci === win.colPaths.length - 1 ? win.accent : (win.dark ? "#55808088" : "#33808088")) : "transparent" }
                                    Image { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize: Qt.size(48, 48); source: win.iconSrc(e) }
                                    Text { x: 30; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 52; text: e.name; elide: Text.ElideMiddle; font.pixelSize: 13; font.family: "Inter"
                                        color: col.chosen === e.path && col.ci === win.colPaths.length - 1 ? "white" : win.fg }
                                    Icon { visible: e.kind === "dir"; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; n: "fwd"; sz: 11
                                        c: col.chosen === e.path && col.ci === win.colPaths.length - 1 ? "white" : win.sub }
                                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onClicked: (m) => { keys.forceActiveFocus(); var p = mapToItem(win.contentItem, m.x, m.y); win.colChoose(col.ci, e)
                                            if (m.button === Qt.RightButton) ctx.openAt(p.x, p.y, false) }
                                        onDoubleClicked: backend.open(e.path) } } } } }
                    Item { id: prevCol; visible: win.colSelFile.col >= 0; width: 300; height: colRow.height
                        property var d: win.colSelFile.path !== "" ? backend.info(win.colSelFile.path) : ({})
                        Column { anchors.centerIn: parent; width: parent.width - 32; spacing: 10
                            Image { anchors.horizontalCenter: parent.horizontalCenter; width: 150; height: 150; fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize: Qt.size(512, 512)
                                source: win.colSelFile.path === "" ? "" : (/\.(png|jpe?g|gif|webp|bmp|svg|tiff?|avif)$/i.test(win.colSelFile.path) ? "file://" + win.colSelFile.path : "image://fi/file/" + win.colSelFile.path.split(".").pop()) }
                            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: prevCol.d.name || ""; color: win.fg; font.pixelSize: 14; font.weight: Font.DemiBold; font.family: "Inter" }
                            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: (prevCol.d.kind || "") + " \u2014 " + (prevCol.d.size || "").split(" (")[0]; color: win.sub; font.pixelSize: 12; font.family: "Inter" }
                            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: qsTr("Изменён: ") + (prevCol.d.modified || ""); color: win.sub; font.pixelSize: 12; font.family: "Inter" } } } } }

            Item { id: gal; anchors.fill: parent; anchors.topMargin: win.tbH - 8; visible: backend.view === "gallery"
                property var cur: { var s = win.selEntries(); return s.length ? s[0] : (win.ents.length ? win.ents[0] : null) }
                Item { id: bigBox; x: 12; y: 6; width: parent.width - 24; height: parent.height - 150
                    Image { anchors.fill: parent; anchors.margins: 8; fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize: Qt.size(1400, 1400); source: gal.cur ? win.iconSrc(gal.cur) : "" } }
                Text { x: 12; width: parent.width - 24; y: bigBox.height + 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle; text: gal.cur ? gal.cur.name + "  \u00b7  " + gal.cur.sizeText + "  \u00b7  " + gal.cur.type : ""; color: win.sub; font.pixelSize: 12; font.family: "Inter" }
                ListView { id: strip; x: 12; y: parent.height - 112; width: parent.width - 24; height: 104; orientation: ListView.Horizontal; spacing: 8; model: win.ents; clip: true; boundsBehavior: Flickable.StopAtBounds
                    delegate: Item { width: 96; height: 100; property var e: modelData
                        Rectangle { anchors.fill: parent; radius: 12; color: "transparent"; border.width: win.isSel(e.path) ? 3 : 0; border.color: win.accent }
                        Image { anchors.fill: parent; anchors.margins: 8; fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize: Qt.size(192, 192); source: win.iconSrc(e) }
                        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onPressed: win.pick(index, 0); onDoubleClicked: backend.open(e.path)
                            onClicked: (m) => { if (m.button === Qt.RightButton) { var p = mapToItem(win.contentItem, m.x, m.y); ctx.openAt(p.x, p.y, false) } } } } } }

            Text { visible: win.ents.length === 0; anchors.centerIn: parent; text: backend.reading ? qsTr("Читаю архив…") : backend.blind ? qsTr("Архив закрыт паролем") : backend.inTrash ? qsTr("Корзина пуста") : qsTr("Папка пуста"); color: win.sub; font.pixelSize: 15; font.family: "Inter" }
        }
        Item { id: pathBar; x: 14; y: parent.height - 30 - win.pickH; width: parent.width - 28; height: 26
            Row { id: crumbRow; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Repeater { model: backend.crumbs
                    Row { spacing: 2
                        Icon { visible: index > 0; anchors.verticalCenter: parent.verticalCenter; n: "fwd"; sz: 9; c: win.sub }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.name; color: index === backend.crumbs.length - 1 ? win.fg : win.sub; font.pixelSize: 12; font.family: "Inter"
                            MouseArea { anchors.fill: parent; onClicked: backend.go(modelData.path) } } } } }
            Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: backend.status; color: win.sub; font.pixelSize: 12; font.family: "Inter" } }
    }

    Rectangle { id: unp; visible: backend.inArc && !backend.reading && !jobBar.visible && !win.picking; z: 9; x: win.sideW + 16 + (viewLayer.width - width) / 2; y: parent.height - 34 - 8 - 58; width: ut.implicitWidth + 44; height: 42; radius: 21; color: win.accent; Goo {}
        Text { id: ut; anchors.centerIn: parent; text: win.selected.length ? qsTr("Распаковать выбранное") : qsTr("Распаковать всё"); color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold; font.family: "Inter" }
        MouseArea { anchors.fill: parent; onClicked: backend.extract(win.selected) } }
    Rectangle { id: jobBar; visible: backend.job.on; z: 9; x: win.sideW + 16 + (viewLayer.width - width) / 2; y: parent.height - 34 - 8 - 72 - win.pickH; width: 380; height: 58; radius: 20; color: win.dark ? "#f22c2c33" : "#f7ffffff"; border.width: 1; border.color: win.hair
        Text { x: 18; y: 11; width: parent.width - 70; elide: Text.ElideMiddle; text: backend.job.text; color: win.fg; font.pixelSize: 13; font.weight: Font.DemiBold; font.family: "Inter" }
        Rectangle { x: 18; y: 37; width: parent.width - 72; height: 6; radius: 3; color: win.dark ? "#33ffffff" : "#1f000000"; clip: true
            Rectangle { id: jf; readonly property bool free: backend.job.p < 0; height: 6; radius: 3; color: win.accent; width: free ? parent.width * 0.3 : Math.max(6, parent.width * backend.job.p); x: free ? (parent.width + width) * jt - width : 0; property real jt: 0
                NumberAnimation on jt { from: 0; to: 1; duration: 1100; loops: Animation.Infinite; running: jobBar.visible && jf.free } } }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; radius: 14; color: win.dark ? "#33ffffff" : "#14000000"; Goo {} Text { anchors.centerIn: parent; text: "\u00d7"; color: win.fg; font.pixelSize: 17 } MouseArea { anchors.fill: parent; onClicked: backend.cancelJob() } } }
    Item { id: askPw; property string name: ""; property bool wrong: false; anchors.fill: parent; visible: false; z: 65
        function ok() { if (pwIn.text === "") return; visible = false; backend.password(pwIn.text); keys.forceActiveFocus() }
        MouseArea { anchors.fill: parent; onClicked: { askPw.visible = false; askPw.name = ""; keys.forceActiveFocus() } }
        Rectangle { anchors.centerIn: parent; width: 360; height: 176; radius: 22; color: win.dark ? "#f2262630" : "#f7ffffff"; border.width: 1; border.color: win.hair; MouseArea { anchors.fill: parent }
            Text { x: 24; y: 22; width: parent.width - 48; elide: Text.ElideMiddle; text: askPw.name; color: win.fg; font.pixelSize: 16; font.weight: Font.Bold; font.family: "Inter" }
            Text { x: 24; y: 46; width: parent.width - 48; text: askPw.wrong ? qsTr("Пароль не подошёл, попробуйте ещё раз") : qsTr("Архив закрыт паролем"); color: askPw.wrong ? "#ff453a" : win.sub; font.pixelSize: 13; font.family: "Inter" }
            Rectangle { x: 24; y: 74; width: parent.width - 48; height: 36; radius: 18; color: win.dark ? "#26ffffff" : "#0f000000"; border.width: 1.5; border.color: win.accent
                TextInput { id: pwIn; anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; verticalAlignment: TextInput.AlignVCenter; passwordCharacter: "•"; echoMode: TextInput.Password; color: win.fg; font.pixelSize: 14; font.family: "Inter"; clip: true; onAccepted: askPw.ok(); Keys.onEscapePressed: { askPw.visible = false; askPw.name = ""; keys.forceActiveFocus() } } }
            Rectangle { anchors.right: parent.right; anchors.rightMargin: 24; y: 124; width: Math.max(130, po.implicitWidth + 36); height: 36; radius: 18; color: win.accent; opacity: pwIn.text === "" ? 0.45 : 1; Goo {} Text { id: po; anchors.centerIn: parent; text: qsTr("Распаковать"); color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold; font.family: "Inter" } MouseArea { anchors.fill: parent; onClicked: askPw.ok() } } } }

    Item { id: pickBar; visible: win.picking; x: win.sideW + 16; y: parent.height - win.pickH - 6; width: parent.width - x - 14; height: win.pickH; z: 8
        property bool sure: false; property int all: -1
        function go() { var r = backend.choose(win.selected, pn.text, sure); if (r === "exists") sure = true }
        Rectangle { visible: win.pk.mode === "save"; x: 4; anchors.verticalCenter: parent.verticalCenter; width: parent.width - pb.width - 26; height: 38; radius: 19; color: win.dark ? "#26ffffff" : "#ffffff"; border.width: pn.activeFocus ? 1.5 : 1; border.color: pn.activeFocus ? win.accent : win.hair
            TextInput { id: pn; anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; verticalAlignment: TextInput.AlignVCenter; text: win.pk.name || ""; color: win.fg; font.family: "Inter"; font.pixelSize: 14; clip: true; selectByMouse: true; onTextEdited: pickBar.sure = false; onAccepted: pickBar.go()
                Component.onCompleted: if (win.pk.mode === "save") { forceActiveFocus(); var d = text.lastIndexOf("."); select(0, d > 0 ? d : text.length) } } }
        Row { visible: win.pk.mode !== "save"; x: 4; anchors.verticalCenter: parent.verticalCenter; spacing: 8
            Rectangle { visible: (win.pk.names || []).length > 0; width: ft.implicitWidth + 30; height: 34; radius: 17; color: win.dark ? "#26ffffff" : "#14000000"; Goo {}
                Text { id: ft; anchors.centerIn: parent; text: win.pk.cur >= 0 ? win.pk.names[win.pk.cur] : qsTr("Все файлы"); color: win.fg; font.family: "Inter"; font.pixelSize: 13 }
                MouseArea { anchors.fill: parent; onClicked: backend.setFilter(win.pk.cur + 1 < win.pk.names.length ? win.pk.cur + 1 : -1) } }
            Text { anchors.verticalCenter: parent.verticalCenter; visible: win.selected.length > 1; text: qsTr("Выбрано: ") + win.selected.length; color: win.sub; font.family: "Inter"; font.pixelSize: 13 } }
        Row { id: pb; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 10
            Rectangle { width: 104; height: 38; radius: 19; color: win.dark ? "#26ffffff" : "#14000000"; Goo {} Text { anchors.centerIn: parent; text: qsTr("Отмена"); color: win.fg; font.family: "Inter"; font.pixelSize: 14 } MouseArea { anchors.fill: parent; onClicked: Qt.quit() } }
            Rectangle { readonly property bool can: win.pk.mode === "save" ? pn.text.trim() !== "" : win.pk.mode === "dir" || win.selected.length > 0; width: Math.max(124, ok.implicitWidth + 40); height: 38; radius: 19; color: pickBar.sure ? "#ff453a" : win.accent; opacity: can ? 1 : 0.4; Goo {}
                Text { id: ok; anchors.centerIn: parent; text: pickBar.sure ? qsTr("Заменить") : win.pk.accept || (win.pk.mode === "save" ? qsTr("Сохранить") : win.pk.mode === "dir" ? qsTr("Выбрать папку") : qsTr("Открыть")); color: "white"; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold }
                MouseArea { anchors.fill: parent; enabled: parent.can; onClicked: pickBar.go() } } }
        Connections { target: backend; function onChanged() { pickBar.sure = false } } }

    Rectangle { id: side; x: 8; y: 8; width: win.sideW; height: parent.height - 16; radius: 18
        color: blur.fx ? "transparent" : win.dark ? "#cc2c2c32" : "#b8eceef4"; border.width: blur.fx ? 0 : 1; border.color: win.hair
        Item { width: parent.width; height: 46; DragHandler { target: null; onActiveChanged: if (active) win.startSystemMove() } }
        Row { x: 16; y: 16; spacing: 8; id: lights; property bool hov: false
            HoverHandler { onHoveredChanged: lights.hov = hovered }
            Repeater { model: [{c: "#ff5f57", g: "\u00d7"}, {c: "#febc2e", g: "\u2212"}, {c: "#28c840", g: "+"}]
                Rectangle { width: 14; height: 14; radius: 7; color: modelData.c; border.width: 1; border.color: "#26000000"
                    Text { visible: lights.hov; anchors.centerIn: parent; text: modelData.g; font.pixelSize: 11; font.bold: true; color: "#8c000000" }
                    MouseArea { anchors.fill: parent; onClicked: index === 0 ? win.close() : index === 1 ? win.showMinimized() : (win.visibility === Window.Maximized ? win.showNormal() : win.showMaximized()) } } } }
        Flickable { id: sideF; x: 8; y: 48; width: parent.width - 16; height: parent.height - 56; contentHeight: sideCol.height + 16; clip: true; boundsBehavior: Flickable.StopAtBounds
            Column { id: sideCol; width: parent.width; spacing: 2
                property var vols: backend.volumes()
                Repeater { model: backend.places
                    Column { width: sideCol.width
                        Text { x: 10; topPadding: 10; bottomPadding: 4; text: modelData.title; color: win.sub; font.pixelSize: 11; font.weight: Font.DemiBold; font.family: "Inter" }
                        Repeater { model: modelData.items; delegate: SideItem { entry: modelData } } } }
                Column { width: sideCol.width
                    Text { x: 10; topPadding: 10; bottomPadding: 4; text: qsTr("Устройства"); color: win.sub; font.pixelSize: 11; font.weight: Font.DemiBold; font.family: "Inter" }
                    Repeater { model: sideCol.vols; delegate: SideItem { entry: modelData } } } } }
    }

    Item { id: toolbar; x: win.sideW + 16; y: 8; width: parent.width - x - 8; height: win.tbH - 4
        DragHandler { target: null; onActiveChanged: if (active) win.startSystemMove() }
        TapHandler { acceptedButtons: Qt.LeftButton; gesturePolicy: TapHandler.ReleaseWithinBounds; onDoubleTapped: win.visibility === Window.Maximized ? win.showNormal() : win.showMaximized() }
        component GlassPill: Item {
            default property alias content: inner.data
            Rectangle { anchors.fill: parent; radius: height / 2; color: win.dark ? "#1fffffff" : "#0f000000" }
            LiquidGlass { anchors.fill: parent; backdrop: viewLayer; radius: height / 2; strength: 22; bevel: 16; blurPx: 1.5; specular: 1.0; depth: 0.8; shadow: false
                tint: win.dark ? "#2a000000" : "#30ffffff"; dark: win.dark
                backdropRect: Qt.rect(parent.mapToItem(viewLayer, 0, 0).x, parent.mapToItem(viewLayer, 0, 0).y, width, height) }
            Item { id: inner; anchors.fill: parent } }
        GlassPill { id: nav; x: 8; y: 6; width: 84; height: 40
            Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; n: "back"; sz: 18; c: backend.canBack ? win.fg : win.sub; opacity: backend.canBack ? 1 : 0.45
                MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: backend.back() } }
            Icon { x: 52; anchors.verticalCenter: parent.verticalCenter; n: "fwd"; sz: 18; c: backend.canForward ? win.fg : win.sub; opacity: backend.canForward ? 1 : 0.45
                MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: backend.forward() } } }
        Text { x: nav.x + nav.width + 14; anchors.verticalCenter: nav.verticalCenter; width: Math.max(0, Math.min(260, vsw.x - x - 14)); visible: width > 44; elide: Text.ElideRight; text: backend.title; color: win.fg; font.pixelSize: 17; font.weight: Font.Bold; font.family: "Inter" }
        GlassPill { id: sbox; anchors.right: parent.right; anchors.rightMargin: 8; y: 6; width: searchIn.activeFocus || searchIn.text !== "" ? 230 : 150; height: 40
            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; n: "search"; sz: 16; c: win.sub }
            TextInput { id: searchIn; x: 38; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 54; color: win.fg; font.pixelSize: 13; font.family: "Inter"; clip: true
                selectByMouse: true; onTextChanged: searchT.restart(); Keys.onEscapePressed: { text = ""; keys.forceActiveFocus() }
                Text { visible: !parent.text && !parent.activeFocus; text: qsTr("Поиск"); color: win.sub; font: parent.font }
                Timer { id: searchT; interval: 250; onTriggered: backend.search(searchIn.text) } } }
        GlassPill { id: sortB; anchors.right: sbox.left; anchors.rightMargin: 10; y: 6; width: 58; height: 40
            Icon { x: 13; anchors.verticalCenter: parent.verticalCenter; n: "sort"; sz: 18; c: win.fg }
            Icon { x: 37; anchors.verticalCenter: parent.verticalCenter; n: "chev"; sz: 11; c: win.sub }
            MouseArea { anchors.fill: parent; onClicked: { var p = sortB.mapToItem(win.contentItem, 0, sortB.height + 6); ctx.openSort(p.x - 120, p.y) } } }
        GlassPill { id: vsw; anchors.right: sortB.left; anchors.rightMargin: 10; y: 6; width: 164; height: 40
            Repeater { model: ["icons", "list", "columns", "gallery"]
                Item { x: 6 + index * 38; y: 4; width: 38; height: 32
                    Rectangle { anchors.fill: parent; radius: 16; color: backend.view === modelData ? (win.dark ? "#40ffffff" : "#26000000") : "transparent" }
                    ViewGlyph { anchors.centerIn: parent; kind: modelData; tone: win.fg }
                    MouseArea { anchors.fill: parent; onClicked: backend.setView(modelData) } } } }
    }

    component ViewGlyph: Item { property string kind; property color tone; width: 18; height: 14
        Repeater { model: kind === "icons" ? 4 : 0; Rectangle { x: (index % 2) * 10; y: Math.floor(index / 2) * 8; width: 7; height: 6; radius: 1.5; color: tone } }
        Repeater { model: kind === "list" ? 3 : 0; Rectangle { y: index * 5; width: 18; height: 2.4; radius: 1.2; color: tone } }
        Repeater { model: kind === "columns" ? 3 : 0; Rectangle { x: index * 7; width: 4.5; height: 14; radius: 1.5; color: tone } }
        Rectangle { visible: kind === "gallery"; width: 18; height: 9; radius: 2; color: tone }
        Repeater { model: kind === "gallery" ? 3 : 0; Rectangle { x: index * 6.5; y: 11; width: 5; height: 3; radius: 1; color: tone } } }
    component RenameField: Rectangle { property var entry; property bool flat: false
        height: 24; radius: 6; color: win.pane; border.width: 2; border.color: win.accent
        TextInput { id: ti; anchors.fill: parent; anchors.margins: 4; color: win.fg; font.pixelSize: 12; font.family: "Inter"; horizontalAlignment: flat ? Text.AlignLeft : Text.AlignHCenter
            selectByMouse: true; verticalAlignment: Text.AlignVCenter
            onVisibleChanged: if (visible) { text = entry.name; forceActiveFocus(); var dot = entry.kind === "dir" ? -1 : entry.name.lastIndexOf("."); select(0, dot > 0 ? dot : text.length) }
            onAccepted: win.commitRename(entry.path, text); Keys.onEscapePressed: win.renaming = ""
            onActiveFocusChanged: if (!activeFocus && win.renaming === entry.path) win.commitRename(entry.path, text) } }
    component SideItem: Rectangle { property var entry; width: parent ? parent.width : 0; height: 32; radius: 10
        property bool cur: backend.path === entry.path
        color: cur ? (win.dark ? "#40ffffff" : "#26000000") : (sma.containsMouse ? (win.dark ? "#20ffffff" : "#12000000") : "transparent")
        Rectangle { visible: sdz.containsDrag; anchors.fill: parent; radius: 10; color: "#440a6cff"; border.width: 2; border.color: win.accent }
        Image { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; fillMode: Image.PreserveAspectFit; sourceSize: Qt.size(64, 64)
            source: entry.icon === "app" ? "image://theme/org.kde.discover" : entry.icon === "disk" ? "image://fi/disk/" : entry.icon === "home" ? "image://fi/dir/" : entry.icon === "trash" ? "image://fi/bin/" : "image://fi/" + entry.icon + "/" }
        Text { x: 38; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 46; elide: Text.ElideRight; text: entry.name; color: win.fg; font.pixelSize: 13; font.family: "Inter"; font.weight: parent.cur ? Font.DemiBold : Font.Normal }
        MouseArea { id: sma; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (m) => { if (m.button === Qt.RightButton && entry.path === "trash://") { var p = mapToItem(win.contentItem, m.x, m.y); ctx.openTrashMenu(p.x, p.y) } else backend.go(entry.path) } }
        DropArea { id: sdz; anchors.fill: parent; keys: ["text/uri-list"]; enabled: entry.path !== "apps://"; onDropped: (d) => { win.dropOn(d, entry.path); d.accept() } } }

    Item { id: ctx; anchors.fill: parent; visible: false; z: 50
        property var items: []; property real mx: 0; property real my: 0
        function sel() { return win.selected }
        function openAt(x, y, empty) {
            var s = win.selected, one = s.length === 1, out = []
            var inT = backend.inTrash, inA = backend.inApps
            if (backend.inArc) {
                if (!empty) { out.push({t: qsTr("Открыть"), dis: !one, a: function() { backend.open(s[0]) }})
                    out.push({t: qsTr("Быстрый просмотр"), dis: !one, a: function() { backend.quicklook(s[0]) }}); out.push({sep: true})
                    out.push({t: qsTr("Распаковать выбранное"), a: function() { backend.extract(s) }}); out.push({t: qsTr("Копировать"), a: function() { backend.copy(s) }}); out.push({sep: true})
                    out.push({t: qsTr("Свойства"), dis: !one, a: function() { win.infoData = backend.info(s[0]); info.visible = true }}) }
                out.push({t: qsTr("Распаковать всё"), a: function() { backend.extract([]) }})
                if (empty) out.push({t: qsTr("Показать скрытые файлы"), chk: backend.hidden, a: function() { backend.toggleHidden() }})
            } else if (empty) {
                if (!inT && !inA) { out.push({t: qsTr("Новая папка"), a: function() { var p = backend.newFolder(); if (p) { win.selected = [p]; win.startRename(p) } }})
                    out.push({t: qsTr("Вставить"), dis: backend.clipCount === 0, a: function() { backend.paste(false) }})
                    out.push({t: qsTr("Переместить сюда"), dis: backend.clipCount === 0, a: function() { backend.paste(true) }}); out.push({sep: true}) }
                if (inT) out.push({t: qsTr("Очистить Корзину"), a: function() { backend.emptyTrash() }})
                out.push({t: qsTr("Показать скрытые файлы"), chk: backend.hidden, a: function() { backend.toggleHidden() }})
                out.push({t: qsTr("Открыть Терминал здесь"), a: function() { backend.openTerminal(backend.path) }})
            } else if (inT) {
                out.push({t: qsTr("Вернуть"), a: function() { backend.restore(win.selected) }})
                out.push({t: qsTr("Удалить навсегда"), a: function() { backend.deleteForever(win.selected) }})
            } else {
                out.push({t: qsTr("Открыть"), a: function() { for (var i = 0; i < s.length; i++) backend.open(s[i]) }})
                if (!inA) {
                    out.push({t: qsTr("Быстрый просмотр"), dis: !one, a: function() { backend.quicklook(s[0]) }})
                    if (win.selEntries().some(function(x) { return x.arc })) out.push({t: qsTr("Распаковать"), a: function() { backend.extract(s) }})
                    out.push({sep: true}); out.push({t: qsTr("Переместить в Корзину"), a: function() { backend.trash(win.selected) }}); out.push({sep: true})
                    out.push({t: qsTr("Свойства"), dis: !one, a: function() { win.infoData = backend.info(s[0]); info.visible = true }})
                    out.push({t: qsTr("Переименовать"), dis: !one, a: function() { win.startRename(s[0]) }})
                    out.push({t: qsTr("Сжать"), a: function() { backend.compress(win.selected) }})
                    out.push({t: qsTr("Дублировать"), a: function() { backend.duplicate(win.selected) }}); out.push({sep: true})
                    out.push({t: qsTr("Копировать"), a: function() { backend.copy(win.selected) }})
                    out.push({t: qsTr("Вырезать"), a: function() { backend.cut(win.selected) }})
                    var isDir = one && win.selEntries().length === 1 && win.selEntries()[0].kind === "dir"
                    out.push({t: qsTr("Вставить в папку"), dis: backend.clipCount === 0 || !isDir, a: function() { backend.pasteInto(s[0]) }})
                    out.push({t: qsTr("Скопировать путь"), dis: !one, a: function() { backend.copyPath(s[0]) }})
                }
            }
            show(out, x, y)
        }
        function openSort(x, y) {
            var o = [], names = {name: qsTr("Имя"), date: qsTr("Дата изменения"), size: qsTr("Размер"), kind: qsTr("Вид")}
            for (var k in names) (function(k) { o.push({t: names[k], chk: backend.sortKey === k, a: function() { backend.setSort(k) }}) })(k)
            o.push({sep: true}); o.push({t: backend.asc ? qsTr("По возрастанию \u2191") : qsTr("По убыванию \u2193"), a: function() { backend.setSort(backend.sortKey) }})
            o.push({sep: true}); o.push({t: qsTr("Показывать скрытые"), chk: backend.hidden, a: function() { backend.toggleHidden() }})
            show(o, x, y)
        }
        function openTrashMenu(x, y) { show([{t: qsTr("Очистить Корзину"), a: function() { backend.emptyTrash() }}], x, y) }
        function show(o, x, y) { items = o; var h = 12; for (var i = 0; i < o.length; i++) h += o[i].sep ? 9 : 28
            mx = Math.max(6, Math.min(win.width - 240 - 6, x)); my = Math.max(6, Math.min(win.height - h - 6, y)); visible = true }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: ctx.visible = false }
        Rectangle { x: ctx.mx; y: ctx.my; width: 232; height: mcol.height + 12; radius: 14; color: win.dark ? "#f02a2a30" : "#f5fbfbfd"; border.width: 1; border.color: win.hair
            Column { id: mcol; x: 6; y: 6; width: parent.width - 12
                Repeater { model: ctx.items
                    Item { width: mcol.width; height: modelData.sep ? 9 : 28
                        Rectangle { visible: !!modelData.sep; x: 8; y: 4; width: parent.width - 16; height: 1; color: win.hair }
                        Rectangle { visible: !modelData.sep; anchors.fill: parent; radius: 7; color: mma.containsMouse && !modelData.dis ? win.accent : "transparent"
                            Text { x: 22; anchors.verticalCenter: parent.verticalCenter; text: modelData.t || ""; font.pixelSize: 13; font.family: "Inter"; color: modelData.dis ? win.sub : (mma.containsMouse ? "white" : win.fg) }
                            Icon { visible: !!modelData.chk; x: 7; anchors.verticalCenter: parent.verticalCenter; n: "check"; sz: 12; c: mma.containsMouse ? "white" : win.fg }
                            MouseArea { id: mma; anchors.fill: parent; hoverEnabled: true; enabled: !modelData.sep && !modelData.dis; onClicked: { ctx.visible = false; modelData.a() } } } } } } }
    }

    Item { id: info; anchors.fill: parent; visible: false; z: 60
        MouseArea { anchors.fill: parent; onClicked: info.visible = false }
        Rectangle { anchors.centerIn: parent; width: 380; height: icol.height + 40; radius: 20; color: win.dark ? "#f2262630" : "#f7ffffff"; border.width: 1; border.color: win.hair
            MouseArea { anchors.fill: parent }
            Column { id: icol; x: 22; y: 20; width: parent.width - 44; spacing: 8
                Text { width: parent.width; elide: Text.ElideMiddle; text: win.infoData.name || ""; color: win.fg; font.pixelSize: 17; font.weight: Font.Bold; font.family: "Inter" }
                Repeater { model: [[qsTr("Вид"), "kind"], [qsTr("Размер"), "size"], [qsTr("Где"), "where"], [qsTr("Создан"), "created"], [qsTr("Изменён"), "modified"], [qsTr("Права (восьмеричные)"), "mode"]]
                    Row { width: icol.width; spacing: 10
                        Text { width: 130; text: modelData[0]; color: win.sub; font.pixelSize: 13; font.family: "Inter"; horizontalAlignment: Text.AlignRight }
                        Text { width: icol.width - 140; text: win.infoData[modelData[1]] || ""; color: win.fg; font.pixelSize: 13; font.family: "Inter"; wrapMode: Text.WrapAnywhere } } }
                Rectangle { width: 90; height: 32; radius: 16; color: win.accent; anchors.right: parent.right
                    Text { anchors.centerIn: parent; text: qsTr("Готово"); color: "white"; font.pixelSize: 13; font.family: "Inter" }
                    MouseArea { anchors.fill: parent; onClicked: info.visible = false } } } }
    }

    Rectangle { id: toast; z: 70; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 70; width: tt.implicitWidth + 36; height: 38; radius: 19
        color: win.dark ? "#eb3a3a42" : "#eb2b2b30"; opacity: win.toastText !== "" ? 1 : 0; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Text { id: tt; anchors.centerIn: parent; text: win.toastText; color: "white"; font.pixelSize: 13; font.family: "Inter" }
        Timer { id: toastTimer; interval: 3500; onTriggered: win.toastText = "" } }

    property var colSelFile: ({col: -1, path: ""})
    Item { id: keys; focus: true; anchors.fill: parent
        Keys.onPressed: (ev) => {
            if (win.renaming !== "" || searchIn.activeFocus) return
            var one = win.selected.length === 1
            if (ev.key === Qt.Key_Space && one) { backend.quicklook(win.selected[0]); ev.accepted = true }
            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { if (one) win.startRename(win.selected[0]); ev.accepted = true }
            else if (ev.key === Qt.Key_Delete || ev.key === Qt.Key_Backspace) { if (win.selected.length) { backend.inTrash ? backend.deleteForever(win.selected) : backend.trash(win.selected) } ev.accepted = true }
            else if (ev.key === Qt.Key_Right) { win.move(1, 1); ev.accepted = true }
            else if (ev.key === Qt.Key_Left) { win.move(-1, 1); ev.accepted = true }
            else if (ev.key === Qt.Key_Down && !(ev.modifiers & Qt.ControlModifier)) { win.move(1, backend.view === "icons" ? Math.max(1, Math.floor(grid.width / grid.cellWidth)) : 1); if (backend.view !== "icons") {} ev.accepted = true }
            else if (ev.key === Qt.Key_Up && !(ev.modifiers & Qt.ControlModifier)) { win.move(-1, backend.view === "icons" ? Math.max(1, Math.floor(grid.width / grid.cellWidth)) : 1); ev.accepted = true }
            else if (ev.key === Qt.Key_Escape) { win.selected = []; ev.accepted = true } } }
    Shortcut { sequence: "Ctrl+A"; enabled: win.renaming === "" && !searchIn.activeFocus; onActivated: { var a = []; for (var i = 0; i < win.ents.length; i++) a.push(win.ents[i].path); win.selected = a } }
    Shortcut { sequence: "Ctrl+C"; enabled: win.renaming === "" && !searchIn.activeFocus; onActivated: backend.copy(win.selected) }
    Shortcut { sequence: "Ctrl+X"; enabled: win.renaming === "" && !searchIn.activeFocus; onActivated: backend.cut(win.selected) }
    Shortcut { sequence: "Ctrl+V"; enabled: win.renaming === "" && !searchIn.activeFocus; onActivated: backend.paste(false) }
    Shortcut { sequence: "Ctrl+Alt+V"; enabled: win.renaming === ""; onActivated: backend.paste(true) }
    Shortcut { sequence: "Ctrl+Shift+N"; onActivated: { var p = backend.newFolder(); if (p) { win.selected = [p]; win.startRename(p) } } }
    Shortcut { sequence: "Ctrl+D"; onActivated: backend.duplicate(win.selected) }
    Shortcut { sequence: "Ctrl+I"; onActivated: if (win.selected.length === 1) { win.infoData = backend.info(win.selected[0]); info.visible = true } }
    Shortcut { sequence: "Ctrl+Shift+Delete"; onActivated: backend.emptyTrash() }
    Shortcut { sequence: "Shift+Delete"; enabled: win.renaming === ""; onActivated: if (win.selected.length) backend.trash(win.selected) }
    Shortcut { sequence: "Ctrl+["; onActivated: backend.back() }
    Shortcut { sequence: "Ctrl+]"; onActivated: backend.forward() }
    Shortcut { sequence: "Ctrl+Up"; onActivated: backend.up() }
    Shortcut { sequence: "Ctrl+Down"; onActivated: { for (var i = 0; i < win.selected.length; i++) backend.open(win.selected[i]) } }
    Shortcut { sequence: "Ctrl+O"; onActivated: { for (var i = 0; i < win.selected.length; i++) backend.open(win.selected[i]) } }
    Shortcut { sequence: "Ctrl+F"; onActivated: searchIn.forceActiveFocus() }
    Shortcut { sequence: "Ctrl+Shift+."; onActivated: backend.toggleHidden() }
    Shortcut { sequence: "Ctrl+1"; onActivated: backend.setView("icons") }
    Shortcut { sequence: "Ctrl+2"; onActivated: backend.setView("list") }
    Shortcut { sequence: "Ctrl+3"; onActivated: backend.setView("columns") }
    Shortcut { sequence: "Ctrl+4"; onActivated: backend.setView("gallery") }
    Shortcut { sequence: "Ctrl+="; onActivated: win.iconPx = Math.min(160, win.iconPx + 12) }
    Shortcut { sequence: "Ctrl+-"; onActivated: win.iconPx = Math.max(48, win.iconPx - 12) }
    Shortcut { sequence: "Ctrl+W"; onActivated: win.close() }

    component Edge: MouseArea { property int edges; hoverEnabled: true
        cursorShape: (edges === Qt.LeftEdge || edges === Qt.RightEdge) ? Qt.SizeHorCursor : (edges === Qt.TopEdge || edges === Qt.BottomEdge) ? Qt.SizeVerCursor
            : (edges === (Qt.LeftEdge | Qt.TopEdge) || edges === (Qt.RightEdge | Qt.BottomEdge)) ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
        onPressed: win.startSystemResize(edges) }
    Edge { edges: Qt.LeftEdge; x: 0; y: 10; width: 5; height: parent.height - 20; z: 90 }
    Edge { edges: Qt.RightEdge; x: parent.width - 5; y: 10; width: 5; height: parent.height - 20; z: 90 }
    Edge { edges: Qt.TopEdge; x: 10; y: 0; width: parent.width - 20; height: 5; z: 90 }
    Edge { edges: Qt.BottomEdge; x: 10; y: parent.height - 5; width: parent.width - 20; height: 5; z: 90 }
    Edge { edges: Qt.LeftEdge | Qt.TopEdge; x: 0; y: 0; width: 10; height: 10; z: 91 }
    Edge { edges: Qt.RightEdge | Qt.TopEdge; x: parent.width - 10; y: 0; width: 10; height: 10; z: 91 }
    Edge { edges: Qt.LeftEdge | Qt.BottomEdge; x: 0; y: parent.height - 10; width: 10; height: 10; z: 91 }
    Edge { edges: Qt.RightEdge | Qt.BottomEdge; x: parent.width - 10; y: parent.height - 10; width: 10; height: 10; z: 91 }
}
