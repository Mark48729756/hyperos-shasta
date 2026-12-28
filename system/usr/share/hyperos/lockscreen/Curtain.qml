import QtQuick
import QtQuick.Window

Window { id: w
    property bool closing: false; property bool spin: true
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus | Qt.BypassWindowManagerHint; color: "#1a0a2e"; visible: false; title: "ksplashqml"
    property bool full: false
    Loader { id: look; source: "file:///var/lib/hyperos/login/look.qml" }
    Loader { id: hi; anchors.fill: parent; active: look.status !== Loader.Loading
        Component.onCompleted: setSource("file:///usr/share/hyperos/lockscreen/Welcome.qml", { whole: true, on: w.spin, wall: look.item && look.item.wall ? look.item.wall : "" })
        onLoaded: { item.on = Qt.binding(function() { return w.spin }); item.closing = Qt.binding(function() { return w.closing }); w.full = true } }
}
