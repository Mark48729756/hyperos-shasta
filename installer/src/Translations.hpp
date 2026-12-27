#pragma once
#include <QHash>
#include <QObject>
#include <QString>
#include <array>

// Таблица переводов: Қазақша (kk), Русский (ru), English (en). Переключение языка мгновенное: setLang() испускает changed().
namespace Tr {

class Notifier : public QObject {
    Q_OBJECT
signals:
    void changed();
};

inline Notifier &notifier() { static Notifier n; return n; }

struct Entry { const char *key; const char *kk; const char *ru; const char *en; };

inline const Entry *entries(int &count)
{
    static const Entry table[] = {
        // ---------------- общие кнопки
        {"btn.back", "Артқа", "Назад", "Back"},
        {"btn.next", "Әрі қарай", "Далее", "Next"},
        {"btn.install", "Орнату", "Установить", "Install"},
        {"btn.cancel", "Бас тарту", "Отмена", "Cancel"},
        {"btn.continue", "Жалғастыру", "Продолжить", "Continue"},
        {"btn.refresh", "Жаңарту", "Обновить список", "Refresh"},
        {"btn.live", "Live-жұмыс үстеліне шығу", "Live-рабочий стол", "Live desktop"},
        {"btn.reboot", "Қайта жүктеу", "Перезагрузка", "Restart"},
        {"btn.poweroff", "Өшіру", "Выключение", "Shut down"},
        {"yes", "Иә", "Да", "Yes"},
        {"no", "Жоқ", "Нет", "No"},

        // ---------------- заголовки экранов
        {"t.lang", "Тіл, аймақ және пернетақта", "Язык, регион и клавиатура", "Language, region and keyboard"},
        {"s.lang", "Орнатқыш тілін, уақыт белдеуін және пернетақта қалпын таңдаңыз.", "Выберите язык интерфейса, часовой пояс и раскладку клавиатуры.", "Choose the interface language, time zone and keyboard layout."},
        {"t.mode", "Орнату тәсілі", "Способ установки", "Installation type"},
        {"s.mode", "HyperOS Shasta жүйесін қалай орнатқыңыз келетінін таңдаңыз.", "Выберите, как установить HyperOS Shasta.", "Choose how to install HyperOS Shasta."},
        {"t.disk", "Орнату дискісін таңдаңыз", "Выбор накопителя", "Select a drive"},
        {"s.disk", "Таңдалған дискідегі барлық деректер өшіріледі.", "Все данные на выбранном диске будут удалены.", "All data on the selected drive will be erased."},
        {"t.parts", "Бөлімдерді басқару", "Менеджер разделов", "Partition manager"},
        {"s.parts", "Түбір бөлімін (/) тағайындаңыз; UEFI режимінде /boot/efi бөлімі де қажет.", "Назначьте корневой раздел (/); в режиме UEFI нужен ещё раздел /boot/efi.", "Assign the root partition (/); in UEFI mode a /boot/efi partition is required too."},
        {"t.account", "Есептік жазба және жүйе параметрлері", "Учётная запись и параметры системы", "Account and system settings"},
        {"s.account", "Компьютер атын, пайдаланушы мен құпиясөзді көрсетіңіз.", "Укажите имя компьютера, пользователя и пароль.", "Enter the computer name, user name and password."},
        {"t.confirm", "Растау", "Подтверждение", "Confirmation"},
        {"s.confirm", "Орнатуды бастамас бұрын параметрлерді тексеріңіз.", "Проверьте параметры перед началом установки.", "Review the settings before starting the installation."},
        {"t.progress", "Орнату жүріп жатыр", "Идёт установка", "Installing"},
        {"s.progress", "Компьютерді өшірмеңіз және орнату флешкасын шығармаңыз.", "Не выключайте компьютер и не вынимайте установочную флешку.", "Do not turn off the computer or remove the installation drive."},
        {"t.finish", "Орнату аяқталды", "Завершение", "Finished"},
        {"s.finish", "", "", ""},

        // ---------------- экран 1
        {"lang.ui", "Интерфейс тілі", "Язык интерфейса", "Interface language"},
        {"lang.tz", "Аймақ / уақыт белдеуі", "Регион / часовой пояс", "Region / time zone"},
        {"lang.kbd", "Пернетақта қалпы", "Раскладка клавиатуры", "Keyboard layout"},
        {"lang.test", "Пернетақтаны тексеру", "Проверка ввода", "Test your keyboard"},
        {"lang.testph", "Мұнда теріп көріңіз (қалыпты ауыстыру: Alt+Shift)", "Напечатайте здесь (переключение раскладки: Alt+Shift)", "Type here (switch layout: Alt+Shift)"},
        {"kbd.uskzru", "Ағылшын / Қазақ / Орыс (us,kz,ru)", "Английская / Казахская / Русская (us,kz,ru)", "English / Kazakh / Russian (us,kz,ru)"},
        {"kbd.usru", "Ағылшын / Орыс (us,ru)", "Английская / Русская (us,ru)", "English / Russian (us,ru)"},
        {"kbd.us", "Тек ағылшын (us)", "Только английская (us)", "English only (us)"},

        // ---------------- экран 2
        {"mode.auto", "Автоматты орнату", "Автоматическая установка", "Automatic installation"},
        {"mode.autoDesc", "Таңдалған дискіні HyperOS Shasta үшін толық бөледі. Ең қарапайым және жылдам тәсіл.", "Полная разметка выбранного диска под HyperOS Shasta. Самый простой и быстрый способ.", "Partitions the selected drive completely for HyperOS Shasta. The simplest and fastest way."},
        {"mode.rec", "Ұсынылады", "Рекомендуется", "Recommended"},
        {"mode.custom", "Таңдау бойынша орнату", "Выборочная установка", "Custom installation"},
        {"mode.customDesc", "Windows сияқты бөлімдерді қолмен таңдап, құрып, форматтайсыз.", "Ручной выбор и настройка разделов, как в установщике Windows.", "Choose, create and format partitions by hand, like in the Windows installer."},

        // ---------------- экран 3А
        {"disk.none", "Орнатуға жарамды диск табылмады. Басқа диск жалғап, тізімді жаңартыңыз.", "Подходящих накопителей не найдено. Подключите диск и обновите список.", "No suitable drives found. Connect a drive and refresh the list."},
        {"disk.unknown", "Белгісіз модель", "Неизвестная модель", "Unknown model"},
        {"disk.noTable", "кесте жоқ", "нет таблицы", "no table"},
        {"disk.table", "Бөлім кестесі", "Таблица разделов", "Partition table"},
        {"disk.parts", "Бөлімдер", "Разделов", "Partitions"},

        // ---------------- экран 3Б
        {"col.device", "Құрылғы", "Устройство", "Device"},
        {"col.label", "Белгі", "Метка", "Label"},
        {"col.fs", "Файл жүйесі", "Файловая система", "File system"},
        {"col.size", "Өлшемі", "Размер", "Size"},
        {"col.mount", "Тіркеу нүктесі", "Точка монтирования", "Mount point"},
        {"col.format", "Форматтау", "Форматировать", "Format"},
        {"pm.delete", "Бөлімді жою", "Удалить раздел", "Delete partition"},
        {"pm.create", "Бөлім құру", "Создать раздел", "Create partition"},
        {"pm.format", "Форматтау", "Форматировать", "Format"},
        {"pm.setRoot", "Түбір ретінде (/)", "Назначить корень /", "Set as root /"},
        {"pm.setEfi", "/boot/efi ретінде", "Назначить /boot/efi", "Set as /boot/efi"},
        {"pm.free", "Бос орын", "Свободное место", "Free space"},
        {"pm.sizeMb", "Өлшемі (МБ)", "Размер (МБ)", "Size (MB)"},
        {"pm.type", "Түрі", "Тип", "Type"},
        {"pm.deleteAsk", "<b>%1</b> бөлімі жойылады, ондағы деректер қалпына келтірілмейді.", "Раздел <b>%1</b> будет удалён, данные на нём восстановить будет нельзя.", "Partition <b>%1</b> will be deleted. Its data cannot be recovered."},
        {"pm.formatAsk", "Бөлімдегі барлық деректер жойылады. Файл жүйесін таңдаңыз:", "Все данные в разделе будут уничтожены. Выберите файловую систему:", "All data on the partition will be destroyed. Choose a file system:"},
        {"pm.failed", "Операция орындалмады:", "Операция не удалась:", "Operation failed:"},

        // ---------------- проверки
        {"v.noDisk", "Дискіні таңдаңыз.", "Выберите диск.", "Select a drive."},
        {"v.diskSmall", "Диск тым кішкентай: кемінде 28 ГБ қажет.", "Диск слишком мал: нужно не менее 28 ГБ.", "The drive is too small: at least 28 GB is required."},
        {"v.noRoot", "Түбір бөлімі (/) тағайындалмаған.", "Не назначен корневой раздел (/).", "The root partition (/) is not assigned."},
        {"v.rootSmall", "Түбір бөлімі 28 ГБ-тан кіші.", "Корневой раздел меньше 28 ГБ.", "The root partition is smaller than 28 GB."},
        {"v.noEfi", "UEFI режимінде /boot/efi (FAT32) бөлімі қажет.", "В режиме UEFI нужен раздел /boot/efi (FAT32).", "UEFI mode requires a /boot/efi (FAT32) partition."},
        {"v.same", "/ және /boot/efi әртүрлі бөлімдер болуы керек.", "/ и /boot/efi должны быть разными разделами.", "/ and /boot/efi must be different partitions."},
        {"v.efiFs", "EFI бөлімі FAT32 болуы керек: форматтауды қосыңыз.", "Раздел EFI должен быть FAT32: включите форматирование.", "The EFI partition must be FAT32: enable formatting."},
        {"v.efiSmall", "EFI бөлімі кемінде 50 МБ болуы керек.", "Раздел EFI должен быть не менее 50 МБ.", "The EFI partition must be at least 50 MB."},
        {"v.noBiosGrub", "GPT дискіде bios_grub (1 МБ) бөлімі жоқ: оны құрыңыз.", "На GPT-диске нет раздела bios_grub (1 МБ): создайте его.", "The GPT drive has no bios_grub (1 MB) partition: create one."},
        {"v.selectPart", "Алдымен бөлімді таңдаңыз.", "Сначала выберите раздел.", "Select a partition first."},
        {"v.selectDisk", "Диск немесе бос орын жолын таңдаңыз.", "Выберите диск или строку свободного места.", "Select a drive or a free space row."},
        {"v.host", "Компьютер аты: латын әріптері, сандар және дефис.", "Имя компьютера: латиница, цифры и дефис.", "Computer name: Latin letters, digits and hyphens."},
        {"v.user", "Логин: кіші латын әріптері, сандар, _ және -, әріптен бастап.", "Логин: строчные латинские буквы, цифры, _ и -, начиная с буквы.", "User name: lowercase Latin letters, digits, _ and -, starting with a letter."},
        {"v.passEmpty", "Құпиясөзді енгізіңіз немесе кіруді құпиясөзсіз қосыңыз.", "Введите пароль или включите вход без пароля.", "Enter a password or enable passwordless login."},
        {"v.passMatch", "Құпиясөздер сәйкес келмейді.", "Пароли не совпадают.", "Passwords do not match."},

        // ---------------- экран 4
        {"acc.full", "Толық аты (көрсетілетін ат)", "Полное имя (отображается на экране входа)", "Full name (shown on the login screen)"},
        {"acc.fullph", "мысалы: Айдос Нұрлан", "например: Алексей Иванов", "for example: Alex Smith"},
        {"acc.host", "Компьютер аты", "Имя компьютера", "Computer name"},
        {"acc.user", "Пайдаланушы аты (логин)", "Имя пользователя (логин)", "User name (login)"},
        {"acc.userph", "мысалы: aidos", "например: aidos", "for example: alex"},
        {"acc.pass", "Құпиясөз", "Пароль", "Password"},
        {"acc.pass2", "Құпиясөзді растау", "Подтверждение пароля", "Confirm password"},
        {"acc.nopass", "Құпиясөзсіз кіру (тек «Кіру» батырмасы)", "Входить без пароля (просто кнопка «Войти»)", "Log in without a password (just a “Sign in” button)"},
        {"acc.swap", "Своп-файл жасау және ZRAM жадты сығуды қосу", "Создать файл подкачки (Swap) и включить сжатие памяти ZRAM", "Create a swap file and enable ZRAM memory compression"},

        // ---------------- экран 5
        {"sum.boot", "Жүктеу режимі", "Режим загрузки", "Boot mode"},
        {"sum.target", "Мақсатты диск", "Целевой диск", "Target drive"},
        {"sum.wholeDisk", "толық өшіріледі", "будет полностью очищен", "will be fully erased"},
        {"sum.root", "Түбір бөлімі (/)", "Корневой раздел (/)", "Root partition (/)"},
        {"sum.efi", "EFI бөлімі (/boot/efi)", "Раздел EFI (/boot/efi)", "EFI partition (/boot/efi)"},
        {"sum.formatted", "форматталады", "будет отформатирован", "will be formatted"},
        {"sum.user", "Пайдаланушы", "Пользователь", "User"},
        {"sum.autologin", "құпиясөзсіз кіру", "вход без пароля", "passwordless sign-in"},
        {"sum.region", "Тіл және аймақ", "Язык и регион", "Language and region"},
        {"sum.swap", "Своп және ZRAM", "Swap и ZRAM", "Swap and ZRAM"},
        {"warn.format", "Назар аударыңыз: орнату кезінде таңдалған диск/бөлімдегі деректер жойылады.", "Внимание: при установке данные на выбранном диске или разделах будут уничтожены.", "Warning: installation will destroy the data on the selected drive or partitions."},
        {"warn.title", "Деректер жойылады", "Данные будут удалены", "Data will be erased"},
        {"warn.dlgAuto", "<b>%1</b> дискісі толық өшіріліп, қайта бөлінеді. Бұл әрекетті болдырмау мүмкін емес. Жалғастырасыз ба?", "Диск <b>%1</b> будет полностью очищен и разбит заново. Это действие необратимо. Продолжить?", "Drive <b>%1</b> will be completely erased and repartitioned. This cannot be undone. Continue?"},
        {"warn.dlgCustom", "<b>%1</b> бөлімі (және таңдалған болса EFI бөлімі) форматталады. Бұл әрекетті болдырмау мүмкін емес. Жалғастырасыз ба?", "Раздел <b>%1</b> (и раздел EFI, если выбрано форматирование) будет отформатирован. Это действие необратимо. Продолжить?", "Partition <b>%1</b> (and the EFI partition if formatting is selected) will be formatted. This cannot be undone. Continue?"},
        {"log.show", "Толық журналды көрсету", "Показать подробный журнал", "Show detailed log"},
        {"log.hide", "Журналды жасыру", "Скрыть журнал", "Hide log"},
        {"err.start", "Орнату скрипті іске қосылмады.", "Не удалось запустить скрипт установки.", "The installation script could not be started."},

        // ---------------- этапы
        {"st.PREPARE", "Дайындық", "Подготовка", "Preparing"},
        {"st.PARTITION", "Дискіні бөлу", "Разметка диска", "Partitioning the drive"},
        {"st.FORMAT", "Форматтау", "Форматирование", "Formatting"},
        {"st.MOUNT", "Бөлімдерді тіркеу", "Монтирование разделов", "Mounting partitions"},
        {"st.COPYING", "Жүйені көшіру", "Копирование системы", "Copying the system"},
        {"st.FSTAB", "fstab және своп жасау", "Создание fstab и подкачки", "Creating fstab and swap"},
        {"st.CHROOT", "Жүйені баптау", "Настройка системы", "Configuring the system"},
        {"st.INITRAMFS", "Ядро бейнесін құрастыру", "Сборка образа ядра", "Building the kernel image"},
        {"st.BOOTLOADER", "GRUB жүктеушісін орнату", "Установка загрузчика GRUB", "Installing the GRUB bootloader"},
        {"st.CLEANUP", "Аяқтау", "Завершение", "Finishing up"},
        {"st.DONE", "Дайын", "Готово", "Done"},

        // ---------------- экран 6
        {"fin.okTitle", "HyperOS Shasta орнатылды!", "HyperOS Shasta установлена!", "HyperOS Shasta is installed!"},
        {"fin.okText", "Орнату флешкасын шығарып, компьютерді қайта жүктеңіз.", "Выньте установочную флешку и перезагрузите компьютер.", "Remove the installation drive and restart your computer."},
        {"fin.errTitle", "Орнату кезінде қате болды", "Установка не удалась", "Installation failed"},
        {"fin.errText", "Орнату аяқталмады. Төмендегі журналдың соңғы жолдарын қараңыз.", "Установка не завершена. Ниже последние строки журнала.", "The installation did not finish. The last log lines are shown below."},
        {"fin.reboot", "Қазір қайта жүктеу", "Перезагрузить сейчас", "Restart now"},
        {"fin.off", "Компьютерді өшіру", "Выключить ПК", "Shut down"},
        {"fin.retry", "Қайталау", "Повторить", "Try again"},

        // ---------------- питание
        {"pw.rebootAsk", "Компьютер қайта жүктеледі. Жалғастырасыз ба?", "Компьютер будет перезагружен. Продолжить?", "The computer will restart. Continue?"},
        {"pw.offAsk", "Компьютер өшіріледі. Жалғастырасыз ба?", "Компьютер будет выключен. Продолжить?", "The computer will shut down. Continue?"},
        {"pw.liveAsk", "Орнатқыш жабылып, Live-жұмыс үстелі ашылады. Жалғастырасыз ба?", "Установщик закроется, и откроется Live-рабочий стол. Продолжить?", "The installer will close and the Live desktop will open. Continue?"},
    };
    count = int(sizeof(table) / sizeof(table[0]));
    return table;
}

inline int &langIndex() { static int idx = 1; return idx; }   // 0 kk, 1 ru, 2 en

inline void setLang(const QString &code)
{
    const int idx = code == QLatin1String("kk") ? 0 : code == QLatin1String("en") ? 2 : 1;
    langIndex() = idx;
    emit notifier().changed();
}

inline QString t(const QString &key)
{
    static QHash<QString, std::array<QString, 3>> map;
    if (map.isEmpty()) {
        int n = 0;
        const Entry *e = entries(n);
        for (int i = 0; i < n; ++i)
            map.insert(QString::fromUtf8(e[i].key), {QString::fromUtf8(e[i].kk), QString::fromUtf8(e[i].ru), QString::fromUtf8(e[i].en)});
    }
    const auto it = map.constFind(key);
    return it == map.constEnd() ? key : it->at(size_t(langIndex()));
}

} // namespace Tr
