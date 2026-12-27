import QtQuick
import QtQuick.Window
import "../../ui"

GlassApp {
    id: w
    title: qsTr("Заметки"); accent: "#ff9f0a"; hint: qsTr("Поиск"); cur: "all"; width: 1040; height: 680
    items: { var a = [{t: qsTr("Заметки")}, {k: "all", n: qsTr("Все заметки"), i: "text"}, {k: "pin", n: qsTr("Закреплённые"), i: "pin"}, {k: "todo", n: qsTr("Списки дел"), i: "check"}]; if (app.files.length) a.push({t: qsTr("Открытые файлы")}); for (var i = 0; i < app.files.length; i++) a.push({k: app.files[i].path, n: app.files[i].name, i: "doc"}); return a }
    property string path: ""; property bool plain: false; property bool ro: false; property bool dirty: false; property bool loading: false; property var drafts: ({})
    readonly property bool file: plain; readonly property var list: { app.rev; return app.notes(plain ? "all" : cur, q) }
    readonly property int listW: plain && q === "" ? 0 : Math.max(220, Math.min(290, pageW * 0.32))
    Component.onCompleted: { app.paint(ed.textDocument, false); var p = app.begin(); if (p !== "") open(p); else if (list.length) open(list[0].p); else fresh() }
    Connections { target: app
        function onToast(s) { tst.text = s; tstA.restart() }
        function onMoved(a, b) { if (w.path === a) w.path = b }
        function onShow(p) { if (w.visibility === Window.Minimized) w.showNormal(); w.raise(); w.requestActivate(); if (p !== "") w.open(p) } }
    Timer { id: saver; interval: 500; onTriggered: w.flush() }
    function flush() { saver.stop(); if (!dirty || plain) return; var p = app.save(path, ed.text); if (p !== "" || ed.text.trim() === "") { dirty = false; path = p } }
    function put(t) { loading = true; ed.text = t; ed.cursorPosition = 0; fl.contentY = 0; loading = false; dirty = false }
    function leave() { if (plain) { if (dirty) { var d = drafts; d[path] = ed.text; drafts = d } } else { flush(); app.leave(path, ed.text) } }
    function open(p) { if (p === path && p !== "") return; leave(); var r = app.load(p); if (r.err) { tst.text = r.err; tstA.restart(); app.forget(p); if (plain) { cur = "all"; plain = false; path = ""; put("") } return }
        plain = app.foreign(p); if (plain) cur = p; else if (cur.charAt(0) === "/") cur = "all"; path = p; ro = r.ro; app.paint(ed.textDocument, plain); put(r.text); if (plain && drafts[p] !== undefined) { ed.text = drafts[p]; dirty = true; delete drafts[p] } if (plain) ed.forceActiveFocus() }
    function fresh() { leave(); plain = false; ro = false; if (cur.charAt(0) === "/") cur = "all"; path = ""; app.paint(ed.textDocument, false); put(""); ed.forceActiveFocus() }
    function drop() { if (plain) { shutFile(); return } var p = path, i = list.findIndex(x => x.p === p); saver.stop(); dirty = false; if (p !== "" && !app.trash(p)) return; path = ""; put(""); if (list.length) open(list[Math.min(Math.max(i, 0), list.length - 1)].p) }
    function store(force) { if (!plain) { flush(); return true } if (ro) { tst.text = qsTr("Файл открыт только для чтения"); tstA.restart(); return false } var r = app.saveFile(path, ed.text, force); if (r === "changed") { ask.show(qsTr("Файл изменён другой программой"), qsTr("Если сохранить, те изменения пропадут."), qsTr("Сохранить"), () => w.store(true), "", null); return false } if (r === "ok") { dirty = false; return true } return false }
    function gone() { var p = path; dirty = false; path = ""; plain = false; cur = "all"; put(""); app.forget(p); if (list.length) open(list[0].p) }
    function shutFile() { if (!dirty) { gone(); return } ask.show(qsTr("Сохранить изменения?"), path.split("/").pop(), qsTr("Сохранить"), () => { if (w.store(false)) w.gone() }, qsTr("Не сохранять"), () => w.gone()) }
    onPicked: (k) => { if (k.charAt(0) === "/") open(k); else if (plain) { leave(); plain = false; path = ""; app.paint(ed.textDocument, false); put(""); if (list.length) open(list[0].p) } }
    onClosing: (e) => { leave(); if (!plain && Object.keys(drafts).length === 0) return; var n = Object.keys(drafts); if (n.length) { e.accepted = false; if (path !== n[0]) { dirty = false; open(n[0]) } else { delete drafts[path] } dirty = true
        ask.show(qsTr("Сохранить изменения?"), n[0].split("/").pop(), qsTr("Сохранить"), () => { if (w.store(false)) w.close() }, qsTr("Не сохранять"), () => { w.dirty = false; w.close() }) } }
    onKey: (e) => { if (e.modifiers & Qt.ControlModifier) hot(e) }
    function hot(e) { if (!(e.modifiers & Qt.ControlModifier)) return false; e.accepted = true
        if (e.key === Qt.Key_N) fresh(); else if (e.key === Qt.Key_S) { if (store(false) && !plain) { tst.text = qsTr("Заметки сохраняются сами"); tstA.restart() } } else if (e.key === Qt.Key_W || e.key === Qt.Key_Q) close(); else if (e.key === Qt.Key_L && e.modifiers & Qt.ShiftModifier) todo(); else { e.accepted = false; return false } return true }

    function bol(p) { return ed.text.lastIndexOf("\n", p - 1) + 1 }
    function eol(p) { var i = ed.text.indexOf("\n", p); return i < 0 ? ed.text.length : i }
    function todo() { if (ro || plain) return; var a = bol(ed.selectionStart), b = eol(ed.selectionEnd), ls = ed.text.slice(a, b).split("\n"), has = ls.every(l => l === "" || /^[\u2610\u2611] /.test(l)) && ls.some(l => l !== ""), p = a
        for (var i = 0; i < ls.length; i++) { var l = ls[i]; if (has) { if (l !== "") { ed.remove(p, p + 2); p += l.length - 1 } else p++ } else if (/^[\u2610\u2611] /.test(l) || (l === "" && ls.length > 1)) p += l.length + 1; else { ed.insert(p, "\u2610 "); p += l.length + 3 } } ed.forceActiveFocus() }
    function enter() { var a = bol(ed.cursorPosition), l = ed.text.slice(a, ed.cursorPosition), m = /^([\u2610\u2611] |[-*•] |(\d+)([.)]) )/.exec(l); if (!m || plain) return false
        if (l === m[1] && eol(ed.cursorPosition) === ed.cursorPosition) { ed.remove(a, ed.cursorPosition); return true }
        ed.insert(ed.cursorPosition, "\n" + (m[2] ? (parseInt(m[2]) + 1) + m[3] + " " : /[\u2610\u2611]/.test(m[1]) ? "\u2610 " : m[1])); return true }

    Item { id: side; width: w.listW; height: parent.height; clip: true; visible: width > 0
        ListView { id: lv; anchors.fill: parent; model: w.list.length; boundsBehavior: Flickable.StopAtBounds; cacheBuffer: 600
            header: Item { width: 1; height: 66 } footer: Item { width: 1; height: 16 }
            delegate: Item { id: row; readonly property var n: w.list[index] || ({}); readonly property bool on: n.p === w.path && w.path !== ""; readonly property int gh: n.g ? 30 : 0; width: lv.width; height: gh + 66
                Text { visible: row.gh > 0; x: 20; y: 10; text: row.n.g || ""; color: w.sub; font.pixelSize: 12; font.weight: Font.DemiBold; font.family: "Inter" }
                Rectangle { x: 10; y: row.gh + 1; width: parent.width - 16; height: 64; radius: 14; color: row.on ? (w.dark ? "#59ff9f0a" : "#40ffb340") : lm.containsMouse ? w.hover : "transparent"; Behavior on color { ColorAnimation { duration: 130 } }
                    Text { id: nt; x: 12; y: 10; width: parent.width - 24 - (row.n.pin ? 18 : 0); elide: Text.ElideRight; textFormat: Text.PlainText; text: row.n.t || ""; color: w.fg; font.pixelSize: 14; font.weight: Font.DemiBold; font.family: "Inter" }
                    Icon { visible: row.n.pin === true; anchors.right: parent.right; anchors.rightMargin: 11; y: 12; n: "pin"; sz: 13; c: w.accent }
                    Text { id: nd; x: 12; y: 35; text: row.n.d || ""; color: w.fg; opacity: 0.8; font.pixelSize: 12; font.family: "Inter" }
                    Icon { visible: !!row.n.todo; x: 12 + nd.implicitWidth + 7; y: 37; n: "check"; sz: 11; c: w.sub }
                Text { x: 12 + nd.implicitWidth + 7 + (row.n.todo ? 15 : 0); y: 35; width: parent.width - x - 12; elide: Text.ElideRight; textFormat: Text.PlainText; text: (row.n.todo ? row.n.todo + "  " : "") + (row.n.s || ""); color: w.sub; font.pixelSize: 12; font.family: "Inter" }
                    MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; onClicked: w.open(row.n.p) } } } }
        Text { anchors.centerIn: parent; visible: w.list.length === 0; width: parent.width - 30; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; text: w.q !== "" ? qsTr("Ничего не нашлось") : w.cur === "pin" ? qsTr("Нет закреплённых") : w.cur === "todo" ? qsTr("Нет списков дел") : qsTr("Заметок пока нет"); color: w.sub; font.pixelSize: 13; font.family: "Inter" }
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: w.line } }

    Flickable { id: fl; x: w.listW; width: parent.width - x; height: parent.height; clip: true; contentWidth: width; contentHeight: Math.max(height, ed.y + ed.height + 60); boundsBehavior: Flickable.StopAtBounds; interactive: contentHeight > height; pressDelay: 0
        function see(r) { var t = ed.y + r.y; if (t < contentY + 74) contentY = Math.max(0, t - 74); else if (t + r.height > contentY + height - 24) contentY = Math.min(contentHeight - height, t + r.height - height + 24) }
        MouseArea { width: fl.width; height: fl.contentHeight; cursorShape: Qt.IBeamCursor; onClicked: { ed.forceActiveFocus(); ed.cursorPosition = ed.text.length } }
        TextEdit { id: ed; x: Math.max(28, (fl.width - 760) / 2); y: 78; width: fl.width - 2 * x; textFormat: TextEdit.PlainText; wrapMode: TextEdit.Wrap; readOnly: w.ro; selectByMouse: true; persistentSelection: true; color: w.fg; selectionColor: "#80ffb340"; selectedTextColor: w.fg
            font.family: w.plain ? "monospace" : "Inter"; font.pixelSize: w.plain ? 14 : 16
            onTextChanged: if (!w.loading) { w.dirty = true; if (!w.plain) saver.restart() }
            onCursorRectangleChanged: if (activeFocus) fl.see(cursorRectangle)
            Keys.onPressed: (e) => { if (w.hot(e)) return; if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier) && ed.selectedText === "" && w.enter()) e.accepted = true; else if (e.modifiers & Qt.ControlModifier && e.key === Qt.Key_F) w.key(e) }
            Text { visible: !ed.text && !w.plain; text: qsTr("Заголовок"); color: w.sub; opacity: 0.6; font.pixelSize: 27; font.weight: Font.Bold; font.family: "Inter" }
            TapHandler { acceptedButtons: Qt.LeftButton; gesturePolicy: TapHandler.DragThreshold
                onTapped: (pt) => { var p = ed.positionAt(pt.position.x, pt.position.y), a = w.bol(p), c = ed.text.charAt(a)
                    if (!w.plain && !w.ro && (c === "\u2610" || c === "\u2611") && pt.position.x < 26 && p - a < 2) { var k = ed.cursorPosition; ed.insert(a + 1, c === "\u2610" ? "\u2611" : "\u2610"); ed.remove(a, a + 1); ed.cursorPosition = k; return }
                    if (point.modifiers & Qt.ControlModifier) { var m = /https?:\/\/[^\s<>"]+$/.exec(ed.text.slice(a, p)); if (m || /^https?:/.test(ed.text.slice(p))) { var s = m ? a + m.index : p; app.link(/^[^\s<>"]+/.exec(ed.text.slice(s))[0]) } } } } } }

    over: [
        GlassBar { x: w.listW > 0 ? 14 : 20; y: 12; visible: w.listW > 0; width: w.listW - 26; height: 42; backdrop: w.layerItem; dark: w.dark
            Text { x: 16; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.StyledText; text: "<b>" + (w.q !== "" ? qsTr("Поиск") : w.cur === "pin" ? qsTr("Закреплённые") : w.cur === "todo" ? qsTr("Списки дел") : qsTr("Заметки")) + "</b>  " + w.list.length; color: w.fg; font.pixelSize: 14; font.family: "Inter" }
            TapIcon { anchors.right: parent.right; anchors.rightMargin: 5; anchors.verticalCenter: parent.verticalCenter; n: "compose"; c: w.accent; sz: 19; tip: qsTr("Новая заметка"); onClicked: w.fresh() } },
        GlassBar { visible: w.plain; x: 14; y: 12; width: Math.min(w.pageW * 0.5, fn.implicitWidth + 36); height: 42; backdrop: w.layerItem; dark: w.dark
            Text { id: fn; x: 18; width: parent.width - 32; elide: Text.ElideMiddle; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: w.path.split("/").pop() + (w.dirty ? "  •" : "") + (w.ro ? qsTr("  (только чтение)") : ""); color: w.fg; font.pixelSize: 14; font.weight: Font.DemiBold; font.family: "Inter" } },
        GlassBar { anchors.right: parent.right; anchors.rightMargin: 14; y: 12; width: tools.width + 12; height: 42; backdrop: w.layerItem; dark: w.dark
            Row { id: tools; x: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                TapIcon { visible: w.plain; n: "compose"; c: w.fg; tip: qsTr("Новая заметка"); onClicked: w.fresh() }
                TapIcon { visible: !w.plain; n: "check"; c: w.fg; tip: qsTr("Список дел"); onClicked: w.todo() }
                TapIcon { visible: !w.plain; n: "pin"; c: w.fg; on: (app.rev, w.path !== "" && app.pinned(w.path)); onColor: w.accent; tip: qsTr("Закрепить"); onClicked: if (w.path !== "") app.pin(w.path) }
                TapIcon { visible: w.plain && !w.ro; n: "save"; c: w.dirty ? w.accent : w.fg; tip: qsTr("Сохранить"); onClicked: w.store(false) }
                TapIcon { n: "copy"; c: w.fg; tip: qsTr("Скопировать всё"); onClicked: { var a = ed.selectionStart, b = ed.selectionEnd, k = ed.cursorPosition; ed.selectAll(); ed.copy(); ed.deselect(); ed.cursorPosition = k; if (a !== b) ed.select(a, b); tst.text = qsTr("Скопировано"); tstA.restart() } }
                TapIcon { n: w.plain ? "close" : "trash"; c: w.fg; tip: w.plain ? qsTr("Закрыть файл") : qsTr("Удалить"); onClicked: w.drop() } } },
        GlassBar { id: toast; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 62; width: tst.implicitWidth + 40; height: 42; backdrop: w.layerItem; dark: w.dark; opacity: 0; visible: opacity > 0
            Text { id: tst; anchors.centerIn: parent; color: w.fg; font.pixelSize: 13; font.weight: Font.Medium; font.family: "Inter" }
            SequentialAnimation { id: tstA; NumberAnimation { target: toast; property: "opacity"; to: 1; duration: 160 } PauseAnimation { duration: 1700 } NumberAnimation { target: toast; property: "opacity"; to: 0; duration: 260 } } },
        Item { id: ask; anchors.fill: parent; visible: k > 0; property real k: up ? 1 : 0; property bool up: false; property string a; property string b; property string yes; property string no; property var fy: null; property var fn: null
            Behavior on k { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            function show(a, b, yes, fy, no, fn) { ask.a = a; ask.b = b; ask.yes = yes; ask.fy = fy; ask.no = no; ask.fn = fn; up = true }
            Rectangle { anchors.fill: parent; radius: 18; color: "black"; opacity: 0.28 * ask.k; MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: ask.up = false } }
            GlassBar { width: 320; height: 128 + (ask.no !== "" ? 42 : 0) + 42; x: (parent.width - width) / 2; y: (parent.height - height) / 2; radius: 26; blurPx: 16; backdrop: w.layerItem; dark: w.dark; opacity: ask.k; scale: 0.94 + 0.06 * ask.k
                Text { x: 20; y: 22; width: parent.width - 40; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: ask.a; color: w.fg; font.pixelSize: 15; font.weight: Font.Bold; font.family: "Inter" }
                Text { x: 20; y: 46; width: parent.width - 40; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle; textFormat: Text.PlainText; text: ask.b; color: w.sub; font.pixelSize: 12; font.family: "Inter" }
                Column { x: 18; y: 76; width: parent.width - 36; spacing: 6
                    Repeater { model: [ask.yes, ask.no, qsTr("Отменить")]
                        Rectangle { visible: modelData !== ""; width: parent.width; height: 36; radius: 18; color: index === 0 ? w.accent : w.fill; Goo {}
                            Text { anchors.centerIn: parent; text: modelData; color: index === 0 ? "white" : w.fg; font.pixelSize: 13; font.weight: Font.DemiBold; font.family: "Inter" }
                            MouseArea { anchors.fill: parent; onClicked: { ask.up = false; if (index === 0) ask.fy(); else if (index === 1) ask.fn() } } } } } } }
    ]
}