import QtQuick
import QtQuick.Window
import QtQml

Instantiator {
    model: Qt.application.screens
    delegate: Window { id: dw
        required property var modelData
        screen: modelData
        x: modelData.virtualX; y: modelData.virtualY; width: modelData.width; height: modelData.height
        property bool need: lv.level < 0.995; property bool keep: need
        onNeedChanged: if (need) { hideT.stop(); keep = true } else hideT.restart()
        Timer { id: hideT; interval: 2500; onTriggered: dw.keep = false }
        visible: keep
        color: "transparent"; title: "HyperDim"
        flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
        Rectangle { anchors.fill: parent; color: "black"; opacity: 1 - lv.level
            Behavior on opacity { NumberAnimation { duration: 90 } } }
    }
}
