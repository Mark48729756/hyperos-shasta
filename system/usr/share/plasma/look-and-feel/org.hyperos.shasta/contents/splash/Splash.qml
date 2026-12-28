import QtQuick

Item {
    id: root
    property int stage: 0
    onStageChanged: if (stage >= 5) away.start()
    NumberAnimation { id: away; target: root; property: "opacity"; to: 0; duration: 380; easing.type: Easing.InOutCubic }
    Rectangle { anchors.fill: parent; color: "#1a0a2e" }
    Loader { id: look; source: "file:///var/lib/hyperos/login/look.qml" }
    Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: false; sourceSize: Qt.size(root.width, 0)
        source: look.status === Loader.Loading ? "" : "file://" + (look.item && look.item.wall ? look.item.wall : "/usr/share/wallpapers/HyperWave-Ember/contents/images/3840x2160.jpg") }
}
