import QtQuick

Row { id: row
    property var sm: null; property string lang: "ru"; spacing: 28
    readonly property var tx: ({ru: ["Сон", "Перезагрузка", "Выключить"], uk: ["Сон", "Перезавантаження", "Вимкнути"], en: ["Sleep", "Restart", "Shut down"], kk: ["Ұйқы", "Қайта қосу", "Өшіру"]})
    function act(i) { if (!sm) return; try { if (i === 0) sm.suspend(); else if (i === 1) sm.requestReboot(0); else sm.requestShutdown(0) } catch (e) {} }
    Repeater { model: ["sleep", "restart", "power"]
        Column { spacing: 6; visible: index !== 0 || (row.sm !== null && row.sm.canSuspend === true)
            Rectangle { width: 42; height: 42; radius: 21; anchors.horizontalCenter: parent.horizontalCenter; color: ma.pressed ? "#66ffffff" : "#40ffffff"; border.width: 1; border.color: "#59ffffff"
                Image { anchors.centerIn: parent; width: 22; height: 22; sourceSize: Qt.size(44, 44); source: "file:///usr/share/hyperos/lockscreen/icons/" + modelData + ".svg" }
                MouseArea { id: ma; anchors.fill: parent; onClicked: row.act(index) } }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: (row.tx[row.lang] || row.tx.en)[index]; color: "#d9ffffff"; font.pixelSize: 12; font.family: "Inter" } } }
}
