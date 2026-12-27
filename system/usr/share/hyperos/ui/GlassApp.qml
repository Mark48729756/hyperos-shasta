import QtQuick
import QtQuick.Window

Window {
    id: w
    visible: true; color: "transparent"; flags: Qt.Window | Qt.FramelessWindowHint
    width: 1080; height: 700; minimumWidth: 720; minimumHeight: 480
    property bool dark: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark || app.dark
    property color accent: "#0a84ff"
    property var items: []
    property string cur: ""; property string q: ""; property string hint: qsTr("Поиск")
    signal picked(string k)
    default property alias page: view.data
    property alias over: overIt.data
    property alias top: topIt.data
    readonly property alias layerItem: pane
    readonly property color fg: dark ? "#f5f5f7" : "#1d1d1f"
    readonly property color sub: dark ? "#a1a1a8" : "#6e6e73"
    readonly property color line: dark ? "#2effffff" : "#1a000000"
    readonly property color hover: dark ? "#17ffffff" : "#0d000000"
    readonly property color fill: dark ? "#26ffffff" : "#12000000"
    readonly property color paneBg: dark ? "#ff1c1c20" : "#fffcfcfe"
    readonly property bool maxed: visibility === Window.Maximized || visibility === Window.FullScreen
    readonly property int sideW: 216
    readonly property real pageW: pane.width; readonly property real pageH: pane.height
    readonly property int rad: maxed ? 1 : 24
    function focusKeys() { keys.forceActiveFocus() }
    signal key(var e)
    function area() { blur.setArea(0, 0, width, height, rad, 14); blurT.restart() }
    onWidthChanged: area(); onHeightChanged: area(); onRadChanged: area()
    Component.onCompleted: { area(); keys.forceActiveFocus() }
    Timer { id: blurT; interval: 250; onTriggered: blur.setBlur(0, 0, w.width, w.height, w.rad) }
    Item { id: keys; focus: true; Keys.onPressed: (e) => {
        if (e.modifiers & Qt.ControlModifier && (e.key === Qt.Key_W || e.key === Qt.Key_Q)) { w.close(); e.accepted = true }
        else if (e.modifiers & Qt.ControlModifier && e.key === Qt.Key_F) { find.forceActiveFocus(); e.accepted = true }
        else w.key(e) } }

    GlassMark { visible: blur.fx; win: frame.parent; pr: w.rad; px: 0; py: 0; pw: w.width; ph: w.height }
    Rectangle { id: frame; anchors.fill: parent; radius: w.maxed ? 0 : w.rad; border.width: w.maxed ? 0 : 1; border.color: w.dark ? "#3dffffff" : "#80ffffff"
        color: blur.fx ? (w.dark ? "#c71c1c22" : "#99f2f2f7") : (w.dark ? "#ff26262b" : "#fff0f0f5") }

    Item { x: 0; y: 0; width: w.sideW; height: parent.height
        Item { width: parent.width; height: 48; DragHandler { target: null; onActiveChanged: if (active) w.startSystemMove() } }
        Row { x: 18; y: 18; spacing: 8; id: lights; property bool hov: false
            HoverHandler { onHoveredChanged: lights.hov = hovered }
            Repeater { model: ["#ff5f57", "#febc2e", "#28c840"]
                Rectangle { width: 14; height: 14; radius: 7; color: modelData; border.width: 1; border.color: "#26000000"
                    Icon { visible: lights.hov; anchors.centerIn: parent; n: ["close", "minus", "plus"][index]; sz: 10; c: "#99000000" }
                    MouseArea { anchors.fill: parent; onClicked: index === 0 ? w.close() : index === 1 ? w.showMinimized() : (w.maxed ? w.showNormal() : w.showMaximized()) } } } }
        Rectangle { x: 12; y: 50; width: parent.width - 24; height: 32; radius: 16; color: w.fill; border.width: find.activeFocus ? 1.5 : 0; border.color: w.accent
            Icon { x: 11; anchors.verticalCenter: parent.verticalCenter; n: "search"; sz: 15; c: w.sub }
            TextInput { id: find; x: 32; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 44; color: w.fg; font.pixelSize: 13; font.family: "Inter"; clip: true; selectByMouse: true; selectionColor: w.accent
                onTextChanged: w.q = text.trim().toLowerCase(); Keys.onEscapePressed: { text = ""; keys.forceActiveFocus() }
                Text { visible: !parent.text; width: parent.width; elide: Text.ElideRight; text: w.hint; color: w.sub; font: parent.font } } }
        ListView { x: 10; y: 94; width: parent.width - 20; height: parent.height - y - 10; model: w.items; clip: true; interactive: contentHeight > height; spacing: 1
            delegate: Item { width: ListView.view.width; height: modelData.t !== undefined ? 34 : 34
                Text { visible: modelData.t !== undefined; x: 8; y: 14; text: modelData.t || ""; color: w.sub; font.pixelSize: 11; font.weight: Font.DemiBold; font.family: "Inter" }
                Rectangle { visible: modelData.k !== undefined; anchors.fill: parent; radius: 11; readonly property bool on: w.cur === modelData.k && w.q === ""
                    color: on ? (w.dark ? "#33ffffff" : "#1f000000") : sma.containsMouse ? w.hover : "transparent"; Behavior on color { ColorAnimation { duration: 140 } }
                    Icon { x: 9; anchors.verticalCenter: parent.verticalCenter; sz: 19; n: modelData.i || ""; c: w.accent }
                    Text { x: 38; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 46 - (bdg.visible ? 26 : 0); elide: Text.ElideRight; text: modelData.n || ""; color: w.fg; font.pixelSize: 13; font.family: "Inter"; font.weight: parent.on ? Font.DemiBold : Font.Medium }
                    Rectangle { id: bdg; visible: (modelData.b || 0) > 0; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: Math.max(20, bt.implicitWidth + 12); height: 18; radius: 9; color: w.accent
                        Text { id: bt; anchors.centerIn: parent; text: modelData.b || ""; color: "white"; font.pixelSize: 11; font.weight: Font.DemiBold; font.family: "Inter" } }
                    MouseArea { id: sma; anchors.fill: parent; hoverEnabled: true; onClicked: { find.text = ""; w.cur = modelData.k; w.picked(modelData.k); keys.forceActiveFocus() } } } } } }

    Item { id: pane; x: w.sideW; y: 8; width: parent.width - x - 8; height: parent.height - 16
        Rectangle { anchors.fill: parent; radius: 18; color: w.paneBg }
        Item { id: view; anchors.fill: parent; clip: true } }
    Rectangle { x: pane.x; y: pane.y; width: pane.width; height: pane.height; radius: 18; color: "transparent"; border.width: 1; border.color: w.line }
    Item { x: pane.x; y: 0; width: pane.width; height: 40; DragHandler { target: null; onActiveChanged: if (active) w.startSystemMove() } }
    Item { id: overIt; x: pane.x; y: pane.y; width: pane.width; height: pane.height }
    Item { id: topIt; anchors.fill: parent }

    component Edge: MouseArea { property int edges; hoverEnabled: true; enabled: !w.maxed; z: 90
        cursorShape: (edges === Qt.LeftEdge || edges === Qt.RightEdge) ? Qt.SizeHorCursor : (edges === Qt.TopEdge || edges === Qt.BottomEdge) ? Qt.SizeVerCursor : (edges === (Qt.LeftEdge | Qt.TopEdge) || edges === (Qt.RightEdge | Qt.BottomEdge)) ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
        onPressed: w.startSystemResize(edges) }
    Edge { edges: Qt.LeftEdge; x: 0; y: 12; width: 5; height: parent.height - 24 }
    Edge { edges: Qt.RightEdge; x: parent.width - 5; y: 12; width: 5; height: parent.height - 24 }
    Edge { edges: Qt.TopEdge; x: 12; y: 0; width: parent.width - 24; height: 5 }
    Edge { edges: Qt.BottomEdge; x: 12; y: parent.height - 5; width: parent.width - 24; height: 5 }
    Edge { edges: Qt.LeftEdge | Qt.TopEdge; x: 0; y: 0; width: 12; height: 12 }
    Edge { edges: Qt.RightEdge | Qt.TopEdge; x: parent.width - 12; y: 0; width: 12; height: 12 }
    Edge { edges: Qt.LeftEdge | Qt.BottomEdge; x: 0; y: parent.height - 12; width: 12; height: 12 }
    Edge { edges: Qt.RightEdge | Qt.BottomEdge; x: parent.width - 12; y: parent.height - 12; width: 12; height: 12 }
}
