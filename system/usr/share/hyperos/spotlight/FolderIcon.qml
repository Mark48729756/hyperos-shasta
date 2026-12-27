import QtQuick

Rectangle {
    id: fi
    property var apps: []; property var pic: null
    property real size: 112
    function slot(i) { return Qt.point(size * (0.29 + 0.21 * (i % 3)), size * (0.29 + 0.21 * Math.floor(i / 3))) }
    readonly property real mini: size * 0.18
    width: size; height: size; radius: size * 0.357
    gradient: Gradient { GradientStop { position: 0; color: "#80ffffff" } GradientStop { position: 1; color: "#40ffffff" } }
    border.width: Math.max(1, size * 0.012); border.color: "#80ffffff"
    Repeater { model: Math.min(9, fi.apps ? fi.apps.length : 0)
        Image { x: fi.slot(index).x - width / 2; y: fi.slot(index).y - height / 2; width: fi.mini; height: width; sourceSize: Qt.size(64, 64); smooth: true; mipmap: true
                source: fi.pic ? fi.pic(fi.apps[index].icon, fi.apps[index].id) : "image://theme/" + fi.apps[index].icon } }
}
