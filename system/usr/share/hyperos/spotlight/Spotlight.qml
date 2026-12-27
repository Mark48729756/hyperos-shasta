import QtQuick
import QtQuick.Window
import "../ui"

Window {
    id: w
    color: "transparent"; title: "Spotlight"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    property bool grid: backend.isGrid
    readonly property bool dk: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
    readonly property color fg: grid || dk ? "white" : "#1d1d1f"
    property bool ready: false
    property int sel: 0
    function pic(icon, id) { var l = backend.look; return "image://theme/" + icon + "?" + ((l.own && l.own[id]) || l.style || "default") + "|" + (l.tint || "#0a84ff") }
    property string openFolder: ""
    property bool renameOnOpen: false
    property bool showHidden: false
    property bool editMode: false
    function toast(t) { toastT.text = t; toastR.opacity = 1; toastTm.restart() }
    property var rename: null
    function flushRename() { if (rename) { var r = rename; rename = null; backend.renameFolder(r[0], r[1]) } }
    function closeFolder() { if (openFolder !== "" && folderView.fdata && fname.text.trim() !== "" && fname.text !== folderView.fdata.title) rename = [openFolder, fname.text]; openFolder = "" }
    function back() { if (ctx.visible) ctx.visible = false; else if (openFolder !== "") closeFolder(); else if (editMode) editMode = false; else if (showHidden) showHidden = false; else leave() }
    function leave() { if (up && !hideA.running) { backend.setShown(false); hideA.start() } }
    onOpenFolderChanged: { if (openFolder === "") input.forceActiveFocus(); else if (renameOnOpen) { renameOnOpen = false; renameT.restart() } }
    Timer { id: renameT; interval: 80; onTriggered: { fname.forceActiveFocus(); fname.selectAll() } }
    function showMenu(list, pt) { ctx.entries = list; ctx.mx = pt.x; ctx.my = pt.y; ctx.visible = true }
    function itemMenu(it, folderId, pt) {
        var e = []
        if (it.kind === "folder") {
            e.push({t: qsTr("Открыть"), a: function() { w.openFolder = it.id }})
            e.push({t: qsTr("Переименовать"), a: function() { w.renameOnOpen = true; w.openFolder = it.id }})
            e.push({t: qsTr("Распустить папку"), a: function() { backend.dissolveFolder(it.id) }})
        } else if (w.showHidden) {
            e.push({t: qsTr("Вернуть в «Программы»"), a: function() { backend.unhideApp(it.id) }})
        } else {
            e.push({t: qsTr("Открыть"), a: function() { backend.launchApp(it.id) }})
            e.push({t: qsTr("Оставить в доке"), a: function() { backend.addToDock(it.id) }}); e.push({t: qsTr("На рабочий стол"), a: function() { if (backend.addToDesktop(it.id)) w.toast(qsTr("Добавлено на рабочий стол")) }})
            if (folderId) e.push({t: qsTr("Вынести из папки"), a: function() { backend.removeFromFolder(folderId, it.id) }})
            e.push({t: qsTr("Убрать из «Программ»"), a: function() { backend.hideApp(it.id) }})
            e.push({t: qsTr("Изменить порядок"), a: function() { w.editMode = true }})
        }
        showMenu(e, pt)
    }
    readonly property int rowH: 54
    x: 0; y: 0; width: Screen.width; height: Screen.height
    visibility: Window.Hidden
    property bool up: false
    function area() { if (grid) blur.setArea(0, 0, width, height, 0, 28); else blur.setArea(card.x - 20, card.y - 20, card.width + 40, Math.min(height - card.y, 720), 34, 7) }
    function present() { blur.reload();
        hideA.stop(); show.stop(); unl.stop(); flushRename()
        openFolder = ""; editMode = false; showHidden = false; ctx.visible = false; input.text = ""; sel = 0
        card.out = 0; card.opacity = 0; card.ut = grid ? 0 : 1; card.scale = grid ? 1 : 0.96
        up = true; ready = false; readyT.restart(); visibility = Window.FullScreen; raise(); requestActivate(); input.forceActiveFocus()
        area(); blurT.restart(); backend.setShown(true)
        if (grid) lateT.restart(); else show.start()
    }
    function done() { up = false; ready = false; visibility = Window.Hidden }
    Timer { id: lateT; interval: 160; onTriggered: if (w.up && card.ut === 0 && !unl.running) unl.start() }
    Timer { id: readyT; interval: 500; onTriggered: w.ready = true }
    onClosing: (c) => { c.accepted = false; if (up) leave() }
    Connections { target: backend; function onCloseMe() { w.leave() } }
    Timer { id: blurT; interval: 120; onTriggered: blur.setBlur(card.x, card.y, card.width, card.height, w.grid ? 0 : 34) }
    onActiveChanged: if (!active && ready && up) leave()

    Image { id: wall; source: "file://" + backend.wallpaper; visible: false; x: -w.x; y: -w.y
            width: Screen.width; height: Screen.height; fillMode: Image.PreserveAspectCrop }

    GlassMark { visible: blur.fx; win: card.parent; pr: w.grid ? 0 : 34 * card.scale; po: card.opacity
        px: card.x + card.width * (1 - card.scale) / 2; py: card.y + card.height * (1 - card.scale) / 2; pw: card.width * card.scale; ph: card.height * card.scale }
    Item {
        id: card
        width: w.grid ? w.width : 700
        height: w.grid ? w.height : 74 + (backend.rows.length > 0 ? backend.rows.length * w.rowH + 16 : 0)
        x: Math.round((w.width - width) / 2); y: w.grid ? 0 : Math.round(w.height * 0.22)
        onHeightChanged: blurT.restart()
        MouseArea { anchors.fill: parent; enabled: !w.grid; acceptedButtons: Qt.AllButtons }
        opacity: 0; scale: w.grid ? 1 : 0.96
        property real ut: w.grid ? 0 : 1
        property real out: 0
        Connections { target: w; enabled: w.up && w.grid && card.ut === 0 && !unl.running; function onFrameSwapped() { unl.start() } }
        ParallelAnimation { id: unl
            NumberAnimation { target: card; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutQuad }
            NumberAnimation { target: card; property: "ut"; to: 1; duration: 900 } }
        SequentialAnimation { id: hideA
            ParallelAnimation {
                NumberAnimation { target: card; property: "opacity"; to: 0; duration: 190; easing.type: Easing.InOutQuad }
                NumberAnimation { target: card; property: "out"; to: 1; duration: 190; easing.type: Easing.InQuad } }
            ScriptAction { script: w.done() } }
        function spring(t) { return t <= 0 ? 0 : t >= 1 ? 1 : 1 - Math.exp(-7.5 * t) * (Math.cos(7 * t) + 7.5 / 7 * Math.sin(7 * t)) }
        ParallelAnimation { id: show
            NumberAnimation { target: card; property: "opacity"; to: 1; duration: 160 }
            NumberAnimation { target: card; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        LiquidGlass { anchors.fill: parent; radius: w.grid ? 0 : 34; backdrop: wall
            backdropRect: Qt.rect(w.x + card.x, w.y + card.y, card.width, card.height)
            bodyOpacity: w.grid ? 0.5 : 0.35
            tint: w.grid ? "#55203040" : "#30ffffff"; strength: w.grid ? 0 : 30; bevel: 24; blurPx: w.grid ? 4 : 1.5 }
        Rectangle { anchors.fill: parent; visible: w.grid && blur.fx; color: "#59101a26" }
        Rectangle { anchors.fill: parent; radius: 34; opacity: blur.veil; visible: !w.grid; color: w.dk ? (blur.fx ? "#99242428" : "#cc242428") : (blur.fx ? "#99f6f6fa" : "#8cf6f6fa"); border.width: 1; border.color: w.dk ? "#40ffffff" : "#66ffffff" }

        Item {
            id: bar; x: 22; y: w.grid ? 36 : 0; width: parent.width - 44; height: 74
            anchors.horizontalCenter: w.grid ? parent.horizontalCenter : undefined
            Icon { id: mag; x: w.grid ? parent.width / 2 - 170 : 6; anchors.verticalCenter: parent.verticalCenter
                   n: "search"; c: w.grid ? "white" : (w.dk ? "#b3ffffff" : "#99000000"); sz: 25 }
            TextInput {
                id: input; x: mag.x + 40; width: parent.width - mag.x - 60; anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: 26; font.family: "Inter"; color: w.fg; focus: true
                selectByMouse: true; clip: true
                onTextChanged: { w.sel = 0; if (!w.grid) backend.search(text); else appGrid.filter(text) }
                Keys.onEscapePressed: w.back()
                Keys.onDownPressed: w.sel = Math.min(w.sel + 1, backend.rows.length - 1)
                Keys.onUpPressed: w.sel = Math.max(w.sel - 1, 0)
                function accept() { if (!w.grid) backend.activate(w.sel); else if (appGrid.q !== "" && appGrid.model.length > 0) backend.launchApp(appGrid.model[0].id) }
                Keys.onReturnPressed: accept()
                Keys.onEnterPressed: accept()
                Text { visible: !input.text; text: w.grid ? qsTr("Поиск") : qsTr("Программы, файлы, ответы"); color: w.grid || w.dk ? "#aaffffff" : "#88000000"; font: input.font }
            }
        }
        Column {
            visible: !w.grid; x: 12; y: 74; width: parent.width - 24
            Repeater { model: w.grid ? 0 : backend.rows
                Rectangle {
                    width: parent.width; height: w.rowH; radius: 18
                    color: w.sel === index ? "#cc0a6cff" : "transparent"
                    Behavior on color { ColorAnimation { duration: 90 } }
                    Image { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; sourceSize: Qt.size(96, 96)
                            source: w.pic(modelData.icon, modelData.id || modelData.arg || "") }
                    Column { x: 60; anchors.verticalCenter: parent.verticalCenter
                        Text { text: modelData.title; font.pixelSize: 16; font.family: "Inter"; color: w.sel === index ? "white" : w.fg }
                        Text { text: modelData.sub; visible: text !== ""; font.pixelSize: 12; font.family: "Inter"; color: w.sel === index ? "#d0ffffff" : (w.dk ? "#99ffffff" : "#80000000") } }
                    MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: w.sel = index; onClicked: backend.activate(index) }
                }
            }
        }
        GridView {
            id: appGrid
            visible: w.grid
            readonly property real cs: Math.max(0.75, Math.min(1.6, backend.scale))
            readonly property real cell: Math.round(190 * cs)
            x: Math.round((parent.width - Math.floor(parent.width * 0.8 / cell) * cell) / 2); y: 130
            width: Math.floor(parent.width * 0.8 / cell) * cell; height: parent.height - 180
            cellWidth: cell; cellHeight: cell; clip: card.ut >= 1
            property string q: ""
            function filter(t) { q = t.toLowerCase() }
            readonly property bool editable: q === "" && !w.showHidden && w.openFolder === ""
            property bool dragging: false
            property int dragIndex: -1
            property var dragItem: null
            property int hoverIndex: -1
            property bool hoverMerge: false
            property bool nearDock: false; property bool nearDesk: false
            readonly property real dockZone: Math.round(150 * cs)
            model: q !== "" ? backend.flat(q) : (w.showHidden ? backend.hiddenApps : backend.items)
            function posIn(gx, gy) { var p = appGrid.mapFromItem(card, gx, gy); return Qt.point(p.x + contentX, p.y + contentY) }
            function inside(gx, gy) { var p = appGrid.mapFromItem(card, gx, gy); return p.x >= 0 && p.x <= width && p.y >= 0 && p.y <= height }
            function probe(gx, gy) {
                hoverIndex = -1; hoverMerge = false
                nearDock = !!dragItem && dragItem.kind === "app" && gy > card.height - dockZone
                nearDesk = !!dragItem && dragItem.kind === "app" && gy < 96 * cs
                if (nearDock || nearDesk || !inside(gx, gy)) return
                var c = posIn(gx, gy), di = indexAt(c.x, c.y)
                if (di < 0 || di === dragIndex) return
                var fx = (c.x % cell) / cell, fy = (c.y % cell) / cell
                hoverIndex = di
                hoverMerge = dragItem.kind === "app" && fx > 0.28 && fx < 0.72 && fy > 0.1 && fy < 0.72
            }
            property var pos: ({})
            property string pulseTok: ""
            function flyInto(cx, cy, done) { fly.tx = cx - ghost.width / 2; fly.ty = cy - ghost.height / 2; fly.done = done; fly.start() }
            opacity: 1 - 0.8 * Math.min(1, folderView.e); scale: (1 - 0.07 * Math.min(1, folderView.e)) * (1 + 0.10 * card.out)
            function cancelDrag() { nearDock = false; nearDesk = false; dragging = false; dragIndex = -1; dragItem = null; hoverIndex = -1; hoverMerge = false }
            function endDrag(gx, gy) {
                if (fly.running) return
                probe(gx, gy)
                if (nearDesk) { var kid = dragItem.id; cancelDrag(); if (backend.addToDesktop(kid)) w.toast(qsTr("Добавлено на рабочий стол")); return }
                if (nearDock) { var did = dragItem.id; cancelDrag(); backend.addToDock(did); w.toast(qsTr("Добавлено в док")); return }
                var tok = dragItem.tok, hi = hoverIndex, mg = hoverMerge, c = posIn(gx, gy), ins = inside(gx, gy)
                var di = indexAt(c.x, c.y), n = backend.items.length, tgt = hi >= 0 ? backend.items[hi] : null
                if (hi >= 0 && mg) {
                    var tile = itemAtIndex(hi), pt = tile ? tile.mapToItem(card, cell / 2, cell / 2 - 12 * cs) : Qt.point(gx, gy)
                    flyInto(pt.x, pt.y, function() {
                        cancelDrag(); pulseTok = tgt.kind === "folder" ? tgt.tok : ""
                        var fid = backend.mergeInto(tok, tgt.tok)
                        if (fid !== "" && tgt.kind !== "folder") { w.renameOnOpen = true; pulseTok = "d:" + fid; openNew.fid = fid; openNew.start() }
                    })
                    return
                }
                cancelDrag()
                if (hi >= 0) { backend.moveItem(tok, ((c.x % cell) / cell >= 0.5) ? hi + 1 : hi)
                } else if (ins && di < 0) backend.moveItem(tok, n)
            }
            delegate: Item {
                id: cellI
                width: appGrid.cell; height: appGrid.cell
                readonly property bool isFolder: modelData.kind === "folder"
                readonly property bool opened: isFolder && folderView.e > 0.0005 && folderView.fid === modelData.id
                opacity: (appGrid.dragging && appGrid.dragIndex === index) ? 0.25 : (card.ut >= 1 ? 1 : Math.max(0, Math.min(1, (card.ut - 0.14 * far) * 5)))
                property real offX: 0; property real offY: 0
                readonly property real cx: appGrid.x + x - appGrid.contentX + width / 2 - card.width / 2
                readonly property real cy: appGrid.y + y - appGrid.contentY + height / 2 - card.height / 2
                readonly property real far: Math.min(1, Math.sqrt(cx * cx + cy * cy) / (card.width * 0.5))
                readonly property real u: card.ut >= 1 ? 1 : card.spring((card.ut - 0.20 * far) / 0.80)
                readonly property real away: 1 - u
                transform: [Scale { origin.x: cellI.width / 2; origin.y: cellI.height / 2; xScale: 1 + 1.15 * cellI.away; yScale: xScale },
                            Translate { x: cellI.offX + cellI.cx * 0.95 * cellI.away; y: cellI.offY + cellI.cy * 0.95 * cellI.away }]
                ParallelAnimation { id: slideA
                    NumberAnimation { target: cellI; property: "offX"; to: 0; duration: 380; easing.type: Easing.OutQuint }
                    NumberAnimation { target: cellI; property: "offY"; to: 0; duration: 380; easing.type: Easing.OutQuint } }
                Component.onCompleted: {
                    if (!appGrid.editable) return
                    var cols = Math.max(1, Math.floor(appGrid.width / appGrid.cell)), nx = (index % cols) * appGrid.cell, ny = Math.floor(index / cols) * appGrid.cell, o = appGrid.pos[modelData.tok]
                    if (o && (o.x !== nx || o.y !== ny)) { offX = o.x - nx; offY = o.y - ny; slideA.start() }
                    appGrid.pos[modelData.tok] = {x: nx, y: ny}
                    if (appGrid.pulseTok === modelData.tok) { appGrid.pulseTok = ""; pulse.start() }
                }
                SequentialAnimation { id: pulse
                    NumberAnimation { target: iconBox; property: "pk"; from: 1.0; to: 1.17; duration: 120; easing.type: Easing.OutQuad }
                    NumberAnimation { target: iconBox; property: "pk"; to: 1; duration: 620; easing.type: Easing.OutElastic; easing.amplitude: 1.1; easing.period: 0.42 } }
                readonly property rect tileBox: Qt.rect(tileCol.x + iconBox.x, tileCol.y + iconBox.y, iconBox.width, iconBox.height)
                Column { id: tileCol; anchors.centerIn: parent; spacing: 10
                    Item { id: iconBox; opacity: cellI.opened ? folderView.handover : 1; width: Math.round(112 * appGrid.cs); height: width; anchors.horizontalCenter: parent.horizontalCenter
                        readonly property bool accepting: appGrid.dragging && appGrid.hoverIndex === index && appGrid.hoverMerge
                        property real pk: 1
                        property real sc: accepting ? (cellI.isFolder ? 1.12 : 0.62) : (gma.pressed && !appGrid.dragging) ? 0.92 : 1
                        Behavior on sc { NumberAnimation { duration: 300; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
                        scale: sc * pk
                        SequentialAnimation on rotation { loops: Animation.Infinite
                            running: w.editMode && !(appGrid.dragging && appGrid.dragIndex === index)
                            NumberAnimation { from: index % 2 ? -2 : 2; to: index % 2 ? 2 : -2; duration: 110 }
                            NumberAnimation { to: index % 2 ? -2 : 2; duration: 110 }
                            onRunningChanged: if (!running) iconBox.rotation = 0 }
                        Rectangle { z: -1; anchors.centerIn: parent; width: parent.width * 1.75; height: width; radius: width * 0.357
                                    gradient: Gradient { GradientStop { position: 0; color: "#80ffffff" } GradientStop { position: 1; color: "#40ffffff" } }
                                    border.width: 1.5; border.color: "#99ffffff"
                                    property real k: iconBox.accepting && !cellI.isFolder ? 1 : 0; opacity: k; scale: 0.55 + 0.45 * k; visible: k > 0.01
                                    Behavior on k { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } } }
                        Image { anchors.fill: parent; visible: !cellI.isFolder; sourceSize: Qt.size(256, 256); mipmap: true
                                source: cellI.isFolder ? "" : w.pic(modelData.icon, modelData.id) }
                        FolderIcon { pic: w.pic; visible: cellI.isFolder; size: parent.width; apps: modelData.apps }
                        Rectangle { visible: w.editMode && !cellI.isFolder && !w.showHidden; x: -8; y: -8; width: 28; height: 28; radius: 14
                                    color: "#e6303036"; border.width: 1; border.color: "#88ffffff"
                                    Text { anchors.centerIn: parent; text: "\u00d7"; color: "white"; font.pixelSize: 20; font.weight: Font.DemiBold } } }
                    Text { opacity: cellI.opened ? Math.max(0, 1 - 2.5 * folderView.e) : 1
Rectangle { z: -1; anchors.centerIn: parent; width: parent.contentWidth + 18; height: parent.contentHeight + 6; radius: height / 2; color: "#80000000" }
width: Math.round(170 * appGrid.cs); horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: modelData.title
                           color: "white"; font.pixelSize: Math.round(14 * appGrid.cs); font.family: "Inter" } }
                MouseArea {
                    id: gma; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
                    preventStealing: appGrid.editable
                    property real px: 0; property real py: 0; property bool moved: false
                    Timer { id: holdT; interval: 650; onTriggered: { if (appGrid.editable && !appGrid.dragging) { w.editMode = true; gma.moved = true } } }
                    onPressed: (m) => { var g = mapToItem(card, m.x, m.y); px = g.x; py = g.y; moved = false; if (!w.editMode && m.button === Qt.LeftButton) holdT.restart() }
                    onPositionChanged: (m) => {
                        if (!(m.buttons & Qt.LeftButton) || !appGrid.editable) return
                        var g = mapToItem(card, m.x, m.y)
                        if (!appGrid.dragging) {
                            if (Math.abs(g.x - px) + Math.abs(g.y - py) < 12) return
                            holdT.stop(); moved = true; appGrid.dragging = true; appGrid.dragIndex = index; appGrid.dragItem = modelData
                        }
                        ghost.x = g.x - ghost.width / 2; ghost.y = g.y - ghost.height / 2; appGrid.probe(g.x, g.y)
                    }
                    onReleased: (m) => { holdT.stop(); if (appGrid.dragging && moved) { var g = mapToItem(card, m.x, m.y); appGrid.endDrag(g.x, g.y) } }
                    onCanceled: { holdT.stop(); appGrid.cancelDrag() }
                    onClicked: (m) => {
                        if (moved) return
                        if (m.button === Qt.RightButton) { w.itemMenu(modelData, "", mapToItem(card, m.x, m.y)); return }
                        if (w.editMode && !cellI.isFolder) {
                            var p = mapToItem(iconBox, m.x, m.y)
                            if ((p.x - 6) * (p.x - 6) + (p.y - 6) * (p.y - 6) < 400) backend.hideApp(modelData.id)
                            return
                        }
                        if (cellI.isFolder) w.openFolder = modelData.id
                        else if (w.showHidden) w.itemMenu(modelData, "", mapToItem(card, m.x, m.y))
                        else backend.launchApp(modelData.id)
                    }
                }
            }
        }
        SequentialAnimation { id: fly
            property real tx: 0; property real ty: 0; property var done: null
            ParallelAnimation {
                NumberAnimation { target: ghost; property: "x"; to: fly.tx; duration: 300; easing.type: Easing.OutCubic }
                NumberAnimation { target: ghost; property: "y"; to: fly.ty; duration: 300; easing.type: Easing.InOutQuad }
                NumberAnimation { target: ghost; property: "k"; to: 0.2; duration: 300; easing.type: Easing.InCubic } }
            ScriptAction { script: { ghost.k = 1; if (fly.done) fly.done() } } }
        Timer { id: openNew; property string fid: ""; interval: 260; onTriggered: w.openFolder = fid }
        Item { id: ghost; visible: appGrid.dragging; z: 60; width: Math.round(112 * appGrid.cs); height: width; opacity: 0.95
            property real k: 1; property real lift: visible ? 1.1 : 1; scale: k * lift
            Behavior on lift { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
            Image { anchors.fill: parent; visible: !!appGrid.dragItem && appGrid.dragItem.kind === "app"; sourceSize: Qt.size(256, 256)
                    source: (appGrid.dragItem && appGrid.dragItem.kind === "app") ? w.pic(appGrid.dragItem.icon, appGrid.dragItem.id) : "" }
            FolderIcon { pic: w.pic; visible: !!appGrid.dragItem && appGrid.dragItem.kind === "folder"; size: parent.width; apps: appGrid.dragItem ? appGrid.dragItem.apps : [] } }
        Rectangle {
            visible: w.grid && !w.editMode && appGrid.q === "" && w.openFolder === "" && (w.showHidden || backend.hiddenApps.length > 0)
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 56; width: hidT.implicitWidth + 40; height: 36; radius: 18
            color: hma.pressed ? "#59ffffff" : "#33ffffff"; border.width: 1; border.color: "#44ffffff"
            Text { id: hidT; anchors.centerIn: parent; color: "white"; font.pixelSize: 14; font.family: "Inter"
                   text: w.showHidden ? qsTr("Назад к приложениям") : qsTr("Скрытые приложения (") + backend.hiddenApps.length + ")" }
            MouseArea { id: hma; anchors.fill: parent; onClicked: w.showHidden = !w.showHidden }
        }
        Rectangle {
            visible: w.grid && w.editMode && w.openFolder === ""
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 56; width: 120; height: 36; radius: 18
            color: dma.pressed ? "#80ffffff" : "#59ffffff"; border.width: 1; border.color: "#66ffffff"
            Text { anchors.centerIn: parent; text: qsTr("Готово"); color: "white"; font.pixelSize: 15; font.weight: Font.DemiBold; font.family: "Inter" }
            MouseArea { id: dma; anchors.fill: parent; onClicked: w.editMode = false }
        }
            Rectangle { visible: opacity > 0; opacity: appGrid.dragging && !!appGrid.dragItem && appGrid.dragItem.kind === "app" ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 180 } } z: 31; anchors.horizontalCenter: parent.horizontalCenter; y: 22 * appGrid.cs; width: dsk.implicitWidth + 56; height: 52; radius: 26
                scale: appGrid.nearDesk ? 1.08 : 1; Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } } color: appGrid.nearDesk ? "#0a84ff" : "#59ffffff"; Behavior on color { ColorAnimation { duration: 140 } } border.width: 1; border.color: "#80ffffff"
                Text { id: dsk; anchors.centerIn: parent; text: qsTr("На рабочий стол"); color: "white"; font.family: "Inter"; font.pixelSize: 16; font.weight: Font.DemiBold } }
        Rectangle { visible: appGrid.dragging && !!appGrid.dragItem && appGrid.dragItem.kind === "app"; z: 30
            anchors.bottom: parent.bottom; width: parent.width; height: appGrid.dockZone; opacity: appGrid.nearDock ? 1 : 0.35
            gradient: Gradient { GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 1.0; color: "#660a84ff" } } }
        Rectangle { id: toastR; z: 90; opacity: 0; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 230
            width: toastT.implicitWidth + 40; height: 40; radius: 20; color: "#cc1e1e24"; border.width: 1; border.color: "#44ffffff"
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Text { id: toastT; anchors.centerIn: parent; color: "white"; font.pixelSize: 15; font.family: "Inter" } }
        Timer { id: toastTm; interval: 1600; onTriggered: toastR.opacity = 0 }
        Item {
            id: folderView; anchors.fill: parent; z: 40
            readonly property bool openReq: w.openFolder !== ""
            property string fid: ""
            property real e: 0
            property rect from: Qt.rect(width / 2 - 56, height / 2 - 56, 112, 112)
            visible: e > 0.0005; enabled: openReq
            readonly property real handover: openReq ? 0 : Math.max(0, Math.min(1, (0.024 - e) / 0.021))
            function mix(a, b, t) { return a + (b - a) * t }
            function locate() {
                var it = backend.items
                for (var i = 0; i < it.length; i++) if (it[i].kind === "folder" && it[i].id === fid) {
                    var c = appGrid.itemAtIndex(i); if (!c) return
                    
                    var b = c.tileBox; from = Qt.rect(appGrid.x + c.x - appGrid.contentX + b.x, appGrid.y + c.y - appGrid.contentY + b.y, b.width, b.height); return
                }
            }
            onOpenReqChanged: {
                closeF.stop(); openF.stop()
                if (openReq) { w.flushRename(); fid = w.openFolder; locate(); if (e < 0.01) lagK = 1; openF.start() } else { locate(); lagF.restart(); closeF.start() }
            }
            property real lagK: 1
            NumberAnimation { id: lagF; target: folderView; property: "lagK"; to: 0; duration: 90 }
            NumberAnimation { id: openF; target: folderView; property: "e"; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 0.85 }
            NumberAnimation { id: closeF; target: folderView; property: "e"; to: 0; duration: 380; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.32, 0.0, 0.12, 1.0, 1.0, 1.0]; onFinished: lateR.restart() }
        Timer { id: lateR; interval: 320; onTriggered: if (!folderView.openReq) w.flushRename() }
            readonly property var fdata: { var it = backend.items, r = null; for (var i = 0; i < it.length; i++) if (it[i].kind === "folder" && it[i].id === fid) r = it[i]; return r }
            function endFolderDrag(gx, gy, aid) {
                var dock = appGrid.nearDock, desk = appGrid.nearDesk, p = panel.mapFromItem(card, gx, gy), fid = w.openFolder
                var inP = p.x >= 0 && p.x <= panel.width && p.y >= 0 && p.y <= panel.height
                var q = fgv.mapFromItem(card, gx, gy), idx = fgv.indexAt(q.x + fgv.contentX, q.y + fgv.contentY)
                var n = folderView.fdata ? folderView.fdata.apps.length : 0, fx = ((q.x + fgv.contentX) % panel.fc) / panel.fc
                appGrid.cancelDrag()
                if (desk) { if (backend.addToDesktop(aid)) w.toast(qsTr("Добавлено на рабочий стол")); return }
                if (dock) { backend.addToDock(aid); w.toast(qsTr("Добавлено в док")); return }
                if (!inP) { w.openFolder = ""; backend.removeFromFolder(fid, aid); return }
                backend.moveInFolder(fid, aid, idx < 0 ? n : (fx >= 0.5 ? idx + 1 : idx))
            }
            onFdataChanged: { if (w.openFolder !== "" && w.openFolder === fid && fdata === null) w.openFolder = "" }
            Rectangle { anchors.fill: parent; color: "#66000000"; opacity: Math.min(1, folderView.e); MouseArea { anchors.fill: parent; onClicked: w.closeFolder() } }
            Rectangle {
                id: panel; opacity: 1 - folderView.handover
                readonly property int fc: Math.round(150 * appGrid.cs)
                readonly property int cols: Math.max(1, Math.min(4, folderView.fdata ? folderView.fdata.apps.length : 1))
                readonly property int rows: Math.max(1, folderView.fdata ? Math.ceil(folderView.fdata.apps.length / 4) : 1)
                readonly property real fw: Math.max(cols * fc, 360) + 80; readonly property real fh: 120 + rows * fc + 30
                readonly property real fx: (folderView.width - fw) / 2; readonly property real fy: (folderView.height - fh) / 2
                readonly property real e: folderView.e; readonly property real ec: Math.max(0, Math.min(1, e))
                x: folderView.mix(folderView.from.x, fx, e); y: folderView.mix(folderView.from.y, fy, e)
                width: folderView.mix(folderView.from.width, fw, e); height: folderView.mix(folderView.from.height, fh, e)
                radius: folderView.mix(folderView.from.width * 0.357, 48, ec)
                gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(folderView.mix(1, .20, panel.ec), folderView.mix(1, .25, panel.ec), folderView.mix(1, .35, panel.ec), folderView.mix(.5, .80, panel.ec)) }
                                     GradientStop { position: 1; color: Qt.rgba(folderView.mix(1, .11, panel.ec), folderView.mix(1, .14, panel.ec), folderView.mix(1, .21, panel.ec), folderView.mix(.25, .80, panel.ec)) } }
                border.width: folderView.mix(Math.max(1, folderView.from.width * 0.012), 1.4, ec); border.color: Qt.rgba(1, 1, 1, folderView.mix(0.502, 0.45, ec))
                MouseArea { anchors.fill: parent }
                TextInput { id: fname; x: (parent.width - width) / 2; y: 34; width: panel.fw - 80; opacity: Math.max(0, (panel.ec - 0.55) / 0.45); horizontalAlignment: TextInput.AlignHCenter
                    text: folderView.fdata ? folderView.fdata.title : ""; color: "white"; font.pixelSize: 28; font.family: "Inter"; font.weight: Font.DemiBold
                    selectByMouse: true; maximumLength: 40; clip: true
                    onAccepted: { backend.renameFolder(w.openFolder, text); input.forceActiveFocus() }
                    Keys.onEscapePressed: w.back() }
                GridView { id: fgv; x: (panel.fw - panel.cols * panel.fc) / 2; y: 110; width: panel.cols * panel.fc; height: panel.rows * panel.fc
                    cellWidth: panel.fc; cellHeight: panel.fc; interactive: false
                    model: folderView.fdata ? folderView.fdata.apps : []
                    delegate: Item { id: fit; width: panel.fc; height: panel.fc
                        readonly property real lag: Math.min(index, 11) * 0.025 * folderView.lagK
                        readonly property real ei: Math.max(0, (panel.e - lag) / (1 - lag))
                        readonly property real mz: folderView.from.width
                        readonly property point slot: Qt.point(mz * (0.29 + 0.21 * (Math.min(index, 8) % 3)), mz * (0.29 + 0.21 * Math.floor(Math.min(index, 8) / 3)))
                        opacity: index < 9 ? 1 : Math.min(1, ei)
                        transform: Translate {
                            x: folderView.mix(folderView.from.x + fit.slot.x, panel.fx + fgv.x + fit.x + panel.fc / 2, fit.ei) - (panel.x + fgv.x + fit.x + panel.fc / 2)
                            y: folderView.mix(folderView.from.y + fit.slot.y, panel.fy + fgv.y + fit.y + panel.fc / 2, fit.ei) - (panel.y + fgv.y + fit.y + panel.fc / 2) }
                        Column { anchors.centerIn: parent; spacing: 6
                            Image { scale: folderView.mix(fit.mz * 0.18 / width, 1, fit.ei) * (fma.pressed && !appGrid.dragging ? 0.92 : 1); mipmap: true
                                    width: Math.round(84 * appGrid.cs); height: width; sourceSize: Qt.size(192, 192); anchors.horizontalCenter: parent.horizontalCenter
                                    source: w.pic(modelData.icon, modelData.id || modelData.arg || "") }
                            Text { Rectangle { z: -1; anchors.centerIn: parent; width: parent.contentWidth + 18; height: parent.contentHeight + 6; radius: height / 2; color: "#80000000" }
opacity: Math.max(0, (panel.ec - 0.6) / 0.4); width: panel.fc - 10; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: modelData.title
                                   color: "white"; font.pixelSize: Math.round(13 * appGrid.cs); font.family: "Inter" } }
                        MouseArea { id: fma; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; preventStealing: true
                            property real px: 0; property real py: 0; property bool moved: false
                            onPressed: (m) => { var g = mapToItem(card, m.x, m.y); px = g.x; py = g.y; moved = false }
                            onPositionChanged: (m) => {
                                if (!(m.buttons & Qt.LeftButton)) return
                                var g = mapToItem(card, m.x, m.y)
                                if (!appGrid.dragging) {
                                    if (Math.abs(g.x - px) + Math.abs(g.y - py) < 12) return
                                    moved = true; appGrid.dragIndex = -1
                                    appGrid.dragItem = {kind: "app", id: modelData.id, tok: "a:" + modelData.id, icon: modelData.icon, title: modelData.title, apps: []}
                                    appGrid.dragging = true
                                }
                                ghost.x = g.x - ghost.width / 2; ghost.y = g.y - ghost.height / 2
                                appGrid.nearDock = g.y > card.height - appGrid.dockZone; appGrid.nearDesk = g.y < 96 * appGrid.cs
                            }
                            onReleased: (m) => { if (appGrid.dragging && moved) { var g = mapToItem(card, m.x, m.y); folderView.endFolderDrag(g.x, g.y, modelData.id) } }
                            onCanceled: appGrid.cancelDrag()
                            onClicked: (m) => {
                                if (moved) return
                                if (m.button === Qt.RightButton) w.itemMenu({kind: "app", id: modelData.id, title: modelData.title}, w.openFolder, mapToItem(card, m.x, m.y))
                                else backend.launchApp(modelData.id) } } } }
            }
        }
        Item { id: ctx; anchors.fill: parent; z: 80; visible: false
            property var entries: []
            property real mx: 0; property real my: 0
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: ctx.visible = false }
            Rectangle { x: Math.max(10, Math.min(ctx.mx, parent.width - width - 10)); y: Math.max(10, Math.min(ctx.my, parent.height - height - 10))
                width: 240; height: mcol.height + 12; radius: 14; color: "#eb1e1e24"; border.width: 1; border.color: "#44ffffff"
                Column { id: mcol; x: 6; y: 6; width: parent.width - 12
                    Repeater { model: ctx.entries
                        Rectangle { width: mcol.width; height: 34; radius: 8; color: cma.containsMouse ? "#0a6cff" : "transparent"
                            Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: "white"; font.pixelSize: 14; font.family: "Inter" }
                            MouseArea { id: cma; anchors.fill: parent; hoverEnabled: true; onClicked: { ctx.visible = false; modelData.a() } } } } } }
        }
    }
    MouseArea { anchors.fill: parent; z: -1; onClicked: { if (w.editMode) w.editMode = false; else w.leave() } }
}
