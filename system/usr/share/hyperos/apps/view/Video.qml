import QtQuick
import QtQuick.Window
import QtMultimedia
import "../../ui"

Window { id: w
    visible: true; color: "transparent"; flags: Qt.Window | Qt.FramelessWindowHint; title: app.name || qsTr("Видео")
    width: 1080; height: 640; minimumWidth: 560; minimumHeight: 340
    readonly property bool full: visibility === Window.FullScreen; readonly property bool maxed: full || visibility === Window.Maximized
    readonly property bool playing: mp.playbackState === MediaPlayer.PlayingState; readonly property bool has: app.url !== ""
    readonly property bool bars: !has || !playing || awake.running || seek.held || vol.held || barHov.hovered || topHov.hovered
    readonly property bool dark: true
    function wake() { awake.restart() }
    function toggle() { if (!has) app.pick(); else playing ? mp.pause() : mp.play(); wake() }
    function go(ms) { mp.position = Math.max(0, Math.min(mp.duration, mp.position + ms)); wake() }
    function fs() { full ? showNormal() : showFullScreen(); wake() }
    function clock(ms) { var s = Math.floor(ms / 1000), h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, p = (n) => (n < 10 ? "0" : "") + n; return h ? h + ":" + p(m) + ":" + p(s % 60) : m + ":" + p(s % 60) }
    onPlayingChanged: { app.awake(playing); if (!playing) app.keep(mp.position, mp.duration) }
    onClosing: { app.keep(mp.position, mp.duration); app.awake(false) }
    Timer { id: awake; interval: 2200 }
    MediaPlayer { id: mp; source: app.url; videoOutput: vo; audioOutput: AudioOutput { id: out; volume: 0.8 }
        property bool first: true
        onSourceChanged: { first = true; if (source != "") play() }
        onMediaStatusChanged: { if ((mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) && first) { first = false; if (app.at > 0) position = app.at }
            if (mediaStatus === MediaPlayer.EndOfMedia) { app.keep(0, duration); if (!app.step(1)) w.wake() } }
        onErrorOccurred: (e, s) => { err.text = qsTr("Не удалось открыть это видео"); console.warn(s) }
        onPlaybackStateChanged: if (playbackState === MediaPlayer.PlayingState) err.text = "" }

    Rectangle { id: scene; anchors.fill: parent; color: "#0b0b0d"; radius: w.maxed ? 0 : 20
        layer.enabled: !w.maxed; layer.smooth: true
        VideoOutput { id: vo; anchors.fill: parent; anchors.margins: w.maxed ? 0 : 1 }
        Column { anchors.centerIn: parent; spacing: 18; visible: !w.has
            Icon { anchors.horizontalCenter: parent.horizontalCenter; n: "film"; sz: 64; c: "#59ffffff" }
            Text { text: qsTr("Перетащите видео сюда или откройте файл"); color: "#b3ffffff"; font.pixelSize: 16; font.family: "Inter" } }
        Text { id: err; anchors.centerIn: parent; color: "#ccffffff"; font.pixelSize: 16; font.family: "Inter" } }
    Rectangle { anchors.fill: parent; radius: scene.radius; color: "transparent"; border.width: w.maxed ? 0 : 1; border.color: "#2effffff" }

    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: w.bars ? Qt.ArrowCursor : Qt.BlankCursor; acceptedButtons: Qt.LeftButton
        property point last; property bool moved: false
        onPositionChanged: (m) => { if (Math.abs(m.x - last.x) + Math.abs(m.y - last.y) > 2) { last = Qt.point(m.x, m.y); w.wake() }
            if (pressed && !w.maxed && !moved && Math.abs(m.x - px) + Math.abs(m.y - py) > 10 && py < 56) { moved = true; w.startSystemMove() } }
        property real px; property real py
        onPressed: (m) => { px = m.x; py = m.y; moved = false }
        onClicked: if (w.has && !moved) single.restart()
        onDoubleClicked: { single.stop(); w.fs() }
        onWheel: (e) => { out.volume = Math.max(0, Math.min(1, out.volume + (e.angleDelta.y > 0 ? 0.05 : -0.05))); w.wake() }
        Timer { id: single; interval: 230; onTriggered: w.toggle() } }
    DropArea { anchors.fill: parent; onDropped: (d) => { if (d.hasUrls) app.open(d.urls[0].toString()) } }

    Item { width: parent.width; height: 52; opacity: w.bars ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 220 } }
        HoverHandler { id: topHov }
        Rectangle { anchors.fill: parent; radius: scene.radius; gradient: Gradient { GradientStop { position: 0; color: "#80000000" } GradientStop { position: 1; color: "#00000000" } } }
        Row { x: 18; y: 18; spacing: 8; id: lights; property bool hov: false; visible: !w.full
            HoverHandler { onHoveredChanged: lights.hov = hovered }
            Repeater { model: ["#ff5f57", "#febc2e", "#28c840"]
                Rectangle { width: 14; height: 14; radius: 7; color: modelData; border.width: 1; border.color: "#26000000"
                    Icon { visible: lights.hov; anchors.centerIn: parent; n: ["close", "minus", "plus"][index]; sz: 10; c: "#99000000" }
                    MouseArea { anchors.fill: parent; onClicked: index === 0 ? w.close() : index === 1 ? w.showMinimized() : (w.maxed ? w.showNormal() : w.showMaximized()) } } } }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 15; width: Math.min(implicitWidth, parent.width - 220); elide: Text.ElideMiddle; text: app.name; color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold; font.family: "Inter" } }

    GlassBar { id: bar; backdrop: scene; dark: true; radius: 24; width: Math.min(760, parent.width - 40); height: 78; x: (parent.width - width) / 2; y: parent.height - height - 20 + (1 - opacity) * 12
        opacity: w.bars ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        HoverHandler { id: barHov }
        component T: Text { color: "white"; font.pixelSize: 12; font.family: "Inter"; font.features: ({"tnum": 1}) }
        Row { anchors.horizontalCenter: parent.horizontalCenter; y: 6; spacing: 6
            TapIcon { n: "prev"; tip: qsTr("Предыдущее видео"); enabled: w.has; opacity: enabled ? 1 : 0.4; onClicked: app.step(-1) }
            Rectangle { width: 44; height: 34; radius: 17; color: b1.containsMouse ? "#29ffffff" : "transparent"; Goo {} T { anchors.centerIn: parent; text: "\u221210"; font.pixelSize: 13; font.weight: Font.DemiBold } MouseArea { id: b1; anchors.fill: parent; hoverEnabled: true; onClicked: w.go(-10000) } }
            TapIcon { n: w.playing ? "pause" : "play"; sz: 24; tip: qsTr("Воспроизвести или приостановить"); onClicked: w.toggle() }
            Rectangle { width: 44; height: 34; radius: 17; color: b2.containsMouse ? "#29ffffff" : "transparent"; Goo {} T { anchors.centerIn: parent; text: "+10"; font.pixelSize: 13; font.weight: Font.DemiBold } MouseArea { id: b2; anchors.fill: parent; hoverEnabled: true; onClicked: w.go(10000) } }
            TapIcon { n: "next"; tip: qsTr("Следующее видео"); enabled: w.has; opacity: enabled ? 1 : 0.4; onClicked: app.step(1) } }
        Row { x: 16; y: 8; spacing: 4; Icon { n: "speaker"; sz: 17; anchors.verticalCenter: parent.verticalCenter }
            GlassSlider { id: vol; width: 96; height: 30; thumb: false; th: 5; dark: true; accent: "white"; v: out.volume; onMoved: (x) => out.volume = x } }
        Row { anchors.right: parent.right; anchors.rightMargin: 14; y: 6; spacing: 4
            Rectangle { visible: mp.subtitleTracks.length > 0; width: st.implicitWidth + 22; height: 34; radius: 17; color: mp.activeSubtitleTrack >= 0 ? "#40ffffff" : "transparent"; Goo {} T { id: st; anchors.centerIn: parent; text: qsTr("Субтитры") } MouseArea { anchors.fill: parent; onClicked: mp.activeSubtitleTrack = mp.activeSubtitleTrack + 1 < mp.subtitleTracks.length ? mp.activeSubtitleTrack + 1 : -1 } }
            TapIcon { n: "folder"; tip: qsTr("Открыть файл"); onClicked: app.pick() }
            Rectangle { width: 34; height: 34; radius: 17; color: b3.containsMouse ? "#29ffffff" : "transparent"; Goo {}
                Repeater { model: 4; Item { width: 7; height: 7; x: index % 2 ? 18 : 9; y: index > 1 ? 18 : 9; readonly property bool l: (index % 2 === 0) !== w.full; readonly property bool t: (index < 2) !== w.full
                    Rectangle { width: 7; height: 2; radius: 1; y: parent.t ? 0 : 5 } Rectangle { width: 2; height: 7; radius: 1; x: parent.l ? 0 : 5 } } }
                MouseArea { id: b3; anchors.fill: parent; hoverEnabled: true; onClicked: w.fs() } } }
        T { x: 18; y: 51; text: w.clock(mp.position) } T { anchors.right: parent.right; anchors.rightMargin: 18; y: 51; text: "\u2212" + w.clock(Math.max(0, mp.duration - mp.position)) }
        GlassSlider { id: seek; x: 66; y: 44; width: parent.width - 138; height: 28; thumb: false; th: 6; dark: true; accent: "white"; v: mp.duration > 0 ? mp.position / mp.duration : 0; onMoved: (x) => { mp.position = x * mp.duration; w.wake() } } }

    Item { focus: true; Keys.onPressed: (e) => { e.accepted = true
        if (e.key === Qt.Key_Space || e.key === Qt.Key_K) w.toggle()
        else if (e.key === Qt.Key_Left) w.go(e.modifiers & Qt.ShiftModifier ? -60000 : -10000); else if (e.key === Qt.Key_Right) w.go(e.modifiers & Qt.ShiftModifier ? 60000 : 10000)
        else if (e.key === Qt.Key_Up) { out.volume = Math.min(1, out.volume + 0.05); w.wake() } else if (e.key === Qt.Key_Down) { out.volume = Math.max(0, out.volume - 0.05); w.wake() }
        else if (e.key === Qt.Key_M) out.muted = !out.muted; else if (e.key === Qt.Key_F || e.key === Qt.Key_F11) w.fs()
        else if (e.key === Qt.Key_Escape) { if (w.full) w.fs() } else if (e.modifiers & Qt.ControlModifier && e.key === Qt.Key_O) app.pick()
        else if (e.modifiers & Qt.ControlModifier && (e.key === Qt.Key_W || e.key === Qt.Key_Q)) w.close(); else e.accepted = false } }
    component Edge: MouseArea { property int edges; enabled: !w.maxed; hoverEnabled: true; onPressed: w.startSystemResize(edges)
        cursorShape: edges === (Qt.LeftEdge | Qt.BottomEdge) ? Qt.SizeBDiagCursor : edges === (Qt.RightEdge | Qt.BottomEdge) ? Qt.SizeFDiagCursor : edges === Qt.BottomEdge ? Qt.SizeVerCursor : Qt.SizeHorCursor }
    Edge { edges: Qt.LeftEdge; y: 20; width: 5; height: parent.height - 40 } Edge { edges: Qt.RightEdge; x: parent.width - 5; y: 20; width: 5; height: parent.height - 40 } Edge { edges: Qt.BottomEdge; x: 20; y: parent.height - 5; width: parent.width - 40; height: 5 }
    Edge { edges: Qt.LeftEdge | Qt.BottomEdge; y: parent.height - 16; width: 16; height: 16 } Edge { edges: Qt.RightEdge | Qt.BottomEdge; x: parent.width - 16; y: parent.height - 16; width: 16; height: 16 }
}
