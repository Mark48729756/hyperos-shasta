import QtQuick
import QtQuick.Window
import QtWebEngine
import "../ui"

Window {
    id: w
    visible: true; width: 1280; height: 820; title: "HyperBrowser" + (backend.private ? qsTr(" — Приватное окно") : "")
    color: "#eef1f5"
    property int cur: 0
    property var tabsData: []                    // [{title,url}]
    readonly property int barH: 54
    readonly property int tabsH: 38
    ListModel { id: tabs }

    function newTab(u) { tabs.append({ "startUrl": u || backend.startPage, "title": qsTr("Новая вкладка") }); w.cur = tabs.count - 1 }
    function closeTab(i) { if (tabs.count <= 1) { Qt.quit(); return } tabs.remove(i); w.cur = Math.min(w.cur, tabs.count - 1) }
    property Item cv: null
    function view() { return w.cv }
    function syncCv() { w.cv = pages.itemAt(w.cur) }
    onCurChanged: syncCv()
    Component.onCompleted: newTab()

    Image { id: wall; source: "file://" + backend.wallpaper; x: 0; y: 0; width: parent.width; height: w.barH + w.tabsH
            fillMode: Image.PreserveAspectCrop; opacity: 0.55 }
    Rectangle { width: parent.width; height: w.barH + w.tabsH; color: backend.private ? "#cc2b2540" : "#99f4f6f9" }

    Row { id: nav; x: 84; y: 11; spacing: 6
        Repeater { model: [{g: "back", a: 0}, {g: "fwd", a: 1}]
            Rectangle { width: 40; height: 32; radius: 16; color: nm.containsMouse ? "#22000000" : "transparent"
                Icon { anchors.centerIn: parent; n: modelData.g; sz: 17; c: "#1d1d1f" }
                MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true
                    onClicked: modelData.a === 0 ? w.view().goBack() : w.view().goForward() } } } }
    LiquidGlass {
        id: pill
        width: Math.min(620, w.width - 340); height: 36; radius: 18
        x: Math.round((w.width - width) / 2); y: 9
        backdrop: wall; backdropRect: Qt.rect(x, y, width, height)
        tint: "#a0ffffff"; strength: 14; bevel: 12; blurPx: 2
        Icon { x: 13; anchors.verticalCenter: parent.verticalCenter; n: w.cv && w.cv.url.toString().indexOf("https") === 0 ? "lock" : "globe"; sz: 14; c: "#80000000" }
        TextInput {
            id: addr; x: 36; width: parent.width - 80; anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: 14; font.family: "Inter"; color: "#1d1d1f"; selectByMouse: true; clip: true
            horizontalAlignment: activeFocus ? TextInput.AlignLeft : TextInput.AlignHCenter
            text: { var v = w.cv; if (!v) return ""; var u = v.url.toString(); return u.indexOf("start.html") >= 0 ? "" : (activeFocus ? u : u.replace(/^https?:\/\//, "").replace(/\/$/, "")) }
            onAccepted: { w.view().url = backend.resolve(text); w.view().forceActiveFocus() }
            onActiveFocusChanged: if (activeFocus) selectAll()
            Text { visible: !parent.text && !parent.activeFocus; anchors.centerIn: parent; text: qsTr("Поиск или адрес сайта"); color: "#66000000"; font: parent.font }
        }
        Icon { anchors.right: parent.right; anchors.rightMargin: 13; anchors.verticalCenter: parent.verticalCenter
               n: w.cv && w.cv.loading ? "close" : "refresh"; c: "#80000000"; sz: 15
               MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: w.view().loading ? w.view().stop() : w.view().reload() } }
    }
    Rectangle { x: w.width - 54; y: 11; width: 32; height: 32; radius: 16; color: pm.containsMouse ? "#22000000" : "transparent"
        Icon { anchors.centerIn: parent; n: "plus"; sz: 17; c: "#1d1d1f" }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: { w.newTab(); addr.forceActiveFocus() } } }

    Row { id: tabRow; x: 12; y: w.barH; height: w.tabsH - 4; spacing: 6
        Repeater { model: tabs
            Rectangle { width: Math.max(110, Math.min(220, (w.width - 80) / Math.max(1, tabs.count) - 6)); height: parent.height; radius: 12
                color: index === w.cur ? "#ffffffee" : (th.containsMouse ? "#66ffffff" : "#33ffffff")
                Behavior on color { ColorAnimation { duration: 120 } }
                Text { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 36; elide: Text.ElideRight; text: model.title
                       font.pixelSize: 12; font.family: "Inter"; color: "#1d1d1f" }
                Icon { anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter; n: "close"; sz: 11; c: "#80000000"
                       visible: th.containsMouse || index === w.cur; MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: w.closeTab(index) } }
                MouseArea { id: th; anchors.fill: parent; hoverEnabled: true; z: -1; onClicked: w.cur = index } } } }

    Item { id: holder; y: w.barH + w.tabsH; width: parent.width; height: parent.height - y
        Repeater { id: pages; model: tabs; onItemAdded: w.syncCv(); onItemRemoved: w.syncCv()
            WebEngineView {
                width: holder.width; height: holder.height
                visible: index === w.cur; url: model.startUrl
                profile: hyperProfile
                onTitleChanged: tabs.setProperty(index, "title", title || qsTr("Загрузка…"))
                onNewWindowRequested: (req) => { w.newTab(req.requestedUrl.toString()) }
                onFullScreenRequested: (req) => { req.accept(); w.visibility = req.toggleOn ? Window.FullScreen : Window.Windowed }
                settings.javascriptCanOpenWindows: false
                settings.localContentCanAccessRemoteUrls: false
                settings.localContentCanAccessFileUrls: false
            } } }

    Shortcut { sequence: "Ctrl+T"; onActivated: { w.newTab(); addr.forceActiveFocus() } }
    Shortcut { sequence: "Ctrl+W"; onActivated: w.closeTab(w.cur) }
    Shortcut { sequence: "Ctrl+L"; onActivated: addr.forceActiveFocus() }
    Shortcut { sequence: "Ctrl+R"; onActivated: w.view().reload() }
    Shortcut { sequence: "Ctrl+Tab"; onActivated: w.cur = (w.cur + 1) % tabs.count }
}
