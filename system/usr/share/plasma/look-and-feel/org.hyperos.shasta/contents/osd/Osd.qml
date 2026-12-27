import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmaCore.Dialog {
    id: root
    objectName: "onScreenDisplay"
    visible: false
    location: PlasmaCore.Types.Floating
    type: PlasmaCore.Dialog.OnScreenDisplay
    outputOnly: true
    property int timeout: 1800
    property var osdValue
    property int osdMaxValue: 100
    property string icon
    property bool showingProgress: false
    mainItem: Item {
        implicitWidth: 300; implicitHeight: 52
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 10; spacing: 12
            Kirigami.Icon { source: root.icon; Layout.preferredWidth: 28; Layout.preferredHeight: 28; Layout.alignment: Qt.AlignVCenter }
            Rectangle { visible: root.showingProgress; Layout.fillWidth: true; Layout.preferredHeight: 12; radius: 6; color: "#40808088"
                Rectangle { width: Math.max(12, parent.width * Math.min(1, Number(root.osdValue) / Math.max(1, root.osdMaxValue))); height: parent.height; radius: 6; color: "#ffffff"
                    Behavior on width { NumberAnimation { duration: 120 } } } }
            Text { visible: !root.showingProgress; Layout.fillWidth: true; text: String(root.osdValue); color: "#ffffff"; font.family: "Inter"; font.pixelSize: 15; elide: Text.ElideRight }
        }
    }
}
