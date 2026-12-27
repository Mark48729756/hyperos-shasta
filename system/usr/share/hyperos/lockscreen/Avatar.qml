import QtQuick
import QtQuick.Effects

Item { id: a
    property string src: ""
    implicitWidth: 104; implicitHeight: 104
    readonly property string url: src === "" ? "" : src.indexOf("file:") === 0 ? src : "file://" + src
    Image { id: def; anchors.fill: parent; source: "file:///usr/share/hyperos/avatars/person.svg"; sourceSize: Qt.size(256, 256); smooth: true; mipmap: true; visible: im.status !== Image.Ready }
    Image { id: im; anchors.fill: parent; source: a.url; sourceSize: Qt.size(256, 256); fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; smooth: true; mipmap: true; visible: false; layer.enabled: true }
    Rectangle { id: mk; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
    MultiEffect { anchors.fill: parent; source: im; visible: im.status === Image.Ready; maskEnabled: true; maskSource: mk; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
    Rectangle { anchors.fill: parent; radius: width / 2; color: "transparent"; border.width: Math.max(1, width / 60); border.color: "#33808080" }
}
