// English lives in index.html; the other languages replace it by key.

const ru = {
  back: "На главную", navInstall: "Установка", navQuestions: "Вопросы", navSource: "Исходный код",
  heroText: "Бесплатная система для вашего компьютера. Красивая, спокойная и говорит на вашем языке.",
  download: "Скачать", soon: "Скачивание скоро откроется", how: "Как установить",
  betaText: "Это первая открытая бета. Она годится на каждый день, но ошибки возможны: не ставьте её на компьютер, где лежит единственная копия важных файлов.",
  installTitle: "Установка за четыре шага",
  step1: "Скачайте образ", step1Text: "Файл ISO, около 5,2 ГБ.",
  step2: "Запишите на флешку", step2Text: "От 8 ГБ, программой Rufus или balenaEtcher. Всё, что на ней было, сотрётся.",
  step3: "Включите компьютер с неё", step3Text: "Можно сначала попробовать систему, ничего не устанавливая.",
  step4: "Нажмите «Установить»", step4Text: "Выберите имя и диск. Выбранный диск очищается полностью, важное сохраните заранее.",
  cpu: "Процессор", cpuText: "64-разрядный Intel или AMD", memory: "Память", memoryText: "от 4 ГБ, удобнее с 8 ГБ",
  disk: "Диск", diskText: "от 25 ГБ", cameraText: "веб-камера",
  q1: "Сколько это стоит?", a1: "Нисколько. Систему можно ставить дома, в школе и на работе.",
  q2: "Пойдут ли мои игры и программы для Windows?", a2: "Многие .exe запускаются через Proton прямо из системы. Не все: игры с жёсткой защитой от читов обычно не работают.",
  q3: "Можно оставить Windows?", a3: "Да, если поставить HyperOS на отдельный диск. Систему выбираете при включении, порядок меняется в Настройках.",
  q4: "На чём основана HyperOS?", a4: "На Linux: Ubuntu 26.04 и KDE Plasma.",
  sourceText: "Оконные эффекты HyperOS дополняют KWin и опубликованы под лицензией GNU GPL. В репозитории есть и список всех открытых пакетов образа с точными версиями и адресами исходников.",
  sourceLink: "Репозиторий на GitHub", licenseLink: "Лицензии",
  legal: "HyperOS Shasta — независимый проект. Он не связан с Xiaomi, Microsoft, Canonical и KDE; названия принадлежат их владельцам.",
};

const uk = {
  back: "На головну", navInstall: "Встановлення", navQuestions: "Запитання", navSource: "Вихідний код",
  heroText: "Безкоштовна система для вашого компʼютера. Гарна, спокійна і говорить вашою мовою.",
  download: "Завантажити", soon: "Завантаження скоро відкриється", how: "Як встановити",
  betaText: "Це перша відкрита бета. Вона годиться на кожен день, але помилки можливі: не ставте її на компʼютер, де лежить єдина копія важливих файлів.",
  installTitle: "Встановлення за чотири кроки",
  step1: "Завантажте образ", step1Text: "Файл ISO, близько 5,2 ГБ.",
  step2: "Запишіть на флешку", step2Text: "Від 8 ГБ, програмою Rufus або balenaEtcher. Усе, що на ній було, зітреться.",
  step3: "Увімкніть компʼютер з неї", step3Text: "Можна спочатку спробувати систему, нічого не встановлюючи.",
  step4: "Натисніть «Встановити»", step4Text: "Виберіть імʼя та диск. Вибраний диск очищується повністю, важливе збережіть заздалегідь.",
  cpu: "Процесор", cpuText: "64-розрядний Intel або AMD", memory: "Памʼять", memoryText: "від 4 ГБ, зручніше з 8 ГБ",
  disk: "Диск", diskText: "від 25 ГБ", cameraText: "вебкамера",
  q1: "Скільки це коштує?", a1: "Ніскільки. Систему можна ставити вдома, у школі та на роботі.",
  q2: "Чи підуть мої ігри та програми для Windows?", a2: "Багато .exe запускаються через Proton просто із системи. Не всі: ігри з жорстким захистом від чітів зазвичай не працюють.",
  q3: "Можна залишити Windows?", a3: "Так, якщо поставити HyperOS на окремий диск. Систему вибираєте під час увімкнення, порядок змінюється в Параметрах.",
  q4: "На чому заснована HyperOS?", a4: "На Linux: Ubuntu 26.04 і KDE Plasma.",
  sourceText: "Віконні ефекти HyperOS доповнюють KWin і опубліковані за ліцензією GNU GPL. У репозиторії є і список усіх відкритих пакетів образу з точними версіями та адресами вихідного коду.",
  sourceLink: "Репозиторій на GitHub", licenseLink: "Ліцензії",
  legal: "HyperOS Shasta — незалежний проєкт. Він не повʼязаний із Xiaomi, Microsoft, Canonical і KDE; назви належать їхнім власникам.",
};

const kk = {
  back: "Басты бетке", navInstall: "Орнату", navQuestions: "Сұрақтар", navSource: "Бастапқы код",
  heroText: "Компьютеріңізге арналған тегін жүйе. Әдемі, байсалды және сіздің тіліңізде сөйлейді.",
  download: "Жүктеу", soon: "Жүктеу жақында ашылады", how: "Қалай орнатады",
  betaText: "Бұл алғашқы ашық бета. Күнделікті жұмысқа жарайды, бірақ қателер болуы мүмкін: маңызды файлдардың жалғыз көшірмесі тұрған компьютерге орнатпаңыз.",
  installTitle: "Төрт қадамда орнату",
  step1: "Бейнені жүктеңіз", step1Text: "ISO файлы, шамамен 5,2 ГБ.",
  step2: "Флешкаға жазыңыз", step2Text: "8 ГБ-тан бастап, Rufus немесе balenaEtcher арқылы. Ондағының бәрі өшіріледі.",
  step3: "Компьютерді содан қосыңыз", step3Text: "Алдымен жүйені ештеңе орнатпай көруге болады.",
  step4: "«Орнату» түймесін басыңыз", step4Text: "Атыңыз бен дискіні таңдаңыз. Таңдалған диск толық тазаланады, маңыздысын алдын ала сақтаңыз.",
  cpu: "Процессор", cpuText: "64 разрядты Intel немесе AMD", memory: "Жад", memoryText: "4 ГБ-тан бастап, 8 ГБ ыңғайлырақ",
  disk: "Диск", diskText: "25 ГБ-тан бастап", cameraText: "веб-камера",
  q1: "Бұл қанша тұрады?", a1: "Тегін. Жүйені үйде, мектепте және жұмыста қолдануға болады.",
  q2: "Windows ойындарым мен бағдарламаларым жүре ме?", a2: "Көптеген .exe файлдары Proton арқылы жүйеден тікелей іске қосылады. Бәрі емес: қатаң античиті бар ойындар әдетте жүрмейді.",
  q3: "Windows-ты қалдыруға бола ма?", a3: "Иә, HyperOS-ты бөлек дискіге орнатсаңыз. Жүйені қосқанда таңдайсыз, реті Баптауларда өзгереді.",
  q4: "HyperOS неге негізделген?", a4: "Linux: Ubuntu 26.04 және KDE Plasma.",
  sourceText: "HyperOS терезе әсерлері KWin-ді толықтырады және GNU GPL лицензиясымен жарияланған. Репозиторийде бейнедегі барлық ашық пакеттің нақты нұсқасы мен бастапқы кодының мекенжайы бар.",
  sourceLink: "GitHub репозиторийі", licenseLink: "Лицензиялар",
  legal: "HyperOS Shasta — тәуелсіз жоба. Ол Xiaomi, Microsoft, Canonical және KDE-мен байланысты емес; атаулар иелеріне тиесілі.",
};

const elements = [...document.querySelectorAll("[data-t]")];
const en = Object.fromEntries(elements.map((element) => [element.dataset.t, element.textContent]));
const dictionaries = { en, ru, uk, kk };

const languages = Object.keys(dictionaries);

// Set these when the image is uploaded; the download buttons pick them up.
const DOWNLOAD = { url: "", sha256: "" };

function preferred() {
  try {
    const saved = localStorage.getItem("language");
    if (languages.includes(saved)) return saved;
  } catch { /* storage may be blocked */ }
  return navigator.languages.map((l) => l.slice(0, 2)).find((l) => languages.includes(l)) ?? "en";
}

function translate(language) {
  document.documentElement.lang = language;
  for (const element of elements) element.textContent = dictionaries[language][element.dataset.t] ?? en[element.dataset.t];
}

for (const link of document.querySelectorAll(".download")) {
  if (DOWNLOAD.url) link.href = DOWNLOAD.url;
  link.querySelector(".ready").hidden = !DOWNLOAD.url;
  link.querySelector(".soon").hidden = Boolean(DOWNLOAD.url);
}
for (const line of document.querySelectorAll(".checksum")) line.textContent = DOWNLOAD.sha256 && `SHA-256 ${DOWNLOAD.sha256}`;

const picker = document.getElementById("language");
picker.value = preferred();
translate(picker.value);
picker.addEventListener("change", () => {
  translate(picker.value);
  try { localStorage.setItem("language", picker.value); } catch { /* storage may be blocked */ }
});
