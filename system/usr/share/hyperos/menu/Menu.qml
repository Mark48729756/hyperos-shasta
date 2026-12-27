import QtQuick
import QtQuick.Window
import "../ui"

Window {
    id: w
    color: "transparent"; title: "HyperOS"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    x: 0; y: 0; width: Screen.width; height: Screen.height
    visibility: Window.FullScreen
    property bool ready: false
    readonly property bool dark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark
    Timer { interval: 500; running: true; onTriggered: w.ready = true }
    onActiveChanged: if (!active && ready) bye()
    function bye() { if (!closeA.running) closeA.start() }
    Component.onCompleted: { blur.setArea(0, 0, menu.width + 40, menu.y + menu.height + 40, 16, 7); openA.start(); keys.forceActiveFocus() }
    Timer { interval: 200; running: true; onTriggered: blur.setBlur(menu.x, menu.y, menu.width, menu.height, 16) }
    Item { id: keys; focus: true; Keys.onEscapePressed: w.bye()
        property int sel: -1
        function go(d) { var n = backend.items.length, i = sel; do i = (i + d + n) % n; while (backend.items[i].sep); sel = i }
        Keys.onDownPressed: go(1)
        Keys.onUpPressed: { if (sel < 0) sel = 0; go(-1) }
        Keys.onReturnPressed: if (sel >= 0) backend.run(sel)
        Keys.onEnterPressed: if (sel >= 0) backend.run(sel) }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: w.bye() }

    GlassMark { visible: blur.fx; win: menu.parent; pr: 16 * menu.scale; po: menu.opacity; px: menu.x; py: menu.y; pw: menu.width * menu.scale; ph: menu.height * menu.scale }
    Item {
        id: menu
        x: 8; y: 32; width: 270
        height: { var h = 16; for (var i = 0; i < backend.items.length; i++) h += backend.items[i].sep ? 11 : 28; return h }
        transformOrigin: Item.TopLeft; opacity: 0; scale: 0.86
        ParallelAnimation { id: openA
            NumberAnimation { target: menu; property: "scale"; to: 1; duration: 230; easing.type: Easing.OutCubic }
            NumberAnimation { target: menu; property: "opacity"; to: 1; duration: 110 } }
        SequentialAnimation { id: closeA
            NumberAnimation { target: menu; property: "opacity"; to: 0; duration: 130 }
            ScriptAction { script: Qt.quit() } }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        Glass { anchors.fill: parent; radius: 16; dark: w.dark; tintOpacity: 1.5; sheen: 0.9; visible: !blur.fx }
        Rectangle { anchors.fill: parent; radius: 16; visible: blur.fx; color: w.dark ? "#8c222226" : "#99f6f6fa"; border.width: 1; border.color: w.dark ? "#33ffffff" : "#73ffffff" }
        Column {
            x: 6; y: 8; width: parent.width - 12
            Repeater { model: backend.items
                Item {
                    width: parent.width; height: modelData.sep ? 11 : 28
                    readonly property bool on: ma.containsMouse || keys.sel === index
                    Rectangle { visible: modelData.sep; x: 8; width: parent.width - 16; height: 1; y: 5; color: w.dark ? "#33ffffff" : "#26000000" }
                    Rectangle { visible: !modelData.sep; anchors.fill: parent; radius: 9; color: parent.on ? "#d90a6cff" : "transparent"
                        Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: modelData.label
                            font.pixelSize: 13; font.family: "Inter"; font.weight: index === 0 ? Font.DemiBold : Font.Normal
                            color: parent.parent.on ? "white" : (w.dark ? "#f2f2f5" : "#1d1d1f") }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; enabled: !modelData.sep; onClicked: backend.run(index) } }
                }
            }
        }
    }
}
