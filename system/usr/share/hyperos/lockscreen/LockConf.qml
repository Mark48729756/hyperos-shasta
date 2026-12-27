import QtQuick
import QtCore

Item { id: c
    property string type: "helv"; property bool glass: true
    property string wall: "/usr/share/wallpapers/HyperWave-Ember/contents/images/3840x2160.jpg"
    property string front: ""
    property string crop: ""
    property string video: ""
    property real dy: 0
    Settings { id: s; category: "lock"; location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/hyperos/lock.ini" }
    Component.onCompleted: {
        var old = String(s.value("style", "")); type = String(s.value("type", "")); if (["helv", "round", "space", "book", "neon", "two"].indexOf(type) < 0) type = old === "stack" ? "two" : "helv"; var g = String(s.value("glass", "")); glass = g !== "" ? g !== "0" : old !== "bold" && old !== "thin"
        for (var k of ["wall", "front", "crop", "video"]) { var v = s.value(k, ""); if (v !== undefined && String(v) !== "") c[k] = String(v) }
        dy = Number(s.value("dy", 0)) || 0
        if (String(s.value("wall", "")) === "" && String(s.value("front", "?")) === "?") { front = "/usr/share/hyperos/lockscreen/depth/HyperWave-Ember.png"; dy = ({helv: 0.1, round: 0.1, space: 0.06, book: 0.1, neon: 0.05, two: 0})[type] || 0 }
    }
}
