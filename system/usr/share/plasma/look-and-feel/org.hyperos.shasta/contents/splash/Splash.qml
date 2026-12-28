import QtQuick

Item { id: root
    property int stage: 0
    Rectangle { anchors.fill: parent; color: "#1a0a2e" }
    Loader { id: look; source: "file:///var/lib/hyperos/login/look.qml" }
    Loader { anchors.fill: parent; source: look.status === Loader.Loading ? "" : "file:///usr/share/hyperos/lockscreen/Welcome.qml"; onLoaded: { item.wall = look.item && look.item.wall ? look.item.wall : ""; item.dur = 700; item.open = true } }
}
