import QtQuick
import QtQuick.Window
import QtMultimedia
import "../../ui"

GlassApp {
    id: w
    title: qsTr("Музыка"); accent: "#fa2d48"; hint: qsTr("Песня, альбом, исполнитель"); cur: "recent"
    items: [{t: qsTr("Медиатека")}, {k: "recent", n: qsTr("Недавние"), i: "clock"}, {k: "albums", n: qsTr("Альбомы"), i: "album"}, {k: "songs", n: qsTr("Песни"), i: "note"}, {k: "artists", n: qsTr("Исполнители"), i: "person"}]
    property var album: null; property string artist: ""
    onPicked: { album = null; artist = "" }
    onQChanged: if (q !== "") { album = null; artist = "" }
    property var queue: []; property var order: []; property int at: -1; property bool shuf: false; property int rep: 0
    readonly property var tr: at >= 0 && at < order.length ? queue[order[at]] : null
    readonly property bool playing: mp.playbackState === MediaPlayer.PlayingState
    function mix(first) { var a = []; for (var i = 0; i < queue.length; i++) a.push(i); if (shuf) { for (i = a.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)), t = a[i]; a[i] = a[j]; a[j] = t } a.splice(a.indexOf(first), 1); a.unshift(first) } order = a; at = shuf ? 0 : first }
    function play(list, i, sh) { if (!list || !list.length) return; if (sh !== undefined) shuf = sh; queue = list; mix(i === undefined ? (shuf ? Math.floor(Math.random() * list.length) : 0) : i); go() }
    function go() { if (!tr) return; mp.source = tr.url; mp.play(); push() }
    function toggle() { if (!tr) { play(app.tracks); return } playing ? mp.pause() : mp.play() }
    function next(user) { if (rep === 2 && !user) { mp.position = 0; mp.play(); return } if (at + 1 < order.length) { at++; go() } else if (rep > 0 && order.length) { at = 0; go() } else mp.stop() }
    function prev() { if (mp.position > 4000 || at <= 0) mp.position = 0; else { at--; go() } }
    function setShuf(v) { shuf = v; if (tr) { var c = order[at]; mix(c) } }
    function push() { app.state(tr || {}, playing, mp.position, out.volume) }
    function mm(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + ("0" + s % 60).slice(-2) }
    MediaPlayer { id: mp; audioOutput: AudioOutput { id: out; volume: app.volume }
        onPlaybackStateChanged: w.push()
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.EndOfMedia) w.next(false)
        onErrorOccurred: (e, s) => { if (w.at + 1 < w.order.length) skip.restart() } }
    Timer { id: skip; interval: 400; onTriggered: w.next(true) }
    Timer { interval: 1000; repeat: true; running: w.playing; onTriggered: w.push() }
    Connections { target: app
        function onOpened(l) { w.play(l, 0) }
        function onCommand(c, v) { if (c === "PlayPause") w.toggle(); else if (c === "Play") mp.play(); else if (c === "Pause" || c === "Stop") mp.pause(); else if (c === "Next") w.next(true); else if (c === "Previous") w.prev()
            else if (c === "Seek") mp.position = Math.max(0, mp.position + v); else if (c === "SetPosition") mp.position = v; else if (c === "Volume") out.volume = v; else if (c === "Raise") { w.raise(); w.requestActivate() } else if (c === "Quit") w.close() } }
    onKey: (e) => { if (e.key === Qt.Key_Space) { toggle(); e.accepted = true } else if (e.key === Qt.Key_Escape || e.key === Qt.Key_Backspace) { album = null; e.accepted = true }
        else if (e.modifiers & Qt.ControlModifier && e.key === Qt.Key_Right) next(true); else if (e.modifiers & Qt.ControlModifier && e.key === Qt.Key_Left) prev() }
    function hit(s) { return s.toLowerCase().indexOf(q) >= 0 }
    readonly property var shownAlbums: { if (q !== "") return app.albums.filter(a => hit(a.title) || hit(a.artist)); if (artist !== "") return app.albums.filter(a => a.artist === artist); return cur === "recent" ? app.recent : app.albums }
    readonly property var shownSongs: q !== "" ? app.tracks.filter(t => hit(t.title) || hit(t.artist) || hit(t.album)) : app.tracks

    component H1: Text { color: w.fg; font.pixelSize: 28; font.weight: Font.Bold; font.family: "Inter" }
    component Play: Rectangle { id: pb; property string label; property string ic; property bool main: true; signal clicked(); width: 128; height: 36; radius: 18; color: main ? w.accent : w.fill; Goo {}
        Row { anchors.centerIn: parent; spacing: 7; Icon { n: pb.ic; sz: 15; c: pb.main ? "white" : w.accent; anchors.verticalCenter: parent.verticalCenter } Text { text: pb.label; color: pb.main ? "white" : w.accent; font.pixelSize: 13; font.weight: Font.DemiBold; font.family: "Inter" } }
        MouseArea { anchors.fill: parent; onClicked: pb.clicked() } }
    component Song: Rectangle { id: sg; property var t; property int num: 0; property bool cov: true; signal go(); readonly property bool now: w.tr !== null && w.tr.path === t.path
        height: 52; radius: 12; color: sgm.containsMouse ? w.hover : "transparent"
        Image { visible: sg.cov; x: 10; y: 7; width: 38; height: 38; source: sg.cov ? sg.t.cover : ""; sourceSize: Qt.size(76, 76); asynchronous: true }
        Text { visible: !sg.cov && !sg.now; x: 10; width: 30; height: parent.height; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: sg.num; color: w.sub; font.pixelSize: 13; font.family: "Inter" }
        Row { visible: sg.now; x: sg.cov ? 19 : 16; anchors.verticalCenter: parent.verticalCenter; height: 16; spacing: 2
            Repeater { model: 4; Rectangle { width: 3; radius: 1.5; anchors.bottom: parent.bottom; color: sg.cov ? "white" : w.accent; height: 4
                SequentialAnimation on height { running: sg.now && w.playing && w.visible; loops: Animation.Infinite; NumberAnimation { to: 15 - index * 2; duration: 260 + index * 70; easing.type: Easing.InOutSine } NumberAnimation { to: 4; duration: 300 + index * 50; easing.type: Easing.InOutSine } } } } }
        Column { x: sg.cov ? 60 : 50; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 70; spacing: 2
            Text { width: parent.width; elide: Text.ElideRight; text: sg.t.title; color: sg.now ? w.accent : w.fg; font.pixelSize: 13; font.weight: Font.Medium; font.family: "Inter" }
            Text { width: parent.width; elide: Text.ElideRight; visible: sg.cov; text: sg.t.artist + (sg.t.album ? " \u2014 " + sg.t.album : ""); color: w.sub; font.pixelSize: 12; font.family: "Inter" } }
        Text { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: w.mm(sg.t.dur); color: w.sub; font.pixelSize: 12; font.family: "Inter" }
        MouseArea { id: sgm; anchors.fill: parent; hoverEnabled: true; onDoubleClicked: sg.go(); onClicked: if (sg.now) w.toggle() } }

    GridView { id: grid; anchors.fill: parent; anchors.leftMargin: 20; anchors.rightMargin: 8; visible: w.album === null && (w.q !== "" ? w.shownAlbums.length > 0 && w.shownSongs.length === 0 : w.cur === "recent" || w.cur === "albums" || w.artist !== "")
        readonly property int cols: Math.max(2, Math.floor(width / 190)); cellWidth: Math.floor(width / cols); cellHeight: cellWidth + 44; model: visible ? w.shownAlbums : []; clip: true; cacheBuffer: 600
        header: Item { width: grid.width; height: 84; H1 { x: 6; y: 34; text: w.artist !== "" ? w.artist : w.cur === "recent" ? qsTr("Недавно добавленные") : qsTr("Альбомы") } }
        footer: Item { width: 1; height: 90 }
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 260 } }
        delegate: Item { width: grid.cellWidth; height: grid.cellHeight
            Image { id: cv; x: 6; y: 0; width: parent.width - 18; height: width; source: modelData.cover; sourceSize: Qt.size(360, 360); asynchronous: true; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } } scale: ama.pressed ? 0.96 : 1; Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 9; width: 38; height: 38; radius: 19; color: "#d9ffffff"; opacity: ama.containsMouse || pma.containsMouse ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: 140 } } Goo {}
                    Icon { anchors.centerIn: parent; anchors.horizontalCenterOffset: 1; n: "play"; sz: 17; c: w.accent } } }
            MouseArea { id: ama; anchors.fill: cv; hoverEnabled: true; onClicked: w.album = modelData }
            MouseArea { id: pma; x: cv.x + cv.width - 50; y: cv.y + cv.height - 50; width: 46; height: 46; hoverEnabled: true; onClicked: w.play(modelData.tracks, 0, false) }
            Text { x: 6; y: cv.height + 7; width: cv.width; elide: Text.ElideRight; text: modelData.title; color: w.fg; font.pixelSize: 13; font.weight: Font.Medium; font.family: "Inter" }
            Text { x: 6; y: cv.height + 24; width: cv.width; elide: Text.ElideRight; text: modelData.artist; color: w.sub; font.pixelSize: 12; font.family: "Inter" } } }
    ListView { id: songs; anchors.fill: parent; anchors.margins: 14; anchors.topMargin: 0; anchors.bottomMargin: 0; visible: w.album === null && w.artist === "" && (w.q !== "" ? w.shownSongs.length > 0 : w.cur === "songs"); model: visible ? w.shownSongs : []; clip: true
        header: Item { width: songs.width; height: 88; H1 { x: 12; y: 34; text: w.q !== "" ? qsTr("Результаты") : qsTr("Песни") } Play { anchors.right: parent.right; anchors.rightMargin: 8; y: 34; label: qsTr("Перемешать"); ic: "shuffle"; main: false; onClicked: w.play(w.shownSongs, undefined, true) } }
        footer: Item { width: 1; height: 90 }
        delegate: Song { width: songs.width; t: modelData; onGo: w.play(w.shownSongs, index, false) } }
    ListView { id: arts; anchors.fill: parent; anchors.margins: 14; anchors.topMargin: 0; anchors.bottomMargin: 0; visible: w.album === null && w.q === "" && w.cur === "artists" && w.artist === ""; model: visible ? app.artists : []; clip: true
        header: Item { width: 1; height: 84; H1 { x: 12; y: 34; text: qsTr("Исполнители") } } footer: Item { width: 1; height: 90 }
        delegate: Rectangle { width: arts.width; height: 64; radius: 14; color: arm.containsMouse ? w.hover : "transparent"
            Image { x: 10; y: 8; width: 48; height: 48; source: modelData.cover; sourceSize: Qt.size(96, 96); asynchronous: true }
            Text { x: 72; y: 14; text: modelData.name; color: w.fg; font.pixelSize: 14; font.weight: Font.DemiBold; font.family: "Inter"; width: parent.width - 120; elide: Text.ElideRight }
            Text { x: 72; y: 34; text: qsTr("Альбомов: ") + modelData.n + qsTr(", песен: ") + modelData.songs; color: w.sub; font.pixelSize: 12; font.family: "Inter" }
            Icon { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; n: "fwd"; sz: 13; c: w.sub }
            MouseArea { id: arm; anchors.fill: parent; hoverEnabled: true; onClicked: w.artist = modelData.name } } }
    ListView { id: alb; anchors.fill: parent; visible: opacity > 0; opacity: w.album !== null ? 1 : 0; enabled: w.album !== null; Behavior on opacity { NumberAnimation { duration: 220 } }
        property var a: null; Connections { target: w; function onAlbumChanged() { if (w.album) { alb.a = w.album; alb.positionViewAtBeginning() } } }
        transform: Translate { y: (1 - alb.opacity) * 26 } model: a ? a.tracks : []; clip: true
        header: Item { width: alb.width; height: 292
            Rectangle { width: parent.width; height: 292; topLeftRadius: 18; topRightRadius: 18; gradient: Gradient { GradientStop { position: 0; color: alb.a ? alb.a.color : "gray" } GradientStop { position: 1; color: w.paneBg } } opacity: 0.85 }
            Image { x: 32; y: 64; width: 200; height: 200; source: alb.a ? alb.a.cover : ""; sourceSize: Qt.size(480, 480) }
            Column { x: 258; y: 92; width: parent.width - 290; spacing: 6
                Text { width: parent.width; text: alb.a ? alb.a.title : ""; color: w.fg; font.pixelSize: 28; font.weight: Font.Bold; font.family: "Inter"; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
                Text { width: parent.width; text: alb.a ? alb.a.artist : ""; color: w.accent; font.pixelSize: 17; font.weight: Font.Medium; font.family: "Inter"; elide: Text.ElideRight }
                Text { text: alb.a ? [alb.a.year, qsTr("песен: ") + alb.a.tracks.length, Math.round(alb.a.tracks.reduce((s, t) => s + t.dur, 0) / 60) + qsTr(" мин")].filter(x => x).join("  \u00b7  ") : ""; color: w.sub; font.pixelSize: 12; font.family: "Inter" }
                Item { width: 1; height: 8 }
                Row { spacing: 10; Play { label: qsTr("Слушать"); ic: "play"; onClicked: w.play(alb.a.tracks, 0, false) } Play { label: qsTr("Перемешать"); ic: "shuffle"; main: false; onClicked: w.play(alb.a.tracks, undefined, true) } } } }
        footer: Item { width: 1; height: 100 }
        delegate: Song { x: 20; width: alb.width - 40; height: 44; cov: false; num: index + 1; t: modelData; onGo: w.play(alb.a.tracks, index, false) } }
    Column { anchors.centerIn: parent; spacing: 12; visible: w.album === null && (w.q !== "" ? w.shownAlbums.length === 0 && w.shownSongs.length === 0 : app.tracks.length === 0)
        Icon { anchors.horizontalCenter: parent.horizontalCenter; n: "note"; sz: 64; c: w.sub }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: w.q !== "" ? qsTr("Ничего не нашлось") : app.busy ? qsTr("Собираю медиатеку…") : qsTr("Здесь появится ваша музыка"); color: w.fg; font.pixelSize: 20; font.weight: Font.Bold; font.family: "Inter" }
        Text { anchors.horizontalCenter: parent.horizontalCenter; visible: w.q === "" && !app.busy; text: qsTr("Положите песни в папку «Музыка»: они добавятся сами"); color: w.sub; font.pixelSize: 13; font.family: "Inter" }
        Play { anchors.horizontalCenter: parent.horizontalCenter; visible: w.q === "" && !app.busy; width: 170; label: qsTr("Открыть папку"); ic: "folder"; onClicked: app.openFolder() } }

    over: [
        GlassTap { visible: w.album !== null || w.artist !== ""; x: 14; y: 14; backdrop: w.layerItem; dark: w.dark; n: "back"; c: w.fg; tip: qsTr("Назад"); onClicked: { if (w.album !== null) w.album = null; else w.artist = "" } },
        GlassBar { id: bar; width: Math.min(740, w.pageW - 28); height: 62; x: (w.pageW - width) / 2; y: w.pageH - height - 14; backdrop: w.layerItem; dark: w.dark
            readonly property bool slim: width < 620
            Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                TapIcon { visible: !bar.slim; n: "shuffle"; sz: 17; c: w.fg; on: w.shuf; onColor: w.accent; tip: qsTr("Вперемешку"); anchors.verticalCenter: parent.verticalCenter; onClicked: w.setShuf(!w.shuf) }
                TapIcon { n: "prev"; sz: 21; c: w.fg; tip: qsTr("Назад"); anchors.verticalCenter: parent.verticalCenter; onClicked: w.prev() }
                TapIcon { width: 42; n: w.playing ? "pause" : "play"; sz: 25; c: w.fg; tip: qsTr("Слушать"); onClicked: w.toggle() }
                TapIcon { n: "next"; sz: 21; c: w.fg; tip: qsTr("Дальше"); anchors.verticalCenter: parent.verticalCenter; onClicked: w.next(true) }
                TapIcon { visible: !bar.slim; n: "repeat"; sz: 17; c: w.fg; on: w.rep > 0; onColor: w.accent; tip: qsTr("Повтор"); anchors.verticalCenter: parent.verticalCenter; onClicked: w.rep = (w.rep + 1) % 3
                    Text { visible: w.rep === 2; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 3; text: "1"; color: w.accent; font.pixelSize: 10; font.bold: true } } }
            Image { id: art; x: bar.slim ? 140 : 214; anchors.verticalCenter: parent.verticalCenter; width: 42; height: 42; visible: w.tr !== null; source: w.tr ? w.tr.cover : ""; sourceSize: Qt.size(84, 84) }
            Column { x: art.x + 52; y: 9; width: vol.x - x - 16; spacing: 0; visible: w.tr !== null
                Text { width: parent.width; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; textFormat: Text.StyledText; text: w.tr ? "<b>" + w.tr.title.replace(/&/g, "&amp;").replace(/</g, "&lt;") + "</b>  " + w.tr.artist.replace(/&/g, "&amp;").replace(/</g, "&lt;") : ""; color: w.fg; font.pixelSize: 12; font.family: "Inter" }
                Item { width: parent.width; height: 24
                    Text { anchors.verticalCenter: parent.verticalCenter; text: w.mm(mp.position / 1000); color: w.sub; font.pixelSize: 10; font.family: "Inter" }
                    GlassSlider { x: 34; width: parent.width - 68; height: 24; thumb: false; th: 5; dark: w.dark; accent: w.fg; v: mp.duration > 0 ? mp.position / mp.duration : 0; onMoved: (x) => mp.position = x * mp.duration }
                    Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: w.mm(mp.duration / 1000); color: w.sub; font.pixelSize: 10; font.family: "Inter" } } }
            Text { visible: w.tr === null; anchors.centerIn: parent; anchors.horizontalCenterOffset: 60; text: qsTr("Ничего не играет"); color: w.sub; font.pixelSize: 13; font.family: "Inter" }
            Item { id: vol; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; width: bar.slim ? 80 : 116; height: 30
                Icon { anchors.verticalCenter: parent.verticalCenter; n: "speaker"; sz: 17; c: w.sub }
                GlassSlider { x: 22; width: parent.width - 22; height: 30; thumb: false; th: 5; dark: w.dark; accent: w.fg; v: out.volume; onMoved: (x) => { out.volume = x; app.saveVolume(x) } } } }
    ]
}
