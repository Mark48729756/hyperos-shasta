import QtQuick

Item {
    id: f
    property string type: "helv"
    property bool glass: true
    property bool bare: false
    property string wall: "/usr/share/wallpapers/HyperWave-Ember/contents/images/3840x2160.jpg"
    property string front: ""
    property string video: ""
    property bool still: false
    property real dy: 0
    property date now: new Date()
    property string lang: Qt.locale().name.substring(0, 2)
    property bool calm: false
    property real intro: 1
    property real leave: 0
    readonly property real vis: intro * (1 - leave)
    readonly property real h: height
    readonly property bool loaded: bg.status === Image.Ready || bg.status === Image.Error
    clip: true
    function url(p) { return p === "" ? "" : "file://" + p.split("/").map(encodeURIComponent).join("/") }

    readonly property var words: ({
        ru: [["воскресенье", "понедельник", "вторник", "среда", "четверг", "пятница", "суббота"], ["января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября", "ноября", "декабря"]],
        uk: [["неділя", "понеділок", "вівторок", "середа", "четвер", "пʼятниця", "субота"], ["січня", "лютого", "березня", "квітня", "травня", "червня", "липня", "серпня", "вересня", "жовтня", "листопада", "грудня"]],
        kk: [["жексенбі", "дүйсенбі", "сейсенбі", "сәрсенбі", "бейсенбі", "жұма", "сенбі"], ["қаңтар", "ақпан", "наурыз", "сәуір", "мамыр", "маусым", "шілде", "тамыз", "қыркүйек", "қазан", "қараша", "желтоқсан"]],
        en: [["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"], ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]] })
    function dateText(d) {
        var w = words[lang] || words.ru, day = w[0][d.getDay()], mon = w[1][d.getMonth()]
        return lang === "kk" ? d.getDate() + " " + mon + ", " + day : day + ", " + d.getDate() + " " + mon
    }
    readonly property string hh: Qt.formatTime(now, "hh"); readonly property string mm: Qt.formatTime(now, "mm")

    Item { id: scene; anchors.fill: parent
        Rectangle { anchors.fill: parent; color: "#0b1420" }
        Image { id: bg; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: f.bare; smooth: true
            scale: 1.0 + 0.08 * (1 - f.intro) + 0.16 * f.leave
            source: f.url(f.wall); sourceSize: Qt.size(Math.max(640, Math.ceil(f.width)), 0) }
        Loader { anchors.fill: parent; scale: bg.scale; active: f.video !== ""; source: "LockVideo.qml"; onLoaded: { item.src = Qt.binding(function() { return f.url(f.video) }); item.hold = Qt.binding(function() { return f.still }) } } }

    component Digits: Row { id: ds; property string text; property font font; property color ink: "white"
        Repeater { model: ds.text.length; ClockDigit { cell: f.cell * ds.font.pixelSize; lift: f.dots * ds.font.pixelSize; ch: ds.text.charAt(index); font: ds.font; ink: ds.ink; late: (ds.text.length - 1 - index) * 45 } } }
    readonly property var kinds: ({helv: ["Liberation Sans", Font.Bold], round: ["HyperClock Round", Font.Normal], space: ["HyperClock Space", Font.Normal], book: ["HyperClock Book", Font.Normal], neon: ["HyperClock Neon", Font.Normal], two: ["HyperClock Round", Font.Normal]})
    readonly property bool rows2: type === "two"
    function face(px) { var k = kinds[type] || kinds.helv; return Qt.font({family: k[0], weight: k[1], pixelSize: Math.max(4, Math.round(px)), features: {"tnum": 1}}) }
    TextMetrics { id: tOne; font: f.face(200); text: "1" }
    TextMetrics { id: tDot; font: f.face(200); text: ":" }
    FontMetrics { id: fm; font: f.face(200) }
    readonly property real tall: Math.max(0.3, tOne.tightBoundingRect.height / 200)
    readonly property real clockPx: Math.min(h * 0.1381 / tall, width * (rows2 ? 0.5 : 0.70) / ((rows2 ? 2 : 4) * Math.max(0.3, cell) + (rows2 ? 0 : 0.34)))
    readonly property real headroom: (fm.ascent + tOne.tightBoundingRect.y) / 200
    readonly property real dots: ((tDot.tightBoundingRect.y + tDot.tightBoundingRect.height / 2) - (tOne.tightBoundingRect.y + tOne.tightBoundingRect.height / 2)) / 200
    readonly property real cell: { fm.font; var m = 0; for (var i = 0; i < 10; i++) m = Math.max(m, fm.advanceWidth(String(i))); return m / 200 }

    component Glass: Item { id: g
        property string text; property real px: 100
        readonly property real pad: Math.ceil(px * 0.24)
        readonly property bool plain: GraphicsInfo.api === GraphicsInfo.Software || fx.status === ShaderEffect.Error
        width: t.implicitWidth; height: t.implicitHeight
        Item { id: mk; x: -g.pad; y: -g.pad; width: t.implicitWidth + 2 * g.pad; height: t.implicitHeight + 2 * g.pad; visible: !g.plain
            Digits { id: t; x: g.pad; y: g.pad; text: g.text; font: f.face(g.px) } }
        ShaderEffectSource { id: ms; sourceItem: mk; hideSource: true; visible: false; live: true; smooth: true; mipmap: true }
        ShaderEffectSource { id: src; visible: false; sourceItem: scene; live: true; smooth: true; mipmap: true
            readonly property real mr: Math.ceil(g.px * 0.16)
            readonly property point o: { g.x; g.y; g.width; clock.x; clock.y; clock.width; f.width; f.height; return g.mapToItem(scene, -g.pad, -g.pad) }
            sourceRect: Qt.rect(o.x - mr, o.y - mr, mk.width + 2 * mr, mk.height + 2 * mr) }
        ShaderEffect { id: fx; x: mk.x; y: mk.y; width: mk.width; height: mk.height; visible: !g.plain
            property variant source: src; property variant mask: ms
            property real margin: src.mr; property size size: Qt.size(mk.width, mk.height)
            property real bevel: g.px * 0.062; property real strength: g.px * 0.15; property real blurPx: Math.max(1, g.px * 0.020); property real white: 0.40
            fragmentShader: Qt.resolvedUrl("glasstext.frag.qsb") }
        Digits { visible: g.plain; text: g.text; ink: "#e6ffffff"; font: t.font }
    }

    Item { id: clock; width: f.width; height: f.height; opacity: f.vis
        y: -f.h * 0.022 * (1 - f.intro) - f.h * 0.10 * f.leave; scale: 1 + 0.22 * f.leave; transformOrigin: Item.Top
        readonly property real digitTop: f.h * (0.165 + f.dy)
        function lineY(px) { return digitTop - px * f.headroom }
        Text { visible: !f.bare; anchors.horizontalCenter: parent.horizontalCenter; y: f.h * (0.108 + f.dy); text: f.dateText(f.now); color: "#ffffff"; opacity: f.calm ? 0 : 0.92; Behavior on opacity { NumberAnimation { duration: 240 } }
            font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: Math.max(6, Math.round(f.h * 0.026)) }
        Glass { visible: f.glass; px: f.clockPx; text: f.rows2 ? f.hh : f.hh + ":" + f.mm; anchors.horizontalCenter: parent.horizontalCenter; y: clock.lineY(px) }
        Digits { visible: !f.glass; text: f.rows2 ? f.hh : f.hh + ":" + f.mm; anchors.horizontalCenter: parent.horizontalCenter; font: f.face(f.clockPx); y: clock.lineY(font.pixelSize) }
        Glass { visible: f.glass && f.rows2; px: f.clockPx; text: f.mm; anchors.horizontalCenter: parent.horizontalCenter; y: clock.lineY(px) + f.h * 0.158 }
        Digits { visible: !f.glass && f.rows2; text: f.mm; anchors.horizontalCenter: parent.horizontalCenter; font: f.face(f.clockPx); y: clock.lineY(font.pixelSize) + f.h * 0.158 }
    }

    Image { anchors.fill: parent; visible: f.front !== "" && f.video === "" && status === Image.Ready; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; smooth: true
        source: f.url(f.front); sourceSize: Qt.size(Math.max(640, Math.ceil(f.width)), 0); scale: bg.scale }
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.75 * (1 - f.intro); visible: opacity > 0 }
    Rectangle { anchors.fill: parent; visible: !f.bare
        gradient: Gradient { GradientStop { position: 0.0; color: "#38000000" } GradientStop { position: 0.30; color: "#0a000000" } GradientStop { position: 0.55; color: "#1a000000" } GradientStop { position: 1.0; color: "#99000000" } } }
}
