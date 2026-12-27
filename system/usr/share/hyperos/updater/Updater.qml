import QtQuick
import QtQuick.Window

Window {
    id: win
    visible: true; visibility: Window.FullScreen; title: "HyperOS"; color: "#1b0a33"
    property int pick: 0
    readonly property var sys: backend.systems.length > pick ? backend.systems[pick] : null
    readonly property string lang: { var l = sys ? sys.lang : Qt.locale().name.substring(0, 2); return tx[l] ? l : "en" }
    readonly property var tx: ({
        ru: { search: "Ищу HyperOS на дисках…", title: "Обновить HyperOS", sub: "Файлы, программы, пароли и настройки останутся на месте.", go: "Обновить", none: "HyperOS не найдена", noneSub: "На дисках этого компьютера нет установленной HyperOS. Её можно поставить: пункт Installer в меню загрузки.", again: "Искать ещё раз", work: "Обновляю", keep: "Не выключайте компьютер и не вынимайте флешку.", done: "Готово", doneSub: "HyperOS обновлена. Выньте флешку, когда экран погаснет.", reboot: "Перезагрузить", error: "Не получилось обновить", errorSub: "Ваши файлы на месте. Можно попробовать ещё раз.", desk: "Рабочий стол", users: "Пользователи",
            steps: { PREPARE: "Проверяю диск", COPY: "Копирую новую версию", SYSTEM: "Настраиваю систему", BOOT: "Готовлю загрузку", FINISH: "Заканчиваю" } },
        uk: { search: "Шукаю HyperOS на дисках…", title: "Оновити HyperOS", sub: "Файли, програми, паролі та налаштування залишаться на місці.", go: "Оновити", none: "HyperOS не знайдено", noneSub: "На дисках цього компʼютера немає встановленої HyperOS. Її можна встановити: пункт Installer у меню завантаження.", again: "Шукати ще раз", work: "Оновлюю", keep: "Не вимикайте компʼютер і не виймайте флешку.", done: "Готово", doneSub: "HyperOS оновлено. Вийміть флешку, коли екран згасне.", reboot: "Перезавантажити", error: "Не вдалося оновити", errorSub: "Ваші файли на місці. Можна спробувати ще раз.", desk: "Стільниця", users: "Користувачі",
            steps: { PREPARE: "Перевіряю диск", COPY: "Копіюю нову версію", SYSTEM: "Налаштовую систему", BOOT: "Готую завантаження", FINISH: "Завершую" } },
        kk: { search: "Дискілерден HyperOS іздеп жатырмын…", title: "HyperOS жаңарту", sub: "Файлдар, бағдарламалар, құпиясөздер және баптаулар орнында қалады.", go: "Жаңарту", none: "HyperOS табылмады", noneSub: "Бұл компьютердің дискілерінде HyperOS орнатылмаған. Оны орнатуға болады: жүктеу мәзіріндегі Installer.", again: "Қайта іздеу", work: "Жаңартып жатырмын", keep: "Компьютерді өшірмеңіз және флешканы суырмаңыз.", done: "Дайын", doneSub: "HyperOS жаңартылды. Экран өшкенде флешканы суырыңыз.", reboot: "Қайта қосу", error: "Жаңарту мүмкін болмады", errorSub: "Файлдарыңыз орнында. Қайта көруге болады.", desk: "Жұмыс үстелі", users: "Пайдаланушылар",
            steps: { PREPARE: "Дискіні тексеріп жатырмын", COPY: "Жаңа нұсқаны көшіріп жатырмын", SYSTEM: "Жүйені баптап жатырмын", BOOT: "Жүктеуді дайындап жатырмын", FINISH: "Аяқтап жатырмын" } },
        en: { search: "Looking for HyperOS on your disks…", title: "Update HyperOS", sub: "Your files, apps, passwords and settings stay in place.", go: "Update", none: "HyperOS was not found", noneSub: "There is no HyperOS on the disks of this computer. You can install it: choose Installer in the boot menu.", again: "Search again", work: "Updating", keep: "Do not turn off the computer or remove the USB stick.", done: "Done", doneSub: "HyperOS is up to date. Remove the USB stick when the screen goes dark.", reboot: "Restart", error: "The update did not work", errorSub: "Your files are safe. You can try again.", desk: "Desktop", users: "Users",
            steps: { PREPARE: "Checking the disk", COPY: "Copying the new version", SYSTEM: "Setting up the system", BOOT: "Preparing startup", FINISH: "Finishing" } } })
    function t(k) { return tx[lang][k] }
    readonly property string st: backend.state
    function go() { if (st === "ready" && sys) backend.start(sys.dev); else if (st === "none" || st === "error") backend.search(); else if (st === "done") backend.leave(true) }
    Shortcut { sequences: ["Return", "Enter"]; onActivated: win.go() }
    Shortcut { sequence: "Down"; onActivated: win.pick = Math.min(backend.systems.length - 1, win.pick + 1) }
    Shortcut { sequence: "Up"; onActivated: win.pick = Math.max(0, win.pick - 1) }
    Shortcut { sequence: "Escape"; onActivated: backend.leave(false) }

    Image { anchors.fill: parent; source: "file:///usr/share/wallpapers/HyperWave-Ember/contents/images/3840x2160.jpg"; sourceSize: Qt.size(Screen.width, 0); fillMode: Image.PreserveAspectCrop }
    Rectangle { anchors.fill: parent; color: "#59120322" }
    Rectangle { id: card; anchors.centerIn: parent; width: Math.min(win.width - 48, 620); height: col.height + 88; radius: 40; color: "#f2f7f7fa"; border.width: 1; border.color: "#b3ffffff"
        Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Column { id: col; x: 48; y: 44; width: parent.width - 96; spacing: 16
            Image { source: logoPath; width: 92; height: 92; sourceSize: Qt.size(184, 184); anchors.horizontalCenter: parent.horizontalCenter; smooth: true }
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: "#1d1d1f"; font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: 34
                text: win.t({search: "search", ready: "title", none: "none", work: "work", done: "done", error: "error"}[win.st]) }
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: "#4a4a50"; font.family: "Inter"; font.pixelSize: 17; visible: text !== ""
                text: win.st === "ready" ? win.t("sub") : win.st === "none" ? win.t("noneSub") : win.st === "work" ? win.t("keep") : win.st === "done" ? win.t("doneSub") : win.st === "error" ? (backend.text !== "" ? backend.text + "\n" : "") + win.t("errorSub") : "" }
            Repeater { model: win.st === "ready" ? backend.systems : []
                Rectangle { required property var modelData; required property int index
                    width: col.width; height: 76; radius: 20; color: "#ffffff"; border.width: backend.systems.length > 1 && win.pick === index ? 3 : 1; border.color: border.width > 1 ? "#ff6a2b" : "#1f000000"
                    Column { x: 20; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40; spacing: 3
                        Text { text: modelData.name; color: "#1d1d1f"; font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: 17; elide: Text.ElideRight; width: parent.width }
                        Text { text: (modelData.disk ? modelData.disk + ", " : "") + modelData.dev + (modelData.users.length ? "  ·  " + win.t("users") + ": " + modelData.users.join(", ") : ""); color: "#63636b"; font.family: "Inter"; font.pixelSize: 14; elide: Text.ElideRight; width: parent.width } }
                    MouseArea { anchors.fill: parent; onClicked: win.pick = index } } }
            Column { visible: win.st === "work"; width: parent.width; spacing: 12
                Rectangle { width: parent.width; height: 10; radius: 5; color: "#1a000000"
                    Rectangle { width: Math.max(10, parent.width * backend.pct / 100); height: 10; radius: 5; color: "#ff6a2b"; Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } } } }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: (win.tx[win.lang].steps[backend.text] || "") + "  ·  " + backend.pct + " %"; color: "#4a4a50"; font.family: "Inter"; font.pixelSize: 15 } }
            Item { width: 1; height: 2 }
            Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 12
                Btn { visible: win.st === "ready" || win.st === "none" || win.st === "error"; label: win.t("desk"); onHit: backend.leave(false) }
                Btn { visible: win.st === "none" || win.st === "error"; main: true; label: win.t("again"); onHit: backend.search() }
                Btn { visible: win.st === "ready"; main: true; label: win.t("go"); onHit: if (win.sys) backend.start(win.sys.dev) }
                Btn { visible: win.st === "done"; main: true; label: win.t("reboot"); onHit: backend.leave(true) } } } }
    component Btn: Rectangle { property string label; property bool main: false; signal hit()
        width: tl.implicitWidth + 56; height: 48; radius: 24; color: main ? (ma.pressed ? "#e2551a" : "#ff6a2b") : (ma.pressed ? "#26000000" : "#14000000"); scale: ma.pressed ? 0.97 : 1; Behavior on scale { NumberAnimation { duration: 90 } }
        Text { id: tl; anchors.centerIn: parent; text: label; color: main ? "#ffffff" : "#1d1d1f"; font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: 17 }
        MouseArea { id: ma; anchors.fill: parent; onClicked: parent.hit() } }
}