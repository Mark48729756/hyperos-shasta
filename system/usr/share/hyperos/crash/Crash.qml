import QtQuick
import QtQuick.Window

Window { id: w; visible: true; visibility: Window.FullScreen; color: "black"
    readonly property var d: backend.data
    readonly property real u: Math.min(height / 900, width / 900)
    property bool more: false
    Item { id: scene; anchors.fill: parent; focus: true; opacity: 0
        NumberAnimation on opacity { to: 1; duration: 500 }
        Keys.onPressed: (e) => {
            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) backend.done(true)
            else if (e.key === Qt.Key_Escape && w.d.other !== "") backend.done(false)
            else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Space) w.more = !w.more && w.d.log !== "" }
        Image { anchors.fill: parent; source: "file:///usr/share/wallpapers/HyperWave-Ember/contents/images/3840x2160.jpg"; fillMode: Image.PreserveAspectCrop; sourceSize.width: w.width }
        Rectangle { anchors.fill: parent; color: "#6605030c" }
        Text { id: big; x: (w.width - width) / 2 - (text.length > 2 ? w.width * 0.09 : 0); y: w.height * 0.475 - height * 0.80 + rise; property real rise: 40 * w.u
            text: w.d.oops; color: "#f2ffffff"; font.family: "Inter"; font.weight: Font.Black; font.pixelSize: Math.min(330 * w.u, w.width * 0.58 / Math.max(2, text.length) * 1.4); font.letterSpacing: -8 * w.u
            NumberAnimation on rise { to: 0; duration: 900; easing.type: Easing.OutCubic } }
        Image { anchors.fill: parent; source: "file:///usr/share/hyperos/lockscreen/depth/HyperWave-Ember.png"; fillMode: Image.PreserveAspectCrop; sourceSize.width: w.width }
        Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#1a05030c" } GradientStop { position: 0.34; color: "#5905030c" } GradientStop { position: 0.56; color: "#c005030c" } GradientStop { position: 1; color: "#f205030c" } } }

        Column { visible: !w.more; anchors.horizontalCenter: parent.horizontalCenter; y: w.height * 0.575; spacing: 14 * w.u; width: Math.min(w.width * 0.86, 760 * w.u)
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: w.d.title; color: "white"; font.family: "Inter"; font.weight: Font.Bold; font.pixelSize: 36 * w.u }
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: w.d.text; color: "#d9ffffff"; font.family: "Inter"; font.pixelSize: 18 * w.u; lineHeight: 1.25 }
            Text { visible: w.d.cause !== ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: w.d.why + ": " + w.d.cause; textFormat: Text.PlainText; color: "#99ffffff"; font.family: "Inter"; font.pixelSize: 14 * w.u } }
        Text { visible: w.more; x: w.width * 0.1; y: w.height * 0.50; width: w.width * 0.8; height: w.height * 0.36; clip: true; text: w.d.log; textFormat: Text.PlainText; color: "#d9ffffff"; font.family: "Noto Sans Mono"; font.pixelSize: 13 * w.u; lineHeight: 1.25 }

        Row { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 58 * w.u; spacing: 12 * w.u
            Repeater { model: [{k: "Enter", t: w.d.main, a: true}, {k: "Esc", t: w.d.other}, {k: "Tab", t: w.d.log !== "" ? w.d.more : ""}]
                Rectangle { visible: modelData.t !== ""; height: 44 * w.u; width: r.width + 36 * w.u; radius: height / 2; color: modelData.a ? "#ff6a2b" : "#33ffffff"
                    Row { id: r; anchors.centerIn: parent; spacing: 10 * w.u
                        Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: "white"; font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: 16 * w.u }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.k; color: "#b3ffffff"; font.family: "Inter"; font.pixelSize: 13 * w.u } } } } }
    }
}