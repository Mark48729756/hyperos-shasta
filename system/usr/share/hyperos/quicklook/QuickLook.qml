import QtQuick
import QtQuick.Window
import QtMultimedia
import "../ui"

Window {
    id: w
    visible: true; color: "transparent"; title: backend.name
    width: Math.min(Screen.width * 0.7, 1000); height: Math.min(Screen.height * 0.7, 700)
    x: (Screen.width - width) / 2; y: (Screen.height - height) / 2
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    onActiveChanged: if (!active) closeAnim.start()
    Image { id: wall; source: "file://" + backend.wallpaper; visible: false; x: -w.x; y: -w.y; width: Screen.width; height: Screen.height; fillMode: Image.PreserveAspectCrop }
    Item { id: card; anchors.fill: parent; scale: 0.9; opacity: 0; focus: true
        Keys.onSpacePressed: closeAnim.start(); Keys.onEscapePressed: closeAnim.start()
        ParallelAnimation { running: true
            NumberAnimation { target: card; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
            NumberAnimation { target: card; property: "opacity"; to: 1; duration: 160 } }
        SequentialAnimation { id: closeAnim
            ParallelAnimation { NumberAnimation { target: card; property: "scale"; to: 0.92; duration: 120 }
                                NumberAnimation { target: card; property: "opacity"; to: 0; duration: 120 } }
            ScriptAction { script: Qt.quit() } }
        LiquidGlass { anchors.fill: parent; radius: 26; backdrop: wall; backdropRect: Qt.rect(w.x, w.y, w.width, w.height)
            dark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark; tint: dark ? "#cc1e1e23" : "#99f4f6f9"; strength: 20; bevel: 22; blurPx: 2 }
        Text { x: 20; y: 12; text: backend.name + "   " + backend.info; color: (Qt.styleHints.colorScheme === Qt.ColorScheme.Dark) ? "#f2f2f5" : "#1d1d1f"; font.pixelSize: 14; font.weight: Font.DemiBold; font.family: "Inter" }
        Item { x: 20; y: 44; width: parent.width - 40; height: parent.height - 64
            Image { anchors.fill: parent; visible: backend.kind === "image"; source: backend.kind === "image" ? backend.shown : ""; fillMode: Image.PreserveAspectFit; asynchronous: true }
            Rectangle { anchors.fill: parent; visible: backend.kind === "text"; radius: 14; color: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark ? "#d9202024" : "#e6ffffff" }
            Flickable { anchors.fill: parent; anchors.margins: 14; visible: backend.kind === "text"; contentHeight: tx.height; clip: true
                Text { id: tx; width: parent.width; text: backend.text; font.family: "monospace"; font.pixelSize: 13; color: (Qt.styleHints.colorScheme === Qt.ColorScheme.Dark) ? "#f2f2f5" : "#1d1d1f"; wrapMode: Text.WrapAnywhere } }
            MediaPlayer { id: mp; source: backend.kind === "media" ? backend.url : ""; videoOutput: vo; audioOutput: AudioOutput {}
                Component.onCompleted: if (backend.kind === "media") play() }
            VideoOutput { id: vo; anchors.fill: parent; visible: backend.kind === "media" }
            Image { anchors.centerIn: parent; width: 160; height: 160; visible: backend.kind === "other"; source: "image://theme/text-x-generic" }
        }
    }
}
