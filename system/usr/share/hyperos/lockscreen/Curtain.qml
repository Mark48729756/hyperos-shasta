import QtQuick
import QtQuick.Window

Window { id: w
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus; color: "#1a0a2e"; visible: false; title: "ksplashqml"
    Loader { id: look; source: "file:///var/lib/hyperos/login/look.qml" }
    Item { id: pic; anchors.fill: parent
        Rectangle { anchors.fill: parent; color: "#1a0a2e" }
        Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(w.width, 0)
            source: "file://" + (look.item && look.item.wall ? look.item.wall : "/usr/share/wallpapers/HyperWave-Ember/contents/images/3840x2160.jpg") } }
}