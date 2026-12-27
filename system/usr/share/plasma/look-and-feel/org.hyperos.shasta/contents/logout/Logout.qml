import QtQuick
import org.kde.coreaddons as KCoreAddons
import org.kde.plasma.private.sessions

Item { id: root
    height: screenGeometry.height; width: screenGeometry.width
    signal logoutRequested(); signal haltRequested(); signal haltUpdateRequested(); signal suspendRequested(int spdMethod); signal rebootRequested(); signal rebootRequested2(int opt)
    signal rebootUpdateRequested(); signal cancelRequested(); signal lockScreenRequested(); signal cancelSoftwareUpdateRequested()
    readonly property var tx: ({
        ru: {sleep: "Сон", restart: "Перезагрузка", off: "Выключить", out: "Выйти", cancel: "Отмена", tOff: "Компьютер выключится через %1 с", tRe: "Компьютер перезагрузится через %1 с", tOut: "Выход из системы через %1 с", others: "На компьютере работает ещё кто-то. Несохранённое у него пропадёт."},
        uk: {sleep: "Сон", restart: "Перезавантаження", off: "Вимкнути", out: "Вийти", cancel: "Скасувати", tOff: "Комп’ютер вимкнеться через %1 с", tRe: "Комп’ютер перезавантажиться через %1 с", tOut: "Вихід із системи через %1 с", others: "На комп’ютері працює ще хтось. Незбережене в нього зникне."},
        kk: {sleep: "Ұйқы", restart: "Қайта жүктеу", off: "Өшіру", out: "Шығу", cancel: "Бас тарту", tOff: "Компьютер %1 с кейін өшеді", tRe: "Компьютер %1 с кейін қайта жүктеледі", tOut: "Жүйеден %1 с кейін шығады", others: "Компьютерде тағы біреу жұмыс істеп жатыр. Оның сақталмағаны жоғалады."},
        en: {sleep: "Sleep", restart: "Restart", off: "Shut down", out: "Log out", cancel: "Cancel", tOff: "Shutting down in %1 s", tRe: "Restarting in %1 s", tOut: "Logging out in %1 s", others: "Someone else is using this computer. Their unsaved work will be lost."}})
    readonly property var t: tx[Qt.locale().name.substring(0, 2)] || tx.en
    readonly property bool all: sdtype === ShutdownType.ShutdownTypeDefault
    readonly property bool upd: typeof softwareUpdatePending !== "undefined" && softwareUpdatePending
    readonly property real k: Math.max(1, Math.min(height / 1080, width / 900))
    function act(a) { if (a === "sleep") suspendRequested(2); else if (a === "restart") upd ? rebootUpdateRequested() : rebootRequested(); else if (a === "off") upd ? haltUpdateRequested() : haltRequested(); else logoutRequested() }
    readonly property string asked: sdtype === ShutdownType.ShutdownTypeReboot ? "restart" : sdtype === ShutdownType.ShutdownTypeNone ? "out" : "off"
    readonly property var items: all ? [{a: "sleep", i: "sleep", on: spdMethods.SuspendState === true}, {a: "restart", i: "restart", on: maysd}, {a: "off", i: "power", on: maysd}, {a: "out", i: "out", on: true}].filter((x) => x.on) : [{a: asked, i: asked === "off" ? "power" : asked, on: true}]
    property int cur: Math.max(0, items.findIndex((x) => x.a === "off"))
    property int secs: 30
    Timer { interval: 1000; repeat: true; running: !root.all; onTriggered: { root.secs--; if (root.secs <= 0) { running = false; root.act(root.asked) } } }
    KCoreAddons.KUser { id: me }
    SessionsModel { id: others; includeUnusedSessions: false; includeOwnSession: false }

    focus: true
    Keys.onEscapePressed: root.cancelRequested()
    Keys.onLeftPressed: root.cur = (root.cur + root.items.length - 1) % root.items.length
    Keys.onRightPressed: root.cur = (root.cur + 1) % root.items.length
    Keys.onTabPressed: root.cur = (root.cur + 1) % root.items.length
    Keys.onReturnPressed: root.act(root.items[root.cur].a)
    Keys.onEnterPressed: root.act(root.items[root.cur].a)

    opacity: 0; NumberAnimation on opacity { to: 1; duration: 160 }
    Rectangle { anchors.fill: parent; color: "#b30b0812" }
    MouseArea { anchors.fill: parent; onClicked: root.cancelRequested() }
    Column { anchors.centerIn: parent; spacing: 34; scale: root.k
        Column { anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
            Loader { anchors.horizontalCenter: parent.horizontalCenter; width: 104; height: 104; source: "file:///usr/share/hyperos/lockscreen/Avatar.qml"; onLoaded: item.src = String(me.faceIconUrl).replace("file://", "") }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: me.fullName || me.loginName; color: "white"; font.family: "Inter"; font.pixelSize: 20; font.weight: Font.DemiBold } }
        Text { visible: !root.all; anchors.horizontalCenter: parent.horizontalCenter; text: (root.asked === "off" ? root.t.tOff : root.asked === "restart" ? root.t.tRe : root.t.tOut).arg(root.secs); color: "#d9ffffff"; font.family: "Inter"; font.pixelSize: 16 }
        Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 26
            Repeater { model: root.items
                Item { width: 96; height: 92; readonly property bool sel: index === root.cur
                    Rectangle { id: c; anchors.horizontalCenter: parent.horizontalCenter; width: 64; height: 64; radius: 32; color: ma.pressed ? "#80ffffff" : parent.sel ? "#59ffffff" : "#2effffff"; border.width: parent.sel ? 2 : 1; border.color: parent.sel ? "#e6ffffff" : "#59ffffff"
                        scale: ma.pressed ? 0.93 : 1; Behavior on scale { NumberAnimation { duration: 90 } } Behavior on color { ColorAnimation { duration: 110 } }
                        Image { anchors.centerIn: parent; width: 30; height: 30; sourceSize: Qt.size(90, 90); source: "icons/" + modelData.i + ".svg" } }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; anchors.top: c.bottom; anchors.topMargin: 9; text: root.t[modelData.a]; color: "#e6ffffff"; font.family: "Inter"; font.pixelSize: 14; font.weight: parent.sel ? Font.DemiBold : Font.Normal }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onEntered: root.cur = index; onClicked: root.act(modelData.a) } } } }
        Text { visible: others.count > 0; anchors.horizontalCenter: parent.horizontalCenter; text: root.t.others; color: "#ffd60a"; font.family: "Inter"; font.pixelSize: 14 }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: ct.implicitWidth + 44; height: 40; radius: 20; color: cm.pressed ? "#59ffffff" : "#2effffff"; border.width: 1; border.color: "#59ffffff"
            Text { id: ct; anchors.centerIn: parent; text: root.t.cancel; color: "white"; font.family: "Inter"; font.pixelSize: 15; font.weight: Font.Medium }
            MouseArea { id: cm; anchors.fill: parent; onClicked: root.cancelRequested() } } }
}