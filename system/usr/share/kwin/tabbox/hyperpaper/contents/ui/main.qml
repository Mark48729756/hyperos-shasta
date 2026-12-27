import QtQuick
import QtQuick.Window
import org.kde.kwin as KWin
KWin.TabBoxSwitcher {
    id: box
    Window {
        visible: box.visible; color: "#99000000"
        flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint
        x: box.screenGeometry.x; y: box.screenGeometry.y
        width: box.screenGeometry.width; height: box.screenGeometry.height
        Repeater {
            id: rep; model: box.model
            Item {
                id: card
                readonly property int n: rep.count
                readonly property int slot: n ? (index - box.currentIndex + n) % n : 0
                property real p: slot
                readonly property string title: caption
                Behavior on p { SpringAnimation { spring: 3.2; damping: 0.36; epsilon: 0.002 } }
                readonly property real den: Math.min(1, 7 / Math.max(n - 1, 1))
                readonly property real ar: thumb.client && thumb.client.height > 0 ? thumb.client.width / thumb.client.height : 1.6
                width: Math.min(parent.width * 0.48, parent.height * 0.5 * ar); height: width / ar
                x: parent.width * (0.5 + 0.035 * p * den) - width / 2
                y: parent.height * (0.5 - 0.018 * p * den) - height / 2
                z: -p; opacity: box.visible ? Math.max(0, 1 - p * 0.09) : 0
                Behavior on opacity { NumberAnimation { duration: 180 } }
                scale: 1 / (1 + 0.07 * p * den)
                transform: Rotation { origin.x: card.width / 2; origin.y: card.height / 2; axis { x: 0; y: 0; z: 1 } angle: card.p * 3.5 }
                Rectangle { anchors.fill: parent; anchors.margins: -12; radius: 4; color: "#f4f1e8" }
                KWin.WindowThumbnail { id: thumb; anchors.fill: parent; wId: windowId }
                MouseArea { anchors.fill: parent; onClicked: box.currentIndex = index }
            }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.9
            width: Math.min(name.implicitWidth, parent.width * 0.6) + 36; height: 40; radius: 20; color: "#d9202024"
            Text { id: name; anchors.centerIn: parent; width: parent.width - 36; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
                color: "white"; font.pixelSize: 17; text: rep.count && rep.itemAt(box.currentIndex) ? rep.itemAt(box.currentIndex).title : "" }
        }
    }
}
