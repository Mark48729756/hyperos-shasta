import QtQuick

Rectangle {
    id: root
    color: "#000000"
    property int stage: 0
    onStageChanged: fill.target = stage / 6

    Image { id: logo; source: "images/logo.png"; smooth: true
            height: root.height * 0.2; width: height; fillMode: Image.PreserveAspectFit
            anchors.horizontalCenter: parent.horizontalCenter; y: root.height * 0.42 - height / 2
            opacity: 0; NumberAnimation on opacity { to: 1; duration: 600; running: true } }
    Rectangle { id: track; width: Math.max(root.width * 0.10, 160); height: 5; radius: 2.5; color: "#33ffffff"
                anchors.horizontalCenter: parent.horizontalCenter; y: logo.y + logo.height + root.height * 0.07
        Rectangle { id: fill; property real target: 0; height: parent.height; radius: 2.5; color: "#ffffff"
                    width: parent.width * cur; property real cur: 0
                    Behavior on cur { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                    onTargetChanged: cur = target } }
}
