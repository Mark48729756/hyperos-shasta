import QtQuick
import QtQuick.Effects

Item { id: w
    property string wall: ""; property string lang: Qt.locale().name.substring(0, 2)
    property real k: Math.max(1, Math.min(height / 1080, width / 900))
    property bool whole: false
    property bool on: true
    readonly property var tx: ({ru: "Добро пожаловать", uk: "Ласкаво просимо", en: "Welcome", kk: "Қош келдіңіз"})
    function url(p) { return p === "" ? "" : "file://" + p.split("/").map(encodeURIComponent).join("/") }
    Rectangle { anchors.fill: parent; color: "#1a0a2e" }
    Item { id: src; width: Math.max(1, Math.round(w.width / 4)); height: Math.max(1, Math.round(w.height / 4)); visible: false; layer.enabled: true
        Image { id: im; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: !w.whole; source: w.url(w.wall || "/usr/share/wallpapers/HyperWave-Ember/contents/images/3840x2160.jpg"); sourceSize: Qt.size(480, 0) } }
    MultiEffect { id: fx; width: src.width; height: src.height; source: src; blurEnabled: true; blur: 1; blurMax: 48; autoPaddingEnabled: false; visible: false; layer.enabled: true }
    ShaderEffectSource { anchors.fill: parent; sourceItem: fx; live: true; hideSource: false; smooth: true; visible: im.status === Image.Ready }
    Rectangle { anchors.fill: parent; color: "#59000000" }
    Column { anchors.centerIn: parent; spacing: 30 * w.k
        Item { id: ring; width: 62 * w.k; height: width; anchors.horizontalCenter: parent.horizontalCenter
            property real t: 0
            FrameAnimation { running: w.on; onTriggered: ring.t = Date.now() % 4100 }
            function turn(ms) {
                if (ms < 0 || ms > 2560) return [200, 0]
                if (ms < 560) return [200 + 220 * Math.sin(ms / 560 * Math.PI / 2), 1]
                if (ms < 1180) return [420 + 100 * (ms - 560) / 620, 1]
                if (ms < 1740) return [520 + 260 * (1 - Math.cos((ms - 1180) / 560 * Math.PI)) / 2, 1]
                if (ms < 2360) return [780 + 100 * (ms - 1740) / 620, 1]
                return [880 + 40 * (ms - 2360) / 200, 1] }
            Repeater { model: 6
                Item { anchors.fill: parent; readonly property var s: ring.turn(ring.t - index * 170); rotation: s[0]; opacity: s[1]
                    Rectangle { width: 7 * w.k; height: width; radius: width / 2; color: "#ffffff"; anchors.horizontalCenter: parent.horizontalCenter } } } }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: w.tx[w.lang] || w.tx.en; color: "#ffffff"; font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: Math.round(34 * w.k) } }
}
