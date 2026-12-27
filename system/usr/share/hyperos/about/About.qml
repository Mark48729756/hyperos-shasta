import QtQuick
import QtQuick.Window
import "../ui"

Window {
    id: w
    width: 440; height: 744; visible: true; color: "transparent"; title: qsTr("Об этом HyperOS")
    flags: Qt.Window | Qt.FramelessWindowHint
    property var i: backend.info
    readonly property bool dk: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
    readonly property color fg: dk ? "#f2f2f5" : "#1d1d1f"
    readonly property color sub: dk ? "#a8a8b2" : "#6e6e76"
    Timer { interval: 250; running: true; onTriggered: { try { blur.setBlur(0, 0, w.width, w.height, 24) } catch (e) { } } }

    Component.onCompleted: blur.setArea(0, 0, width, height, 24, 14)
    GlassMark { visible: blur.fx; win: plate.parent; pr: 24; px: 0; py: 0; pw: plate.width; ph: plate.height }
    Rectangle { id: plate; anchors.fill: parent; radius: 24; border.width: 1; border.color: w.dk ? "#3dffffff" : "#80ffffff"; color: blur.fx ? (w.dk ? "#b31c1c22" : "#8cf2f2f7") : (w.dk ? "#f51c1c22" : "#f5f2f2f7") }
    Item {
        anchors.fill: parent; clip: true
        Item { width: parent.width; height: 56; DragHandler { target: null; onActiveChanged: if (active) w.startSystemMove() } }
        Rectangle { x: 16; y: 16; width: 14; height: 14; radius: 7; color: "#ff5f57"
            MouseArea { anchors.fill: parent; onClicked: Qt.quit() } }

        Item { id: dev; width: 180; height: 130; anchors.horizontalCenter: parent.horizontalCenter; y: 44
            Rectangle { width: 170; height: 108; radius: 9; color: "#1c2028"; anchors.horizontalCenter: parent.horizontalCenter
                Rectangle { anchors.fill: parent; anchors.margins: 5; radius: 5
                    gradient: Gradient { GradientStop { position: 0; color: "#4aa6ff" } GradientStop { position: 1; color: "#7fe0d0" } }
                    Image { anchors.centerIn: parent; width: 56; height: 56; source: "file://" + i.logo; smooth: true } } }
            Rectangle { width: 56; height: 7; radius: 3; color: "#aeb2bc"; anchors.horizontalCenter: parent.horizontalCenter; y: 110 }
            Rectangle { width: 104; height: 5; radius: 2.5; color: "#c6cad3"; anchors.horizontalCenter: parent.horizontalCenter; y: 118 } }
        Text { y: 190; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: i.model
            font.pixelSize: 26; font.weight: Font.Bold; font.family: "Inter"; color: w.fg; elide: Text.ElideRight }
        Text { y: 224; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "HyperOS 1.0 beta"
            font.pixelSize: 13; font.family: "Inter"; color: w.sub }

        Column {
            x: 24; y: 262; width: parent.width - 48; spacing: 12
            Rectangle { width: parent.width; height: 4 * 34 + 8; radius: 12; color: "transparent"; Glass { anchors.fill: parent; radius: 12; dark: w.dk; tintOpacity: 1.9; depth: 0.3; sheen: 0.7 }
                Column { x: 14; y: 4; width: parent.width - 28
                    Repeater { model: [[qsTr("Имя"), i.hostname], [qsTr("Процессор"), i.cpu], [qsTr("Память"), i.ram], [qsTr("Серийный номер"), i.serial]]
                        Item { width: parent.width; height: 34
                            Text { anchors.verticalCenter: parent.verticalCenter; text: modelData[0]; font.pixelSize: 13; font.family: "Inter"; color: w.sub }
                            Text { anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; width: 260; horizontalAlignment: Text.AlignRight
                                text: modelData[1]; font.pixelSize: 13; font.family: "Inter"; color: w.fg; elide: Text.ElideRight }
                            Rectangle { visible: index < 3; anchors.bottom: parent.bottom; width: parent.width; height: 1; color: w.dk ? "#1fffffff" : "#14000000" } } } } }

            Text { text: "HyperOS"; font.pixelSize: 13; font.weight: Font.DemiBold; font.family: "Inter"; color: w.sub; leftPadding: 4 }
            Rectangle { width: parent.width; height: 58; radius: 12; color: "transparent"; Glass { anchors.fill: parent; radius: 12; dark: w.dk; tintOpacity: 1.9; depth: 0.3; sheen: 0.7 }
                Image { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; source: "file://" + i.logo; smooth: true }
                Text { x: 62; anchors.verticalCenter: parent.verticalCenter; text: "HyperOS 1.0 beta"; font.pixelSize: 14; font.weight: Font.Medium; font.family: "Inter"; color: w.fg }
                Text { anchors.right: moreBtn.left; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Версия ") + i.version
                    font.pixelSize: 12; font.family: "Inter"; color: w.sub }
                Rectangle { id: moreBtn; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    width: 96; height: 28; radius: 14; color: w.dk ? "#33ffffff" : "#ececf0"
                    Text { anchors.centerIn: parent; text: qsTr("Подробнее…"); font.pixelSize: 12; font.family: "Inter"; color: w.fg }
                    MouseArea { anchors.fill: parent; onClicked: backend.more() } } }

            Text { text: qsTr("Графика"); font.pixelSize: 13; font.weight: Font.DemiBold; font.family: "Inter"; color: w.sub; leftPadding: 4 }
            Rectangle { width: parent.width; height: 46; radius: 12; color: "transparent"; Glass { anchors.fill: parent; radius: 12; dark: w.dk; tintOpacity: 1.9; depth: 0.3; sheen: 0.7 }
                Text { x: 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 28; text: i.gpu; elide: Text.ElideRight
                    font.pixelSize: 13; font.family: "Inter"; color: w.fg } }

            Text { text: qsTr("Хранилище"); font.pixelSize: 13; font.weight: Font.DemiBold; font.family: "Inter"; color: w.sub; leftPadding: 4 }
            Rectangle { width: parent.width; height: 62; radius: 12; color: "transparent"; Glass { anchors.fill: parent; radius: 12; dark: w.dk; tintOpacity: 1.9; depth: 0.3; sheen: 0.7 }
                Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; radius: 8
                    gradient: Gradient { GradientStop { position: 0; color: "#d9dbe2" } GradientStop { position: 1; color: "#9ea2ae" } } }
                Column { x: 62; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                    Text { text: "HyperOS HD"; font.pixelSize: 14; font.weight: Font.Medium; font.family: "Inter"; color: w.fg }
                    Text { text: i.free; font.pixelSize: 12; font.family: "Inter"; color: w.sub } } }
        }
        Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 14; width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: qsTr("Разработчик: Embededly Inc.   © 2026"); font.pixelSize: 11; font.family: "Inter"; color: "#9a9aa2" }
    }
}
