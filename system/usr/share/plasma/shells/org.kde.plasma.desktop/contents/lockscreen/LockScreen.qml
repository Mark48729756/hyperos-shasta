import QtQuick
import QtQuick.Shapes

Item {
    id: root
    implicitWidth: 1920; implicitHeight: 1080
    property bool debug: false
    property string notification
    signal clearPassword()
    signal notificationRepeated()
    property bool viewVisible: false
    property bool suspendToRamSupported: false
    property bool suspendToDiskSupported: false
    signal suspendToDisk()
    signal suspendToRam()
    onClearPassword: { pw.text = ""; pw.eyeOn = false }
    property bool ready: false
    property bool busy: false
    property string note: ""
    property bool nopass: false
    property bool forcePass: false
    readonly property bool noPassUi: nopass && !forcePass
    property bool granted: false
    property date now: new Date()
    property bool idle: false
    function poke() { idle = false; idleT.restart() }
    Timer { id: idleT; interval: 120000; running: true; onTriggered: root.idle = true }
    HoverHandler { onPointChanged: root.poke() }
    property bool caps: false
    readonly property string lang: { var l = Qt.locale().name.substring(0, 2); return tx[l] !== undefined ? l : "ru" }
    readonly property var tx: ({
        ru: {fail: "Лицо не распознано", left: "Поверните голову влево", right: "Поверните голову вправо", none: "Разблокировка недоступна", hasPw: "У этой учётной записи есть пароль", wrong: "Неверный пароль", wait: "Проверяю…", enter: "Введите пароль", caps: "Включён Caps Lock", locked: "Экран заблокирован", sw: "Сменить пользователя"},
        uk: {fail: "Обличчя не розпізнано", left: "Поверніть голову ліворуч", right: "Поверніть голову праворуч", none: "Розблокування недоступне", hasPw: "Цей обліковий запис має пароль", wrong: "Неправильний пароль", wait: "Перевіряю…", enter: "Введіть пароль", caps: "Увімкнено Caps Lock", locked: "Екран заблоковано", sw: "Змінити користувача"},
        en: {fail: "Face not recognized", left: "Turn your head left", right: "Turn your head right", none: "Unlocking is unavailable", hasPw: "This account has a password", wrong: "Wrong password", wait: "Checking…", enter: "Enter password", caps: "Caps Lock is on", locked: "Screen is locked", sw: "Switch user"},
        kk: {fail: "Бет танылмады", left: "Басыңызды солға бұрыңыз", right: "Басыңызды оңға бұрыңыз", none: "Құлыпты ашу қолжетімсіз", hasPw: "Бұл тіркелгінің құпиясөзі бар", wrong: "Құпиясөз қате", wait: "Тексеріп жатырмын…", enter: "Құпиясөзді енгізіңіз", caps: "Caps Lock қосулы", locked: "Экран құлыптаулы", sw: "Пайдаланушыны ауыстыру"} })
    function tr(k) { return tx[lang][k] }
    readonly property var au: { try { return authenticator } catch (e) { return null } }
    function has(n) { return au !== null && au !== undefined && typeof au[n] === "function" }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
    readonly property real k: Math.max(1, Math.min(height / 1080, width / 900))
    property string userLabel: ""
    property var sm: null
    property var kbd: null
    readonly property string kbdName: kbd !== null && kbd.hasMultipleKeyboardLayouts && kbd.layoutNames ? String(kbd.layoutNames.shortName).toUpperCase().replace(/^US$/, "EN") : ""
    property int people: 1
    readonly property bool canSwitch: people > 1 && sm !== null && (sm.canSwitchUser === undefined || sm.canSwitchUser === true)
    function switchUser() {
        if (!sm) return
        try { if (typeof sm.switchUser === "function") sm.switchUser(); else if (typeof sm.startNewSession === "function") sm.startNewSession() } catch (e) {}
    }
    Component.onCompleted: {
        start(); pw.forceActiveFocus()
        try { root.userLabel = String(kscreenlocker_userName) } catch (e) {}
        try { root.kbd = Qt.createQmlObject('import QtQuick\nimport org.kde.plasma.workspace.components as PW\nPW.KeyboardLayoutSwitcher { visible: false }', root, "kbd") } catch (e) {}
        try { root.sm = Qt.createQmlObject('import QtQuick\nimport org.kde.plasma.private.sessions 2.0\nSessionManagement {}', root, "sessions") } catch (e) {}
    }

    property real intro: 0
    property real leave: 0
    property bool leaving: false
    readonly property bool wallReady: face.status === Loader.Error || (face.item !== null && (face.item.loaded === undefined || face.item.loaded))
    onWallReadyChanged: if (wallReady) introAnim.start()
    Timer { interval: 700; running: true; onTriggered: if (!introAnim.running && root.intro === 0) introAnim.start() }
    NumberAnimation { id: introAnim; target: root; property: "intro"; from: 0; to: 1; duration: 520; easing.type: Easing.OutCubic }
    NumberAnimation { id: leaveAnim; target: root; property: "leave"; from: 0; to: 1; duration: 340; easing.type: Easing.InCubic
        onFinished: Qt.quit() }
    function unlockNow() { if (leaving) return; leaving = true
        if (boot && hello.status === Loader.Ready) { pw.text = ""; pw.focus = false; welcome = true; helloMax.start(); helloLeave.start(); hello.item.open = true; return }
        leaveAnim.start(); stuck.restart() }
    property bool desk: false; property bool welcome: false; property int tries: 0
    NumberAnimation { id: helloLeave; target: root; property: "leave"; from: 0; to: 1; duration: 800; easing.type: Easing.InOutCubic }
    Loader { id: deskFile; onLoaded: root.desk = true }
    Timer { interval: 200; repeat: true; running: root.boot && !root.desk; onTriggered: deskFile.source = "file:///run/hyperos/ready.qml?" + (++root.tries) }
    Timer { id: helloMin; interval: 500; running: root.welcome && root.desk && hello.item !== null && hello.item.shown; onTriggered: root.helloEnd() }
    Timer { id: helloMax; interval: 45000; onTriggered: root.helloEnd() }
    function helloEnd() { if (welcome) Qt.quit() }
    Timer { id: stuck; interval: 3500; onTriggered: { root.leaving = false; leaveBack.start(); root.busy = false; pw.forceActiveFocus() } }
    NumberAnimation { id: leaveBack; target: root; property: "leave"; to: 0; duration: 260; easing.type: Easing.OutCubic }
    readonly property real vis: intro * (1 - leave)

    property string fidState: "off"
    property string fidPrompt: ""
    property string iconMode: "idle"
    property string layout: ""
    property int fidSeq: -1
    property string fidDir: ""
    readonly property bool fidWant: fidState === "scanning" || fidState === "ok" || fidState === "fail"
    readonly property string fidText: fidState === "fail" ? tr("fail") : (fidState === "scanning" && fidPrompt === "left" ? tr("left") : (fidState === "scanning" && fidPrompt === "right" ? tr("right") : ""))
    onFidStateChanged: { if (fidState === "scanning") iconMode = "scan"; else if (fidState === "ok") { iconMode = "ok"; okLeave.restart() } else if (fidState === "fail") iconMode = "fail" }
    Timer { id: okLeave; interval: 860; onTriggered: root.unlockNow() }
    function applyBus(st, pr, lay) { fidPrompt = pr; fidState = st; if (lay !== "") layout = lay }
    Loader { source: "file:///usr/share/hyperos/lockscreen/FidBus.qml"
        onLoaded: { item.message.connect(root.applyBus); root.fidDir = item.own } }
    function fidRead() {
        try {
            var x = new XMLHttpRequest()
            x.onreadystatechange = function() {
                if (x.readyState !== 4 || !x.responseText || x.responseText.length < 3) return
                try { var j = JSON.parse(x.responseText); if (j.seq !== fidSeq) { fidSeq = j.seq; applyBus(j.state, j.prompt || "", j.layout || "") } } catch (e) { }
            }
            x.open("GET", fidDir + "/state.json"); x.send()
        } catch (e) { }
    }
    Timer { interval: 200; running: true; repeat: true
        onTriggered: if (root.fidDir !== "") root.fidRead() }

    component FaceIcon: Item {
        id: ic
        property real size: 120
        property string mode: "idle"
        property color col: "#ffffff"
        property real q: 0
        property real faceOp: 1
        property real yaw: 0
        property real lid: 0
        property real spin: -1
        property real blue: 0
        property real tickP: 0
        property real shake: 0
        width: size; height: size
        readonly property real lw: Math.max(2, size * 0.062)
        readonly property bool spinning: spin >= 0 && spin < 1 && rings.status !== ShaderEffect.Error
        property color tint: mode === "fail" ? "#ff453a" : col
        Behavior on tint { ColorAnimation { duration: 200 } }
        function mix(a, b) { return size * (a + (b - a) * q) }
        function rest() { q = 0; spin = -1; blue = 0; tickP = 0 }
        SequentialAnimation { id: lookAnim; loops: Animation.Infinite
            PauseAnimation { duration: 220 }
            NumberAnimation { target: ic; property: "lid"; to: 1; duration: 110; easing.type: Easing.InQuad }
            NumberAnimation { target: ic; property: "lid"; to: 0; duration: 170; easing.type: Easing.OutQuad }
            NumberAnimation { target: ic; property: "yaw"; to: -1; duration: 420; easing.type: Easing.InOutCubic }
            PauseAnimation { duration: 110 }
            NumberAnimation { target: ic; property: "yaw"; to: 1; duration: 560; easing.type: Easing.InOutCubic }
            PauseAnimation { duration: 110 }
            NumberAnimation { target: ic; property: "yaw"; to: 0; duration: 420; easing.type: Easing.InOutCubic } }
        SequentialAnimation { id: okAnim
            ParallelAnimation {
                NumberAnimation { target: ic; property: "faceOp"; to: 0; duration: 110 }
                NumberAnimation { target: ic; property: "q"; to: 1; duration: 130; easing.type: Easing.InOutQuad } }
            ParallelAnimation {
                NumberAnimation { target: ic; property: "spin"; from: 0; to: 1; duration: 520 }
                SequentialAnimation { NumberAnimation { target: ic; property: "blue"; to: 1; duration: 90 } PauseAnimation { duration: 320 } NumberAnimation { target: ic; property: "blue"; to: 0; duration: 110 } }
                SequentialAnimation { PauseAnimation { duration: 480 } NumberAnimation { target: ic; property: "tickP"; to: 1; duration: 190; easing.type: Easing.OutCubic } } } }
        SequentialAnimation { id: failAnim
            ParallelAnimation { NumberAnimation { target: ic; property: "yaw"; to: -1.2; duration: 90; easing.type: Easing.OutQuad } NumberAnimation { target: ic; property: "shake"; to: -0.05; duration: 90; easing.type: Easing.OutQuad } }
            ParallelAnimation { NumberAnimation { target: ic; property: "yaw"; to: 1.1; duration: 130; easing.type: Easing.InOutQuad } NumberAnimation { target: ic; property: "shake"; to: 0.045; duration: 130; easing.type: Easing.InOutQuad } }
            ParallelAnimation { NumberAnimation { target: ic; property: "yaw"; to: -0.8; duration: 125; easing.type: Easing.InOutQuad } NumberAnimation { target: ic; property: "shake"; to: -0.03; duration: 125; easing.type: Easing.InOutQuad } }
            ParallelAnimation { NumberAnimation { target: ic; property: "yaw"; to: 0; duration: 150; easing.type: Easing.InOutQuad } NumberAnimation { target: ic; property: "shake"; to: 0; duration: 150; easing.type: Easing.InOutQuad } } }
        ParallelAnimation { id: backAnim
            NumberAnimation { target: ic; property: "faceOp"; to: 1; duration: 200 }
            NumberAnimation { target: ic; property: "yaw"; to: 0; duration: 160 }
            NumberAnimation { target: ic; property: "lid"; to: 0; duration: 120 }
            NumberAnimation { target: ic; property: "shake"; to: 0; duration: 120 }
            onFinished: if (ic.mode === "scan") lookAnim.restart() }
        function play() {
            okAnim.stop(); failAnim.stop(); backAnim.stop(); lookAnim.stop()
            if (mode === "ok") okAnim.start()
            else { rest(); if (mode === "fail") { faceOp = 1; lid = 0; failAnim.start() } else backAnim.start() }
        }
        onModeChanged: play()
        Component.onCompleted: if (mode !== "idle") play()

        Item { width: ic.size; height: ic.size; x: ic.shake * ic.size
            Repeater { model: 4
                Shape { width: ic.size; height: ic.size; rotation: index * 90; visible: !ic.spinning; preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeColor: ic.tint; strokeWidth: ic.lw; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                        startX: ic.mix(0.35, 0.5); startY: ic.mix(0.09, 0.08)
                        PathLine { x: ic.mix(0.28, 0.4999); y: ic.mix(0.09, 0.08) }
                        PathCubic { control1X: ic.mix(0.16, 0.268); control1Y: ic.mix(0.09, 0.08); control2X: ic.mix(0.09, 0.08); control2Y: ic.mix(0.16, 0.268); x: ic.mix(0.09, 0.08); y: ic.mix(0.28, 0.4999) }
                        PathLine { x: ic.mix(0.09, 0.08); y: ic.mix(0.35, 0.5) } } } }
            ShaderEffect { id: rings; anchors.centerIn: parent; width: ic.size * 1.3; height: width; visible: ic.spinning || warm; opacity: ic.spinning ? 1 : 0.004
                property real t: Math.max(0, ic.spin); property bool warm: ic.mode === "scan" && !warmed; property bool warmed: false; property real shut: 0.02; property real side: width; property real rad: ic.size * 0.42; property real lw: ic.lw; property real blue: ic.blue
                Timer { running: rings.warm; interval: 500; onTriggered: rings.warmed = true }
                fragmentShader: "file:///usr/share/hyperos/lockscreen/facerings.frag.qsb" }
            Item { width: ic.size; height: ic.size; opacity: ic.faceOp; visible: opacity > 0
                Repeater { model: [0.335, 0.665]
                    Rectangle { width: ic.lw; height: ic.size * (0.137 - 0.055 * ic.lid); radius: ic.lw / 2; color: ic.tint; antialiasing: true
                        x: ic.size * (modelData + 0.055 * ic.yaw) - ic.lw / 2; y: ic.size * (0.334 + 0.030 * ic.lid) } }
                Shape { width: ic.size; height: ic.size; x: ic.size * 0.095 * ic.yaw; preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeColor: ic.tint; strokeWidth: ic.lw; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                        startX: ic.size * 0.515; startY: ic.size * 0.365; PathLine { relativeX: 0; relativeY: ic.size * 0.15 }
                        PathQuad { x: ic.size * 0.455; y: ic.size * 0.57; controlX: ic.size * 0.515; controlY: ic.size * 0.57 } } }
                Shape { width: ic.size; height: ic.size; x: ic.size * 0.04 * ic.yaw; preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeColor: ic.tint; strokeWidth: ic.lw; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                        startX: ic.size * 0.345; startY: ic.size * 0.675; PathCubic { control1X: ic.size * 0.43; control1Y: ic.size * 0.76; control2X: ic.size * 0.57; control2Y: ic.size * 0.76; x: ic.size * 0.655; y: ic.size * 0.675 } } } }
            Shape { id: tick; width: ic.size; height: ic.size; visible: ic.tickP > 0; preferredRendererType: Shape.CurveRenderer
                readonly property real a: Math.min(1, ic.tickP / 0.36)
                readonly property real b: Math.max(0.001, (ic.tickP - 0.36) / 0.64)
                ShapePath { strokeColor: ic.tint; strokeWidth: ic.lw * 1.1; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    startX: ic.size * 0.325; startY: ic.size * 0.515
                    PathLine { x: ic.size * (0.325 + 0.125 * tick.a); y: ic.size * (0.515 + 0.125 * tick.a) }
                    PathLine { x: ic.size * (0.325 + 0.125 * tick.a + 0.235 * tick.b); y: ic.size * (0.515 + 0.125 * tick.a - 0.265 * tick.b) } } }
        }
    }

    property real notBefore: 0
    property var pending: null
    Timer { id: retry; onTriggered: root.start() }
    function start() {
        var left = notBefore - Date.now()
        if (left > 0) { retry.interval = left + 60; retry.restart(); return }
        if (has("startAuthenticating")) { try { au.startAuthenticating() } catch (e) { } }
    }
    function enter() { submit("", true) }
    function submit(txt, allowEmpty) {
        if (granted) { unlockNow(); return }
        if (txt === undefined) txt = pw.text
        if (busy || (txt.length === 0 && allowEmpty !== true)) return
        if (!has("respond")) { note = tr("none"); return }
        busy = true; note = ""
        if (!ready) { note = tr("wait"); pending = txt; start(); return }
        send(txt)
    }
    function send(txt) {
        pending = null; ready = false
        try { au.respond(txt) } catch (e) { busy = false; note = tr("none") }
    }

    Connections {
        target: root.au
        ignoreUnknownSignals: true
        function onPromptForSecretChanged() { root.asked() }
        function onPromptChanged() { root.asked() }
        function onLoginFailedDelayStarted(kind, who, us) { if (kind == 0) root.notBefore = Date.now() + us / 1000 }
        function onFailed(kind) {
            if (kind != 0 || root.leaving) return
            root.ready = false
            if (!root.busy || root.pending !== null) { if (root.notBefore <= Date.now()) root.notBefore = Date.now() + 400; root.start(); return }
            root.busy = false; pw.text = ""
            if (root.noPassUi) { root.forcePass = true; root.note = root.tr("hasPw") } else { root.note = root.tr("wrong"); shake.restart() }
            pw.forceActiveFocus(); root.start()
        }
        function onSucceeded() {
            if (root.busy || root.au.hadPrompt !== false) { root.unlockNow(); return }
            root.forcePass = false; root.nopass = true; root.granted = true
        }
    }

    function asked() { ready = true; if (pending !== null) send(pending) }

    Repeater { model: 15
        Loader { source: "file:///var/lib/hyperos/lockflags/uid-" + (995 + index) + ".qml"
            onLoaded: { if (item && item.nopass === true) root.nopass = true } } }

    Loader { source: "file:///var/lib/hyperos/lockflags/people.qml"; onLoaded: if (item && item.people !== undefined) root.people = item.people }

    Rectangle { anchors.fill: parent; color: "#000000" }
    Loader { id: conf; source: "file:///usr/share/hyperos/lockscreen/LockConf.qml" }
    Loader { id: face; anchors.fill: parent; source: conf.status === Loader.Ready || conf.status === Loader.Error ? "file:///usr/share/hyperos/lockscreen/LockFace.qml" : ""
        onLoaded: { item.lang = root.lang; item.now = Qt.binding(function() { return root.now }); item.intro = Qt.binding(function() { return root.intro }); item.leave = Qt.binding(function() { return root.leave }); item.calm = Qt.binding(function() { return fidPill.here })
            if (conf.item) { item.type = conf.item.type; item.glass = conf.item.glass; item.wall = conf.item.crop !== "" ? conf.item.crop : conf.item.wall; item.front = conf.item.front; item.dy = conf.item.dy; if (item.video !== undefined && conf.item.video !== undefined) item.video = conf.item.video } if (item.still !== undefined) item.still = Qt.binding(function() { return root.idle }) } }
    Text { visible: face.status === Loader.Error; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.16; opacity: root.vis; color: "#ffffff"
        text: Qt.formatTime(root.now, "hh:mm"); font.family: "Inter"; font.weight: Font.ExtraBold; font.pixelSize: Math.round(root.height * 0.15) }

    Column {
        id: box
        anchors.horizontalCenter: parent.horizontalCenter
        scale: root.k; transformOrigin: Item.Top
        y: Math.min(Math.round(parent.height * 0.62), parent.height - (128 + height) * root.k) + 34 * (1 - root.intro) + 24 * root.leave
        spacing: 18; opacity: root.vis
        Column { anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
            Loader { anchors.horizontalCenter: parent.horizontalCenter; width: 104; height: 104; source: "file:///usr/share/hyperos/lockscreen/Avatar.qml"
                onLoaded: { var p = ""; try { p = String(kscreenlocker_userImage) } catch (e) { } item.src = p } }
            Text { anchors.horizontalCenter: parent.horizontalCenter; visible: root.userLabel.length > 0; text: root.userLabel; color: "#ffffff"; font.family: "Inter"; font.pixelSize: 20; font.weight: Font.DemiBold }
        }
        Rectangle {
            id: field
            visible: !root.noPassUi
            anchors.horizontalCenter: parent.horizontalCenter; width: 300; height: 44; radius: 22
            color: "#40ffffff"; border.width: 1; border.color: pw.activeFocus ? "#b3ffffff" : "#59ffffff"
            SequentialAnimation on x { id: shake; running: false; loops: 1
                NumberAnimation { to: -14; duration: 50 } NumberAnimation { to: 14; duration: 80 } NumberAnimation { to: -10; duration: 70 } NumberAnimation { to: 0; duration: 50 } }
            TextInput {
                id: pw
                anchors.fill: parent; anchors.leftMargin: 20; anchors.rightMargin: 84
                verticalAlignment: TextInput.AlignVCenter; echoMode: eyeOn ? TextInput.Normal : TextInput.Password; passwordCharacter: "•"
                color: "#ffffff"; selectionColor: "#0a84ff"; font.family: "Inter"; font.pixelSize: 17; clip: true; enabled: !root.busy
                property bool eyeOn: false
                onTextChanged: root.poke(); Keys.onReturnPressed: root.submit(); Keys.onEnterPressed: root.submit()
                Keys.onPressed: (e) => { if (e.key === Qt.Key_CapsLock) { root.caps = !root.caps; return }
                    if (e.text.length === 1 && e.text.toLowerCase() !== e.text.toUpperCase()) { var up = e.text === e.text.toUpperCase(), sh = (e.modifiers & Qt.ShiftModifier) !== 0; root.caps = up !== sh } }
                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: pw.text.length === 0; text: root.tr("enter")
                    color: "#a6ffffff"; font.family: "Inter"; font.pixelSize: 17 }
            }
            Rectangle { anchors.right: parent.right; anchors.rightMargin: 44; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 16; color: pw.eyeOn ? "#59ffffff" : "#22ffffff"
                Image { anchors.centerIn: parent; width: 19; height: 19; sourceSize: Qt.size(38, 38); source: pw.eyeOn ? "icons/eye.svg" : "icons/eyeoff.svg" }
                MouseArea { anchors.fill: parent; onClicked: { pw.eyeOn = !pw.eyeOn; pw.forceActiveFocus() } } }
            Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                width: 32; height: 32; radius: 16; color: pw.text.length > 0 ? "#ffffffff" : "#33ffffff"
                Image { anchors.centerIn: parent; width: 19; height: 19; sourceSize: Qt.size(38, 38); opacity: pw.text.length > 0 ? 1 : 0.7; source: pw.text.length > 0 ? "icons/go-dark.svg" : "icons/go.svg" }
                MouseArea { anchors.fill: parent; onClicked: root.submit() } }
        }
        Rectangle {
            id: loginBtn
            visible: root.noPassUi
            anchors.horizontalCenter: parent.horizontalCenter; width: 54; height: 54; radius: 27
            color: loginMa.pressed ? "#80ffffff" : "#4dffffff"; border.width: 1; border.color: activeFocus ? "#ffffffff" : "#80ffffff"
            scale: loginMa.pressed ? 0.92 : 1; Behavior on scale { NumberAnimation { duration: 90 } }
            focus: root.noPassUi; activeFocusOnTab: true
            Keys.onReturnPressed: root.enter(); Keys.onEnterPressed: root.enter(); Keys.onSpacePressed: root.enter()
            opacity: root.busy ? 0.5 : 1
            Image { anchors.centerIn: parent; width: 26; height: 26; sourceSize: Qt.size(52, 52); source: "icons/go.svg" }
            MouseArea { id: loginMa; anchors.fill: parent; enabled: !root.busy; onClicked: root.enter() }
            Component.onCompleted: if (root.noPassUi) forceActiveFocus()
        }
        Row { anchors.horizontalCenter: parent.horizontalCenter; visible: root.caps && !root.noPassUi; spacing: 7
            Image { width: 16; height: 16; sourceSize: Qt.size(32, 32); anchors.verticalCenter: parent.verticalCenter; source: "icons/caps.svg" }
            Text { text: root.tr("caps"); color: "#ffd60a"; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold } }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.note; color: "#ffffff"; opacity: 0.85; font.family: "Inter"; font.pixelSize: 14
            visible: root.note.length > 0 }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.tr("locked"); color: "#ffffff"; opacity: 0.55; font.family: "Inter"; font.pixelSize: 13; visible: root.note.length === 0 && root.userLabel.length === 0 }
    }

    Rectangle {
        visible: root.canSwitch; opacity: root.vis
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 36 * root.k; scale: root.k; transformOrigin: Item.Bottom
        height: 36; width: swTxt.implicitWidth + 40; radius: 18
        color: swMa.pressed ? "#66ffffff" : "#40ffffff"; border.width: 1; border.color: "#59ffffff"
        Text { id: swTxt; anchors.centerIn: parent; text: root.tr("sw"); color: "#ffffff"; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold }
        MouseArea { id: swMa; anchors.fill: parent; onClicked: root.switchUser() }
    }

    property bool boot: false
    Loader { source: "file:///run/hyperos/start.qml"; onLoaded: root.boot = true }
    Loader { active: root.boot && !root.canSwitch; source: "file:///usr/share/hyperos/lockscreen/BootPower.qml"; opacity: root.vis
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 40 * root.k; scale: root.k; transformOrigin: Item.Bottom
        onLoaded: { item.lang = root.lang; item.sm = Qt.binding(function() { return root.sm }) } }

    Loader { id: hello; z: 100; anchors.fill: parent; active: root.boot; source: "file:///usr/share/hyperos/lockscreen/Welcome.qml"
        onLoaded: { item.lang = root.lang; item.on = Qt.binding(function() { return root.welcome }); item.wall = Qt.binding(function() { return face.item && face.item.wall ? face.item.wall : "" }) } }

    Rectangle {
        visible: lay.text !== ""; opacity: root.vis
        anchors.right: parent.right; anchors.rightMargin: 22 * root.k; y: 14 * root.k; scale: root.k; transformOrigin: Item.TopRight
        height: 30; width: lay.implicitWidth + 28; radius: 15
        color: "#40ffffff"; border.width: 1; border.color: "#59ffffff"
        Text { id: lay; anchors.centerIn: parent; text: root.kbdName || root.layout; color: "#ffffff"; font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: 14 }
        MouseArea { anchors.fill: parent; enabled: root.kbd !== null; onClicked: { try { root.kbd.keyboardLayout.switchToNextLayout() } catch (e) {} pw.forceActiveFocus() } }
    }

    Rectangle {
        id: fidPill
        z: 50; scale: root.k; transformOrigin: Item.Top; color: "#000000"; border.width: 1; border.color: "#2effffff"
        property bool big: false; readonly property bool here: root.fidWant && !root.leaving
        readonly property bool wide: root.fidText !== ""; property real side: wide ? 1 : 0; Behavior on side { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        width: big ? (wide ? 330 : 104) : 118; height: big ? (wide ? 84 : 104) : 34; radius: big ? (wide ? 42 : 32) : 17
        x: Math.round((root.width - width) / 2); y: here ? 14 : -210
        Behavior on y { NumberAnimation { duration: fidPill.here ? 360 : 300; easing.type: fidPill.here ? Easing.OutCubic : Easing.InCubic } }
        Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
        Behavior on height { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
        Behavior on radius { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
        onHereChanged: { if (here) grow.restart(); else { grow.stop(); big = false } }
        Timer { id: grow; interval: 190; onTriggered: fidPill.big = true }
        Item { id: fidFace; width: 96; height: 96; anchors.verticalCenter: parent.verticalCenter; x: (parent.width - width) / 2 * (1 - fidPill.side) + 2 * fidPill.side; opacity: fidPill.big ? 1 : 0; scale: fidPill.big ? (fidPill.wide ? 0.66 : 0.86) : 0.4
            Behavior on opacity { NumberAnimation { duration: 200 } } Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
            FaceIcon { anchors.centerIn: parent; size: 84; mode: root.iconMode } }
        Item { anchors.fill: parent; anchors.rightMargin: 14; clip: true
        Text { visible: opacity > 0; opacity: root.fidText !== "" && fidPill.big ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } }
            x: 92 + 60 * (1 - fidPill.side); anchors.verticalCenter: parent.verticalCenter; width: 218
            text: root.fidText; color: root.fidState === "fail" ? "#ff6961" : "#ffffff"; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: 16 } }
    }
    onNoPassUiChanged: { if (noPassUi) loginBtn.forceActiveFocus(); else pw.forceActiveFocus() }
    MouseArea { anchors.fill: parent; z: -1; onClicked: { if (root.noPassUi) loginBtn.forceActiveFocus(); else pw.forceActiveFocus() } }
}
