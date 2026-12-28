import QtQuick

Rectangle {
    id: root
    width: 1920; height: 1080; color: "black"
    property string firstUser: ""
    property string pickedUser: ""
    property string userName: pickedUser !== "" ? pickedUser : (userModel.lastUser !== "" ? userModel.lastUser : firstUser)
    property bool showPw: false
    property bool pickerOpen: false
    property var names: ({})
    readonly property string shownName: names[userName] || userName
    Repeater { model: userModel; delegate: Item { Component.onCompleted: { if (index === 0 && root.firstUser === "") root.firstUser = model.name
        var n = root.names; n[model.name] = model.realName; root.names = n; root.namesChanged() } } }
    property bool wrong: false
    readonly property bool noPw: ("," + String(config.noPasswordUsers || "") + ",").indexOf("," + userName + ",") >= 0 && userName !== ""

    readonly property string lang: { var l = Qt.locale().name.substring(0, 2); return tx[l] !== undefined ? l : "ru" }
    readonly property var tx: ({
        ru: {login: "Войти", enter: "Введите пароль", caps: "Включён Caps Lock", fail: "Не удалось войти", wrong: "Неверный пароль", sleep: "Сон", restart: "Перезагрузка", off: "Выключить"},
        uk: {login: "Увійти", enter: "Введіть пароль", caps: "Увімкнено Caps Lock", fail: "Не вдалося увійти", wrong: "Неправильний пароль", sleep: "Сон", restart: "Перезавантаження", off: "Вимкнути"},
        en: {login: "Log in", enter: "Enter password", caps: "Caps Lock is on", fail: "Could not log in", wrong: "Wrong password", sleep: "Sleep", restart: "Restart", off: "Shut down"},
        kk: {login: "Кіру", enter: "Құпиясөзді енгізіңіз", caps: "Caps Lock қосулы", fail: "Кіру мүмкін болмады", wrong: "Құпиясөз қате", sleep: "Ұйқы", restart: "Қайта қосу", off: "Өшіру"} })
    function tr(k) { return tx[lang][k] }

    readonly property real k: Math.max(1, Math.min(height / 1080, width / 900))
    property real intro: 0; property real leave: 0; readonly property real vis: intro * (1 - leave)
    readonly property bool wallReady: face.status === Loader.Error || (face.item !== null && look.status !== Loader.Loading && face.item.loaded)
    onWallReadyChanged: if (wallReady) introAnim.start()
    Timer { interval: 1500; running: true; onTriggered: if (root.intro === 0 && !introAnim.running) introAnim.start() }
    NumberAnimation { id: introAnim; target: root; property: "intro"; from: 0; to: 1; duration: 620; easing.type: Easing.OutCubic }
    NumberAnimation { id: leaveAnim; target: root; property: "leave"; to: 1; duration: 340; easing.type: Easing.InCubic }
    Image { id: bgImg; anchors.fill: parent; visible: face.status === Loader.Error; source: visible ? "background.jpg" : ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(root.width, 0) }
    Loader { id: look; source: "file:///var/lib/hyperos/login/look.qml" }
    Loader { id: face; anchors.fill: parent; source: look.status === Loader.Ready || look.status === Loader.Error ? "file:///usr/share/hyperos/lockscreen/LockFace.qml" : ""
        onLoaded: { item.lang = root.lang; item.intro = Qt.binding(function() { return root.intro }); item.leave = Qt.binding(function() { return root.leave })
            var l = look.item; if (l) { item.type = l.type; item.glass = l.glass; item.wall = l.wall; item.front = l.front; item.dy = l.dy }
            else { item.front = "/usr/share/hyperos/lockscreen/depth/HyperWave-Ember.png"; item.dy = 0.1 } } }
    Text { id: timeT; visible: face.status === Loader.Error; anchors.horizontalCenter: parent.horizontalCenter; y: root.height * 0.12
        color: "#f2ffffff"; font.pixelSize: root.height * 0.13; font.weight: Font.DemiBold; font.family: "Inter" }    Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: { var d = new Date(); timeT.text = Qt.formatTime(d, "hh:mm"); if (face.item) face.item.now = d } }

    function go() { sddm.login(root.userName, root.noPw ? "" : pw.text, sessionModel.lastIndex) }
    Column {
        id: login
        anchors.horizontalCenter: parent.horizontalCenter; spacing: 18; opacity: root.vis
        scale: root.k; transformOrigin: Item.Top
        y: Math.min(Math.round(root.height * 0.62), root.height - (128 + height) * root.k) + 34 * (1 - root.intro) + 24 * root.leave
        Column { anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
            Loader { width: 104; height: 104; anchors.horizontalCenter: parent.horizontalCenter; source: "file:///usr/share/hyperos/lockscreen/Avatar.qml"
                onLoaded: item.src = Qt.binding(function() { return root.userName === "" ? "" : "/var/lib/AccountsService/icons/" + root.userName }) }
            Text { id: nameT; anchors.horizontalCenter: parent.horizontalCenter
                text: root.shownName
                color: "white"; font.pixelSize: 20; font.weight: Font.DemiBold; font.family: "Inter"
                Image { visible: userModel.count > 1; anchors.left: parent.right; anchors.leftMargin: 7; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; sourceSize: Qt.size(28, 28); source: "chevron.svg" }
                MouseArea { anchors.fill: parent; anchors.margins: -8; enabled: userModel.count > 1
                    onClicked: root.pickerOpen = !root.pickerOpen } }
        }
        Rectangle {
            id: enterBtn; visible: root.noPw; width: 54; height: 54; radius: 27; anchors.horizontalCenter: parent.horizontalCenter
            color: enterMa.pressed ? "#80ffffff" : "#4dffffff"; border.width: 1; border.color: activeFocus ? "#ffffffff" : "#80ffffff"
            scale: enterMa.pressed ? 0.92 : 1; Behavior on scale { NumberAnimation { duration: 90 } }
            Image { anchors.centerIn: parent; width: 24; height: 24; source: "arrow.svg"; sourceSize: Qt.size(48, 48) }
            focus: root.noPw; Keys.onReturnPressed: root.go(); Keys.onEnterPressed: root.go(); Keys.onSpacePressed: root.go()
            MouseArea { id: enterMa; anchors.fill: parent; onClicked: root.go() }
        }
        Rectangle {
            id: field; visible: !root.noPw; width: 300; height: 44; radius: 22; anchors.horizontalCenter: parent.horizontalCenter
            color: "#40ffffff"; border.width: 1; border.color: root.wrong ? "#ff6a5e" : pw.activeFocus ? "#b3ffffff" : "#59ffffff"
            Text { anchors.verticalCenter: parent.verticalCenter; x: 20; visible: pw.text.length === 0
                text: root.tr("enter"); color: "#a6ffffff"; font.pixelSize: 17; font.family: "Inter" }
            TextInput { id: pw; anchors.fill: parent; anchors.leftMargin: 20; anchors.rightMargin: 84
                verticalAlignment: TextInput.AlignVCenter; echoMode: root.showPw ? TextInput.Normal : TextInput.Password; passwordCharacter: "•"
                color: "white"; selectionColor: "#0a84ff"; font.pixelSize: 17; font.family: "Inter"; focus: !root.noPw; clip: true
                onTextChanged: if (text !== "") root.wrong = false
                Keys.onReturnPressed: root.go(); Keys.onEnterPressed: root.go() }
            Rectangle { width: 32; height: 32; radius: 16; anchors.right: parent.right; anchors.rightMargin: 44
                anchors.verticalCenter: parent.verticalCenter; color: root.showPw ? "#59ffffff" : "#22ffffff"
                Image { anchors.centerIn: parent; width: 19; height: 19; sourceSize: Qt.size(38, 38); source: root.showPw ? "eye.svg" : "eyeoff.svg" }
                MouseArea { anchors.fill: parent; onClicked: { root.showPw = !root.showPw; pw.forceActiveFocus() } } }
            Rectangle { width: 32; height: 32; radius: 16; anchors.right: parent.right; anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter; color: pw.text.length > 0 ? "#ffffffff" : "#33ffffff"
                Image { anchors.centerIn: parent; width: 19; height: 19; sourceSize: Qt.size(38, 38); opacity: pw.text.length > 0 ? 1 : 0.7; source: pw.text.length > 0 ? "arrow-dark.svg" : "arrow.svg" }
                MouseArea { anchors.fill: parent; onClicked: root.go() } }
            transform: Translate { id: shakeT; x: 0 }
        }
        Row { anchors.horizontalCenter: parent.horizontalCenter; visible: !root.noPw && keyboard.capsLock; spacing: 7
            Image { width: 16; height: 16; sourceSize: Qt.size(32, 32); anchors.verticalCenter: parent.verticalCenter; source: "caps.svg" }
            Text { text: root.tr("caps"); color: "#ffd60a"; font.pixelSize: 14; font.weight: Font.DemiBold; font.family: "Inter" } }
        Text { anchors.horizontalCenter: parent.horizontalCenter; visible: root.wrong
            text: root.noPw ? root.tr("fail") : root.tr("wrong"); color: "white"; opacity: 0.85; font.pixelSize: 14; font.family: "Inter" }
        Column {
            visible: root.pickerOpen && userModel.count > 1; spacing: 6; anchors.horizontalCenter: parent.horizontalCenter
            Repeater { model: userModel
                delegate: Rectangle { width: 260; height: 36; radius: 18; anchors.horizontalCenter: parent.horizontalCenter
                    color: model.name === root.userName ? "#59ffffff" : "#33ffffff"; border.width: 1; border.color: "#59ffffff"
                    Text { anchors.centerIn: parent; text: model.realName !== "" ? model.realName : model.name
                        color: "white"; font.pixelSize: 15; font.family: "Inter"; elide: Text.ElideRight; width: parent.width - 24; horizontalAlignment: Text.AlignHCenter }
                    MouseArea { anchors.fill: parent
                        onClicked: { root.pickedUser = model.name; root.pickerOpen = false; root.wrong = false; pw.text = "" } } } }
        }
    }    SequentialAnimation { id: shake
        NumberAnimation { target: shakeT; property: "x"; to: -14; duration: 50 }
        NumberAnimation { target: shakeT; property: "x"; to: 14; duration: 80 }
        NumberAnimation { target: shakeT; property: "x"; to: -8; duration: 70 }
        NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 50 } }
    Connections { target: sddm
        function onLoginSucceeded() { leaveAnim.start(); hello.opacity = 1; if (hello.item) hello.item.on = true }
        function onLoginFailed() { root.wrong = true; pw.text = ""; root.showPw = false; shake.start() } }

    Loader { id: hello; z: 100; anchors.fill: parent; opacity: 0; visible: opacity > 0; source: root.intro === 1 ? "file:///usr/share/hyperos/lockscreen/Welcome.qml" : ""
        Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        onLoaded: { item.on = false; item.lang = root.lang; item.wall = look.item && look.item.wall ? look.item.wall : "" } }

    Rectangle { id: kb
        property int n: 0; property string cur: ""
        function look() { var a = keyboard && keyboard.layouts ? keyboard.layouts : []; n = a.length; var l = n > 0 ? a[keyboard.currentLayout] : null, s = l ? String(l.shortName).toUpperCase() : ""; cur = s === "US" ? "EN" : s }
        Timer { interval: 300; repeat: true; running: true; triggeredOnStart: true; onTriggered: kb.look() }
        visible: n > 1; opacity: root.vis; anchors.right: parent.right; anchors.rightMargin: 22 * root.k; y: 14 * root.k; scale: root.k; transformOrigin: Item.TopRight; height: 30; width: kbT.implicitWidth + 28; radius: 15; color: kbMa.pressed ? "#66ffffff" : "#40ffffff"; border.width: 1; border.color: "#59ffffff"
        Text { id: kbT; anchors.centerIn: parent; text: kb.cur
            color: "white"; font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: 14 }
        MouseArea { id: kbMa; anchors.fill: parent; onClicked: { keyboard.currentLayout = (keyboard.currentLayout + 1) % kb.n; kb.look(); if (!root.noPw) pw.forceActiveFocus() } } }
    Row {
        id: powerRow
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 40 * root.k; scale: root.k; transformOrigin: Item.Bottom; spacing: 28; opacity: root.vis
        Repeater { model: [[root.tr("sleep"), "sleep.svg"], [root.tr("restart"), "restart.svg"], [root.tr("off"), "power.svg"]]
            Column { spacing: 6
                Rectangle { width: 42; height: 42; radius: 21; color: "#40ffffff"; anchors.horizontalCenter: parent.horizontalCenter
                    border.width: 1; border.color: "#59ffffff"
                    Image { anchors.centerIn: parent; width: 22; height: 22; source: modelData[1]; sourceSize: Qt.size(44, 44) }
                    MouseArea { anchors.fill: parent
                        onClicked: index === 0 ? sddm.suspend() : index === 1 ? sddm.reboot() : sddm.powerOff() } }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData[0]; color: "#d9ffffff"; font.pixelSize: 12; font.family: "Inter" } } }
    }
}
