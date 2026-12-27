#include "InstallerWindow.hpp"

#include <QApplication>
#include <QCheckBox>
#include <QGraphicsOpacityEffect>
#include <QPropertyAnimation>
#include <QTimer>
#include <QComboBox>
#include <QDialog>
#include <QFile>
#include <QFileInfo>
#include <QGridLayout>
#include <QHBoxLayout>
#include <QHeaderView>
#include <QKeyEvent>
#include <QLabel>
#include <QLineEdit>
#include <QPainter>
#include <QRegularExpression>
#include <QScreen>
#include <QScrollArea>
#include <QSpinBox>
#include <QTableWidget>
#include <QVBoxLayout>
#include <memory>
#include <unistd.h>

#include "Translations.hpp"

#define T(k) Tr::t(QStringLiteral(k))

namespace {

constexpr qint64 kMinRootBytes = 28LL * 1024 * 1024 * 1024;

const char *kStyle = R"CSS(
QWidget { color: #f2f5fb; font-family: "Noto Sans"; }
QLabel { background: transparent; }
QLineEdit, QComboBox, QSpinBox {
    background: rgba(255,255,255,22); border: 1px solid rgba(255,255,255,60); border-radius: 12px;
    padding: 8px 12px; min-height: 22px; selection-background-color: #3b82f6; font-size: 14px;
}
QLineEdit:focus, QComboBox:focus, QSpinBox:focus { border: 1px solid rgba(120,180,255,230); background: rgba(255,255,255,32); }
QLineEdit:disabled { color: rgba(255,255,255,90); background: rgba(255,255,255,10); }
QComboBox::drop-down { border: none; width: 28px; }
QComboBox QAbstractItemView { background: #1b2030; border: 1px solid rgba(255,255,255,60); selection-background-color: #3b82f6; outline: none; padding: 4px; }
QTableWidget { background: rgba(255,255,255,10); border: 1px solid rgba(255,255,255,45); border-radius: 12px; gridline-color: rgba(255,255,255,18); font-size: 13px; outline: none; }
QTableWidget::item { padding: 6px; border: none; }
QTableWidget::item:selected { background: rgba(59,130,246,150); color: white; }
QHeaderView::section { background: rgba(255,255,255,18); color: rgba(255,255,255,200); border: none; padding: 8px; font-weight: 600; }
QPlainTextEdit { background: rgba(0,0,0,110); border: 1px solid rgba(255,255,255,40); border-radius: 12px; font-family: "Noto Sans Mono", monospace; font-size: 12px; padding: 8px; }
QScrollArea { border: none; background: transparent; }
QScrollBar:vertical { background: transparent; width: 10px; margin: 2px; }
QScrollBar::handle:vertical { background: rgba(255,255,255,70); border-radius: 4px; min-height: 30px; }
QScrollBar::add-line:vertical, QScrollBar::sub-line:vertical { height: 0; }
QScrollBar:horizontal { height: 0; }
QHeaderView { background: #252a3a; border: none; }
QTableCornerButton::section { background: #252a3a; border: none; }
QToolTip { background: #1b2030; color: white; border: 1px solid rgba(255,255,255,60); padding: 4px; }
)CSS";

class StepDots : public QWidget {
public:
    explicit StepDots(QWidget *parent = nullptr) : QWidget(parent) { setFixedSize(5 * 22, 16); }
    void setStep(int s) { m_step = s; update(); }
protected:
    void paintEvent(QPaintEvent *) override {
        QPainter p(this); p.setRenderHint(QPainter::Antialiasing, true);
        for (int i = 0; i < 5; ++i) {
            const bool cur = (i == m_step), done = (i < m_step);
            p.setPen(Qt::NoPen);
            p.setBrush(cur ? QColor(110, 170, 255) : (done ? QColor(110, 170, 255, 150) : QColor(255, 255, 255, 55)));
            const qreal w = cur ? 16 : 8;
            p.drawRoundedRect(QRectF(i * 22 + (cur ? 0 : 4), 4, w, 8), 4, 4);
        }
    }
private:
    int m_step = 0;
};

QString fmtSize(qint64 bytes)
{
    const double gb = double(bytes) / 1e9;
    if (gb >= 100) return QString::number(gb, 'f', 0) + QStringLiteral(" GB");
    if (gb >= 1) return QString::number(gb, 'f', 1) + QStringLiteral(" GB");
    return QString::number(double(bytes) / 1e6, 'f', 0) + QStringLiteral(" MB");
}

QLabel *makeLabel(QWidget *parent, int pt = 0, bool bold = false, const QString &color = QString())
{
    auto *l = new QLabel(parent);
    QFont f = l->font();
    if (pt) f.setPointSize(pt);
    if (bold) f.setWeight(QFont::DemiBold);
    l->setFont(f);
    l->setWordWrap(true);
    if (!color.isEmpty()) l->setStyleSheet(QStringLiteral("color:%1;").arg(color));
    return l;
}

class WelcomeOverlay : public QWidget {
public:
    explicit WelcomeOverlay(QWidget *parent) : QWidget(parent)
    {
        setObjectName(QStringLiteral("welcome"));
        setAttribute(Qt::WA_OpaquePaintEvent);
        m_hello = new QLabel(this);
        QFont f = m_hello->font(); f.setPointSize(64); f.setWeight(QFont::Light); m_hello->setFont(f);
        m_hello->setAlignment(Qt::AlignCenter);
        m_hello->setStyleSheet(QStringLiteral("color: white;"));
        m_effect = new QGraphicsOpacityEffect(m_hello);
        m_hello->setGraphicsEffect(m_effect);
        m_btn = new GlassButton(QString(), GlassButton::Primary, this);
        connect();
        m_timer.setInterval(2300);
        QObject::connect(&m_timer, &QTimer::timeout, this, [this] { cycle(); });
        setGreeting();
        m_timer.start();
    }
    std::function<void()> onContinue;

protected:
    void paintEvent(QPaintEvent *) override
    {
        QPainter p(this);
        p.fillRect(rect(), QColor(9, 11, 17));
    }
    void resizeEvent(QResizeEvent *) override
    {
        m_hello->setGeometry(0, height() / 2 - 120, width(), 130);
        const QSize sz(220, 48);
        m_btn->setGeometry((width() - sz.width()) / 2, height() / 2 + 60, sz.width(), sz.height());
    }

private:
    struct G { const char *hello; const char *cont; };
    static const G *list(int &n)
    {
        static const G g[] = {
            {"Hello", "Continue"}, {"Привет", "Продолжить"}, {"Сәлем", "Жалғастыру"}, {"Hola", "Continuar"}, {"Bonjour", "Continuer"},
            {"Hallo", "Weiter"}, {"你好", "继续"}, {"こんにちは", "続ける"}, {"안녕하세요", "계속"}, {"Merhaba", "Devam"}, {"Ciao", "Continua"}, {"مرحبا", "متابعة"}};
        n = int(sizeof(g) / sizeof(g[0]));
        return g;
    }
    void connect()
    {
        QObject::connect(m_btn, &QPushButton::clicked, this, [this] {
            m_timer.stop();
            m_btn->setEnabled(false);
            auto *fade = new QGraphicsOpacityEffect(this);
            setGraphicsEffect(fade);
            auto *a = new QPropertyAnimation(fade, "opacity", this);
            a->setDuration(450); a->setStartValue(1.0); a->setEndValue(0.0);
            QObject::connect(a, &QPropertyAnimation::finished, this, [this] { if (onContinue) onContinue(); hide(); deleteLater(); });
            a->start(QAbstractAnimation::DeleteWhenStopped);
        });
    }
    void setGreeting() { int n = 0; const G *g = list(n); m_hello->setText(QString::fromUtf8(g[m_i].hello)); m_btn->setText(QString::fromUtf8(g[m_i].cont)); }
    void cycle()
    {
        auto *out = new QPropertyAnimation(m_effect, "opacity", this);
        out->setDuration(380); out->setStartValue(1.0); out->setEndValue(0.0);
        QObject::connect(out, &QPropertyAnimation::finished, this, [this] {
            int n = 0; list(n);
            m_i = (m_i + 1) % n;
            setGreeting();
            auto *in = new QPropertyAnimation(m_effect, "opacity", this);
            in->setDuration(520); in->setStartValue(0.0); in->setEndValue(1.0);
            in->start(QAbstractAnimation::DeleteWhenStopped);
        });
        out->start(QAbstractAnimation::DeleteWhenStopped);
    }
    QLabel *m_hello;
    QGraphicsOpacityEffect *m_effect;
    GlassButton *m_btn;
    QTimer m_timer;
    int m_i = 0;
};

} // namespace


InstallerWindow::InstallerWindow(bool kiosk, QWidget *parent) : QWidget(parent), m_kiosk(kiosk), m_uefi(DiskManager::isUefi())
{
    setWindowTitle(QStringLiteral("HyperOS Shasta"));
    setStyleSheet(QString::fromUtf8(kStyle));
    const QString envLang = qEnvironmentVariable("LANG");
    if (envLang.startsWith(QLatin1String("kk"))) m_cfg.lang = QStringLiteral("kk");
    else if (envLang.startsWith(QLatin1String("en"))) m_cfg.lang = QStringLiteral("en");
    else m_cfg.lang = QStringLiteral("ru");
    Tr::setLang(m_cfg.lang);
    buildChrome();
    retranslateAll();
    goTo(PageLang, 1);
    auto *welcome = new WelcomeOverlay(this);
    welcome->setGeometry(rect());
    welcome->raise();
    welcome->show();
    connect(&Tr::notifier(), &Tr::Notifier::changed, this, &InstallerWindow::retranslateAll);
}

void InstallerWindow::bind(const std::function<void()> &f)
{
    f();
    m_retr.push_back(f);
}

void InstallerWindow::retranslateAll()
{
    for (const auto &f : m_retr) f();
    updateNav();
}

void InstallerWindow::buildChrome()
{
    m_bg = new GlassBackground(this);
    m_bg->lower();

    auto *logo = new IconCanvas(GlassIcon::Logo, Qt::white, this);
    logo->setFixedSize(40, 40); logo->move(28, 22);
    logo->setObjectName(QStringLiteral("brandLogo"));
    m_brand = makeLabel(this, 15, true);
    m_brand->setText(QStringLiteral("HyperOS Shasta"));
    m_brand->setWordWrap(false);
    m_brand->move(78, 26); m_brand->resize(300, 32);

    m_btnLive = new GlassButton(QString(), GlassButton::Secondary, this);
    m_btnLive->setIcon(GlassIcon::Live);
    m_btnReboot = new GlassButton(QString(), GlassButton::Round, this);
    m_btnReboot->setIcon(GlassIcon::Restart);
    m_btnOff = new GlassButton(QString(), GlassButton::Round, this);
    m_btnOff->setIcon(GlassIcon::Power);
    connect(m_btnLive, &QPushButton::clicked, this, &InstallerWindow::goLive);
    connect(m_btnReboot, &QPushButton::clicked, this, [this] { powerAction(QStringLiteral("reboot")); });
    connect(m_btnOff, &QPushButton::clicked, this, [this] { powerAction(QStringLiteral("poweroff")); });
    m_btnLive->setVisible(m_kiosk);
    bind([this] {
        m_btnLive->setText(T("btn.live"));
        m_btnReboot->setToolTip(T("btn.reboot"));
        m_btnOff->setToolTip(T("btn.poweroff"));
        m_btnLive->resize(m_btnLive->sizeHint());
        resizeEvent(nullptr);
    });

    m_card = new GlassPanel(this, 20.0);
    auto *cl = new QVBoxLayout(m_card);
    cl->setContentsMargins(40, 30, 40, 26);
    cl->setSpacing(10);
    m_title = makeLabel(m_card, 22, true);
    m_subtitle = makeLabel(m_card, 11, false, QStringLiteral("rgba(255,255,255,170)"));
    cl->addWidget(m_title);
    cl->addWidget(m_subtitle);
    cl->addSpacing(6);
    m_stack = new FadeStack(m_card);
    m_stack->addWidget(buildLangPage());
    m_stack->addWidget(buildModePage());
    m_stack->addWidget(buildDiskPage());
    m_stack->addWidget(buildPartsPage());
    m_stack->addWidget(buildAccountPage());
    m_stack->addWidget(buildConfirmPage());
    m_stack->addWidget(buildFinishPage());
    cl->addWidget(m_stack, 1);

    auto *foot = new QHBoxLayout();
    m_btnBack = new GlassButton(QString(), GlassButton::Secondary, m_card);
    m_btnBack->setIcon(GlassIcon::Arrow);
    m_btnBack->setIconFlip(true);
    m_btnNext = new GlassButton(QString(), GlassButton::Primary, m_card);
    m_dots = new StepDots(m_card);
    m_hint = makeLabel(m_card, 10, false, QStringLiteral("#ffb4ab"));
    m_hint->setAlignment(Qt::AlignRight | Qt::AlignVCenter);
    foot->addWidget(m_btnBack);
    foot->addSpacing(18);
    foot->addWidget(m_dots);
    foot->addSpacing(12);
    foot->addWidget(m_hint, 1);
    foot->addSpacing(12);
    foot->addWidget(m_btnNext);
    cl->addLayout(foot);
    connect(m_btnBack, &QPushButton::clicked, this, &InstallerWindow::back);
    connect(m_btnNext, &QPushButton::clicked, this, &InstallerWindow::next);
    bind([this] { m_btnBack->setText(T("btn.back")); m_btnNext->setText(m_page == PageConfirm ? T("btn.install") : T("btn.next")); });
}

void InstallerWindow::resizeEvent(QResizeEvent *)
{
    if (!m_bg || !m_card || !m_btnOff || !m_btnReboot) return;
    m_bg->setGeometry(rect());
    if (auto *wl = findChild<QWidget *>(QStringLiteral("welcome"), Qt::FindDirectChildrenOnly)) { wl->setGeometry(rect()); wl->raise(); }
    const int cw = std::min(1120, width() - 60);
    const int ch = std::min(730, height() - 110);
    m_card->setGeometry((width() - cw) / 2, std::max(78, (height() - ch) / 2 + 24), cw, ch);
    const int y = 22;
    m_btnOff->move(width() - 28 - 46, y);
    m_btnReboot->move(width() - 28 - 46 - 54, y);
    if (m_kiosk) m_btnLive->move(width() - 28 - 46 - 54 - 14 - m_btnLive->width(), y + 1);
}

void InstallerWindow::keyPressEvent(QKeyEvent *e)
{
    if (e->key() == Qt::Key_Return || e->key() == Qt::Key_Enter) {
        if (m_btnNext->isVisible() && m_btnNext->isEnabled() && !qobject_cast<QPlainTextEdit *>(focusWidget())) { next(); return; }
    }
    QWidget::keyPressEvent(e);
}


int InstallerWindow::nextPageOf(int page) const
{
    switch (page) {
    case PageLang: return PageMode;
    case PageMode: return m_cfg.mode == QLatin1String("AUTO") ? PageDisk : PageParts;
    case PageDisk: case PageParts: return PageAccount;
    case PageAccount: return PageConfirm;
    default: return page;
    }
}
int InstallerWindow::prevPageOf(int page) const
{
    switch (page) {
    case PageMode: return PageLang;
    case PageDisk: case PageParts: return PageMode;
    case PageAccount: return m_cfg.mode == QLatin1String("AUTO") ? PageDisk : PageParts;
    case PageConfirm: return PageAccount;
    default: return page;
    }
}

void InstallerWindow::goTo(int page, int direction)
{
    m_page = page;
    if (page == PageDisk) reloadDisks();
    if (page == PageParts) reloadPartitions();
    if (page == PageConfirm) {
        rebuildSummary();
        m_sumBox->setVisible(true); m_progBox->setVisible(false);
    }
    if (m_stack->currentIndex() == page) m_stack->setCurrentIndex(page); else m_stack->fadeTo(page, direction);
    retranslateAll();
}

void InstallerWindow::next()
{
    if (m_page == PageConfirm) { startInstall(); return; }
    QString why;
    if (!pageValid(&why)) { m_hint->setText(why); return; }
    goTo(nextPageOf(m_page), 1);
}

void InstallerWindow::back()
{
    if (m_installing || m_page == PageLang) return;
    goTo(prevPageOf(m_page), -1);
}

void InstallerWindow::updateNav()
{
    if (!m_btnNext || !m_btnBack || !m_dots || !m_hint) return;
    static const char *titles[] = {"t.lang", "t.mode", "t.disk", "t.parts", "t.account", "t.confirm", "t.finish"};
    static const char *subs[] = {"s.lang", "s.mode", "s.disk", "s.parts", "s.account", "s.confirm", "s.finish"};
    m_title->setText(Tr::t(QString::fromLatin1(titles[m_page])));
    m_subtitle->setText(Tr::t(QString::fromLatin1(subs[m_page])));
    if (m_page == PageConfirm && m_installing) { m_title->setText(T("t.progress")); m_subtitle->setText(T("s.progress")); }
    const int step = m_page == PageLang ? 0 : m_page == PageMode ? 1 : (m_page == PageDisk || m_page == PageParts) ? 2 : m_page == PageAccount ? 3 : 4;
    static_cast<StepDots *>(m_dots)->setStep(step);
    const bool finish = m_page == PageFinish;
    m_btnBack->setVisible(m_page != PageLang && !finish && !m_installing);
    m_btnNext->setVisible(!finish && !m_installing);
    m_dots->setVisible(!finish);
    m_btnNext->setText(m_page == PageConfirm ? T("btn.install") : T("btn.next"));
    m_btnNext->setIcon(m_page == PageConfirm ? GlassIcon::Shield : GlassIcon::Arrow);
    QString why;
    const bool ok = (m_page == PageConfirm) ? true : pageValid(&why);
    m_btnNext->setEnabled(ok);
    m_hint->setText(ok ? QString() : why);
    m_btnReboot->setEnabled(!m_installing);
    m_btnOff->setEnabled(!m_installing);
    m_btnLive->setEnabled(!m_installing);
}

bool InstallerWindow::pageValid(QString *why) const
{
    auto fail = [&](const char *key) { if (why) *why = Tr::t(QString::fromLatin1(key)); return false; };
    switch (m_page) {
    case PageDisk: {
        if (m_cfg.disk.isEmpty()) return fail("v.noDisk");
        for (const DiskInfo &d : m_disks) if (d.path == m_cfg.disk && d.size < kMinRootBytes) return fail("v.diskSmall");
        return true;
    }
    case PageParts: return customValid(why);
    case PageAccount: {
        static const QRegularExpression hostRe(QStringLiteral("^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$"));
        static const QRegularExpression userRe(QStringLiteral("^[a-z_][a-z0-9_-]{0,31}$"));
        if (!hostRe.match(m_cfg.hostname).hasMatch()) return fail("v.host");
        if (!userRe.match(m_cfg.user).hasMatch()) return fail("v.user");
        if (!m_cfg.noPassword) {
            if (m_cfg.password.isEmpty()) return fail("v.passEmpty");
            if (m_edPass2 && m_edPass2->text() != m_cfg.password) return fail("v.passMatch");
        }
        return true;
    }
    default: return true;
    }
}


QWidget *InstallerWindow::buildLangPage()
{
    auto *w = new QWidget;
    auto *g = new QGridLayout(w);
    g->setContentsMargins(0, 8, 0, 0);
    g->setHorizontalSpacing(24); g->setVerticalSpacing(8);
    g->setColumnStretch(0, 1); g->setColumnStretch(1, 1);

    m_lbLang = makeLabel(w, 10, true, QStringLiteral("rgba(255,255,255,190)"));
    m_cbLang = new QComboBox(w);
    m_cbLang->addItem(QStringLiteral("Қазақша"), QStringLiteral("kk"));
    m_cbLang->addItem(QStringLiteral("Русский"), QStringLiteral("ru"));
    m_cbLang->addItem(QStringLiteral("English"), QStringLiteral("en"));
    m_cbLang->setCurrentIndex(m_cbLang->findData(m_cfg.lang));
    connect(m_cbLang, &QComboBox::currentIndexChanged, this, [this](int) { applyLanguage(m_cbLang->currentData().toString()); });

    m_lbTz = makeLabel(w, 10, true, QStringLiteral("rgba(255,255,255,190)"));
    m_cbTz = new QComboBox(w);
    m_cbTz->setEditable(true);
    m_cbTz->setInsertPolicy(QComboBox::NoInsert);
    const QStringList zones = {
        "Asia/Almaty", "Asia/Aqtau", "Asia/Aqtobe", "Asia/Oral", "Asia/Qyzylorda", "Asia/Qostanay", "Asia/Tashkent", "Asia/Bishkek",
        "Asia/Dushanbe", "Asia/Ashgabat", "Asia/Baku", "Asia/Yerevan", "Asia/Tbilisi", "Europe/Moscow", "Europe/Kaliningrad", "Europe/Samara",
        "Asia/Yekaterinburg", "Asia/Omsk", "Asia/Novosibirsk", "Asia/Krasnoyarsk", "Asia/Irkutsk", "Asia/Yakutsk", "Asia/Vladivostok",
        "Asia/Magadan", "Asia/Kamchatka", "Europe/Minsk", "Europe/Kyiv", "Europe/Chisinau", "Europe/Istanbul", "Europe/London", "Europe/Berlin",
        "Europe/Paris", "Europe/Madrid", "Europe/Rome", "Europe/Warsaw", "Asia/Dubai", "Asia/Tehran", "Asia/Kolkata", "Asia/Dhaka",
        "Asia/Bangkok", "Asia/Shanghai", "Asia/Hong_Kong", "Asia/Singapore", "Asia/Tokyo", "Asia/Seoul", "Australia/Sydney", "Pacific/Auckland",
        "America/New_York", "America/Chicago", "America/Denver", "America/Los_Angeles", "America/Sao_Paulo", "Africa/Cairo",
        "Africa/Johannesburg", "UTC"};
    m_cbTz->addItems(zones);
    m_cbTz->setCurrentText(m_cfg.timezone);
    connect(m_cbTz, &QComboBox::currentTextChanged, this, [this](const QString &t) {
        if (QFileInfo::exists(QStringLiteral("/usr/share/zoneinfo/") + t) || !QFileInfo::exists(QStringLiteral("/usr/share/zoneinfo"))) m_cfg.timezone = t;
    });

    m_lbKbd = makeLabel(w, 10, true, QStringLiteral("rgba(255,255,255,190)"));
    m_cbKbd = new QComboBox(w);
    m_cbKbd->addItem(QString(), QStringLiteral("us,kz,ru"));
    m_cbKbd->addItem(QString(), QStringLiteral("us,ru"));
    m_cbKbd->addItem(QString(), QStringLiteral("us"));
    connect(m_cbKbd, &QComboBox::currentIndexChanged, this, [this](int) {
        m_cfg.keyboard = m_cbKbd->currentData().toString();
        applyKeyboard();
        m_kbdTest->setFocus();
    });

    m_lbTest = makeLabel(w, 10, true, QStringLiteral("rgba(255,255,255,190)"));
    m_kbdTest = new QLineEdit(w);

    auto *ico = new IconCanvas(GlassIcon::Globe, QColor(150, 200, 255), w);
    ico->setFixedSize(150, 150);
    auto *ico2 = new IconCanvas(GlassIcon::Keyboard, QColor(150, 200, 255), w);
    ico2->setFixedSize(70, 70);

    g->addWidget(m_lbLang, 0, 0); g->addWidget(m_cbLang, 1, 0);
    g->addWidget(m_lbTz, 2, 0);   g->addWidget(m_cbTz, 3, 0);
    g->addWidget(m_lbKbd, 4, 0);  g->addWidget(m_cbKbd, 5, 0);
    g->addWidget(m_lbTest, 6, 0); g->addWidget(m_kbdTest, 7, 0);
    auto *right = new QVBoxLayout();
    right->addStretch(1); right->addWidget(ico, 0, Qt::AlignHCenter); right->addSpacing(14); right->addWidget(ico2, 0, Qt::AlignHCenter); right->addStretch(1);
    g->addLayout(right, 0, 1, 9, 1);
    g->setRowStretch(8, 1);

    bind([this] {
        m_lbLang->setText(T("lang.ui"));
        m_lbTz->setText(T("lang.tz"));
        m_lbKbd->setText(T("lang.kbd"));
        m_lbTest->setText(T("lang.test"));
        m_kbdTest->setPlaceholderText(T("lang.testph"));
        const QSignalBlocker b(m_cbKbd);
        m_cbKbd->setItemText(0, T("kbd.uskzru"));
        m_cbKbd->setItemText(1, T("kbd.usru"));
        m_cbKbd->setItemText(2, T("kbd.us"));
    });
    return w;
}

void InstallerWindow::applyLanguage(const QString &code)
{
    m_cfg.lang = code;
    Tr::setLang(code);
}

void InstallerWindow::applyKeyboard()
{
    if (qEnvironmentVariableIsEmpty("DISPLAY")) return;
    QStringList args = {QStringLiteral("-layout"), m_cfg.keyboard, QStringLiteral("-option"), QStringLiteral("grp:alt_shift_toggle")};
    QProcess::startDetached(QStringLiteral("setxkbmap"), args);
}


QWidget *InstallerWindow::buildModePage()
{
    auto *w = new QWidget;
    auto *l = new QHBoxLayout(w);
    l->setContentsMargins(0, 18, 0, 0); l->setSpacing(24);
    m_cardAuto = new ChoiceCard(GlassIcon::Auto, w);
    m_cardCustom = new ChoiceCard(GlassIcon::Manual, w);
    m_cardAuto->setFixedHeight(200); m_cardCustom->setFixedHeight(200);
    l->setAlignment(Qt::AlignTop);
    l->addWidget(m_cardAuto, 1); l->addWidget(m_cardCustom, 1);
    auto pick = [this](bool automatic) {
        m_cfg.mode = automatic ? QStringLiteral("AUTO") : QStringLiteral("CUSTOM");
        m_cardAuto->setSelected(automatic); m_cardCustom->setSelected(!automatic);
        updateNav();
    };
    connect(m_cardAuto, &ChoiceCard::clicked, this, [pick] { pick(true); });
    connect(m_cardCustom, &ChoiceCard::clicked, this, [pick] { pick(false); });
    m_cardAuto->setSelected(true);
    bind([this] {
        m_cardAuto->setTexts(T("mode.auto"), T("mode.autoDesc"), T("mode.rec"));
        m_cardCustom->setTexts(T("mode.custom"), T("mode.customDesc"));
    });
    return w;
}


QWidget *InstallerWindow::buildDiskPage()
{
    auto *w = new QWidget;
    auto *v = new QVBoxLayout(w);
    v->setContentsMargins(0, 6, 0, 0);
    auto *scroll = new QScrollArea(w);
    scroll->setWidgetResizable(true);
    scroll->setFrameShape(QFrame::NoFrame);
    auto *inner = new QWidget;
    inner->setAttribute(Qt::WA_TranslucentBackground);
    m_diskList = new QVBoxLayout(inner);
    m_diskList->setContentsMargins(0, 0, 8, 0); m_diskList->setSpacing(12);
    scroll->setWidget(inner);
    v->addWidget(scroll, 1);
    m_diskEmpty = makeLabel(w, 12, false, QStringLiteral("rgba(255,255,255,170)"));
    m_diskEmpty->setAlignment(Qt::AlignCenter);
    v->addWidget(m_diskEmpty);
    auto *row = new QHBoxLayout();
    m_btnDiskRefresh = new GlassButton(QString(), GlassButton::Secondary, w);
    m_btnDiskRefresh->setIcon(GlassIcon::Restart);
    connect(m_btnDiskRefresh, &QPushButton::clicked, this, &InstallerWindow::reloadDisks);
    row->addWidget(m_btnDiskRefresh); row->addStretch(1);
    v->addLayout(row);
    bind([this] {
        m_btnDiskRefresh->setText(T("btn.refresh"));
        m_diskEmpty->setText(T("disk.none"));
        reloadDisks();
    });
    return w;
}

void InstallerWindow::reloadDisks()
{
    if (!m_diskList) return;
    m_disks = m_dm.disks(true);
    while (QLayoutItem *it = m_diskList->takeAt(0)) { if (it->widget()) it->widget()->deleteLater(); delete it; }
    m_diskCards.clear();
    bool still = false;
    for (int i = 0; i < m_disks.size(); ++i) {
        const DiskInfo &d = m_disks[i];
        GlassIcon ic = GlassIcon::Sata;
        if (d.kind().startsWith(QLatin1String("NVMe"))) ic = GlassIcon::Nvme;
        else if (d.kind() == QLatin1String("USB")) ic = GlassIcon::Usb;
        auto *c = new ChoiceCard(ic);
        c->setFixedHeight(112);
        const QString model = d.model.isEmpty() ? T("disk.unknown") : d.model;
        const QString table = d.ptable.isEmpty() ? T("disk.noTable") : d.ptable.toUpper();
        c->setTexts(model + QStringLiteral(" — ") + QString::number(d.sizeGB(), 'f', 1) + QStringLiteral(" GB"),
                    d.kind() + QStringLiteral("  •  ") + d.path + QStringLiteral("\n") + T("disk.table") + QStringLiteral(": ") + table
                        + QStringLiteral("  •  ") + T("disk.parts") + QStringLiteral(": ") + QString::number(d.parts.size()));
        const QString path = d.path;
        connect(c, &ChoiceCard::clicked, this, [this, path] {
            m_cfg.disk = path;
            for (size_t k = 0; k < m_diskCards.size(); ++k) m_diskCards[k]->setSelected(m_disks[int(k)].path == path);
            updateNav();
        });
        if (d.path == m_cfg.disk) { c->setSelected(true); still = true; }
        m_diskList->addWidget(c);
        m_diskCards.push_back(c);
    }
    m_diskList->addStretch(1);
    if (!still) m_cfg.disk.clear();
    if (m_disks.size() == 1 && m_cfg.disk.isEmpty()) {
        m_cfg.disk = m_disks[0].path;
        m_diskCards[0]->setSelected(true);
    }
    m_diskEmpty->setVisible(m_disks.isEmpty());
    updateNav();
}


QWidget *InstallerWindow::buildPartsPage()
{
    auto *w = new QWidget;
    auto *v = new QVBoxLayout(w);
    v->setContentsMargins(0, 4, 0, 0); v->setSpacing(10);
    m_table = new QTableWidget(w);
    m_table->setColumnCount(6);
    m_table->setSelectionBehavior(QAbstractItemView::SelectRows);
    m_table->setSelectionMode(QAbstractItemView::SingleSelection);
    m_table->setEditTriggers(QAbstractItemView::NoEditTriggers);
    m_table->verticalHeader()->setVisible(false);
    m_table->setShowGrid(false);
    m_table->horizontalHeader()->setSectionResizeMode(QHeaderView::Stretch);
    m_table->horizontalHeader()->setSectionResizeMode(0, QHeaderView::ResizeToContents);
    v->addWidget(m_table, 1);
    m_partMsg = makeLabel(w, 10, false, QStringLiteral("#ffb4ab"));
    v->addWidget(m_partMsg);

    auto *row = new QHBoxLayout();
    row->setSpacing(8);
    m_pbDel = new GlassButton(QString(), GlassButton::Danger, w);
    m_pbNew = new GlassButton(QString(), GlassButton::Secondary, w);
    m_pbFmt = new GlassButton(QString(), GlassButton::Secondary, w);
    m_pbRoot = new GlassButton(QString(), GlassButton::Secondary, w);
    m_pbEfi = new GlassButton(QString(), GlassButton::Secondary, w);
    m_pbRefresh = new GlassButton(QString(), GlassButton::Secondary, w);
    for (auto *b : {m_pbDel, m_pbNew, m_pbFmt, m_pbRoot, m_pbEfi, m_pbRefresh}) row->addWidget(b);
    row->addStretch(1);
    v->addLayout(row);
    connect(m_pbDel, &QPushButton::clicked, this, &InstallerWindow::doDelete);
    connect(m_pbNew, &QPushButton::clicked, this, &InstallerWindow::doCreate);
    connect(m_pbFmt, &QPushButton::clicked, this, &InstallerWindow::doFormat);
    connect(m_pbRoot, &QPushButton::clicked, this, [this] { assignRole(QStringLiteral("/")); });
    connect(m_pbEfi, &QPushButton::clicked, this, [this] { assignRole(QStringLiteral("/boot/efi")); });
    connect(m_pbRefresh, &QPushButton::clicked, this, &InstallerWindow::reloadPartitions);
    connect(m_table, &QTableWidget::cellDoubleClicked, this, [this](int r, int c) {
        if (c != 5) return;
        const QString path = m_table->item(r, 0) ? m_table->item(r, 0)->data(Qt::UserRole).toString() : QString();
        if (path.isEmpty()) return;
        if (path == m_cfg.rootPart) m_cfg.formatRoot = !m_cfg.formatRoot;
        else if (path == m_cfg.efiPart) m_cfg.formatEfi = !m_cfg.formatEfi;
        else return;
        reloadPartitions();
    });
    bind([this] {
        m_table->setHorizontalHeaderLabels({T("col.device"), T("col.label"), T("col.fs"), T("col.size"), T("col.mount"), T("col.format")});
        m_pbDel->setText(T("pm.delete")); m_pbNew->setText(T("pm.create")); m_pbFmt->setText(T("pm.format"));
        m_pbRoot->setText(T("pm.setRoot")); m_pbEfi->setText(T("pm.setEfi")); m_pbRefresh->setText(T("btn.refresh"));
        for (auto *b : {m_pbDel, m_pbNew, m_pbFmt, m_pbRoot, m_pbEfi, m_pbRefresh}) b->setMinimumWidth(b->sizeHint().width());
        m_pbEfi->setVisible(m_uefi);
        if (m_page == PageParts) reloadPartitions();
    });
    return w;
}

QString InstallerWindow::selectedPartition() const
{
    const int r = m_table->currentRow();
    if (r < 0 || !m_table->item(r, 0)) return {};
    return m_table->item(r, 0)->data(Qt::UserRole).toString();
}

void InstallerWindow::reloadPartitions()
{
    if (!m_table) return;
    m_disks = m_dm.disks(true);
    const QString keep = selectedPartition();
    m_table->clearContents();
    m_table->setRowCount(0);
    bool rootAlive = false, efiAlive = false;
    for (const DiskInfo &d : m_disks) {
        int r = m_table->rowCount();
        m_table->insertRow(r);
        auto *h = new QTableWidgetItem(QStringLiteral("%1 — %2  (%3, %4)").arg(d.model.isEmpty() ? T("disk.unknown") : d.model, d.path, d.kind(),
                                       d.ptable.isEmpty() ? T("disk.noTable") : d.ptable.toUpper()));
        h->setFlags(Qt::ItemIsEnabled);
        h->setData(Qt::UserRole + 1, d.path);
        QFont f = h->font(); f.setWeight(QFont::DemiBold); h->setFont(f);
        h->setBackground(QColor(255, 255, 255, 14));
        m_table->setItem(r, 0, h);
        m_table->setSpan(r, 0, 1, 6);
        qint64 used = 2LL * 1024 * 1024;
        for (const PartInfo &p : d.parts) {
            used += p.size;
            r = m_table->rowCount();
            m_table->insertRow(r);
            QString mount = p.mountpoint;
            QString fmt = QStringLiteral("—");
            if (p.path == m_cfg.rootPart) { mount = QStringLiteral("/"); rootAlive = true; fmt = m_cfg.formatRoot ? T("yes") : T("no"); }
            if (p.path == m_cfg.efiPart) { mount = QStringLiteral("/boot/efi"); efiAlive = true; fmt = m_cfg.formatEfi ? T("yes") : T("no"); }
            const QString fs = p.isBiosGrub() ? QStringLiteral("bios_grub") : p.fstype;
            const QStringList cells = {p.path, p.label, fs, fmtSize(p.size), mount, fmt};
            for (int c = 0; c < 6; ++c) {
                auto *it = new QTableWidgetItem(cells[c]);
                it->setData(Qt::UserRole, p.path);
                it->setData(Qt::UserRole + 1, d.path);
                if (c == 4 && (mount == QLatin1String("/") || mount == QLatin1String("/boot/efi"))) it->setForeground(QColor(140, 235, 165));
                m_table->setItem(r, c, it);
            }
            if (p.path == keep) m_table->selectRow(r);
        }
        if (d.size - used > 100LL * 1024 * 1024) {
            r = m_table->rowCount();
            m_table->insertRow(r);
            const QStringList cells = {QString(), T("pm.free"), QString(), fmtSize(d.size - used), QString(), QString()};
            for (int c = 0; c < 6; ++c) {
                auto *it = new QTableWidgetItem(cells[c]);
                it->setData(Qt::UserRole, QString());
                it->setData(Qt::UserRole + 1, d.path);
                it->setForeground(QColor(255, 255, 255, 130));
                m_table->setItem(r, c, it);
            }
        }
    }
    if (!rootAlive) m_cfg.rootPart.clear();
    if (!efiAlive) m_cfg.efiPart.clear();
    m_partMsg->setText(QString());
    updateNav();
}

bool InstallerWindow::customValid(QString *why) const
{
    auto fail = [&](const char *key) { if (why) *why = Tr::t(QString::fromLatin1(key)); return false; };
    auto find = [&](const QString &path, const DiskInfo **di) -> const PartInfo * {
        for (const DiskInfo &d : m_disks) for (const PartInfo &p : d.parts) if (p.path == path) { if (di) *di = &d; return &p; }
        return nullptr;
    };
    if (m_cfg.rootPart.isEmpty()) return fail("v.noRoot");
    const DiskInfo *rootDisk = nullptr;
    const PartInfo *root = find(m_cfg.rootPart, &rootDisk);
    if (!root) return fail("v.noRoot");
    if (root->size < kMinRootBytes) return fail("v.rootSmall");
    if (m_uefi) {
        if (m_cfg.efiPart.isEmpty()) return fail("v.noEfi");
        if (m_cfg.efiPart == m_cfg.rootPart) return fail("v.same");
        const PartInfo *efi = find(m_cfg.efiPart, nullptr);
        if (!efi) return fail("v.noEfi");
        if (efi->fstype != QLatin1String("vfat") && !m_cfg.formatEfi) return fail("v.efiFs");
        if (efi->size < 50LL * 1024 * 1024) return fail("v.efiSmall");
    } else if (rootDisk && rootDisk->ptable == QLatin1String("gpt")) {
        bool has = false;
        for (const PartInfo &p : rootDisk->parts) if (p.isBiosGrub()) has = true;
        if (!has) return fail("v.noBiosGrub");
    }
    return true;
}

void InstallerWindow::assignRole(const QString &role)
{
    const QString path = selectedPartition();
    if (path.isEmpty()) { m_partMsg->setText(T("v.selectPart")); return; }
    if (role == QLatin1String("/")) {
        if (path == m_cfg.efiPart) m_cfg.efiPart.clear();
        m_cfg.rootPart = path; m_cfg.formatRoot = true;
    } else {
        if (path == m_cfg.rootPart) m_cfg.rootPart.clear();
        m_cfg.efiPart = path; m_cfg.formatEfi = true;
        for (const DiskInfo &d : m_disks) for (const PartInfo &p : d.parts)
            if (p.path == path && p.fstype == QLatin1String("vfat")) m_cfg.formatEfi = false;
    }
    reloadPartitions();
}

bool InstallerWindow::confirmDialog(const QString &title, const QString &text, bool danger)
{
    QDialog dlg(this);
    dlg.setWindowFlags(Qt::Dialog | Qt::FramelessWindowHint);
    dlg.setAttribute(Qt::WA_TranslucentBackground);
    dlg.setStyleSheet(QString::fromUtf8(kStyle));
    auto *outer = new QVBoxLayout(&dlg);
    outer->setContentsMargins(0, 0, 0, 0);
    auto *panel = new GlassPanel(&dlg, 20);
    outer->addWidget(panel);
    auto *v = new QVBoxLayout(panel);
    v->setContentsMargins(32, 28, 32, 24); v->setSpacing(14);
    auto *head = new QHBoxLayout();
    auto *ico = new IconCanvas(danger ? GlassIcon::Warning : GlassIcon::Shield, danger ? QColor(255, 190, 90) : QColor(150, 200, 255), panel);
    ico->setFixedSize(44, 44);
    auto *tl = makeLabel(panel, 16, true); tl->setText(title);
    head->addWidget(ico); head->addSpacing(10); head->addWidget(tl, 1);
    v->addLayout(head);
    auto *tx = makeLabel(panel, 11); tx->setText(text); tx->setTextFormat(Qt::RichText);
    v->addWidget(tx);
    auto *btns = new QHBoxLayout();
    auto *no = new GlassButton(T("btn.cancel"), GlassButton::Secondary, panel);
    auto *yes = new GlassButton(T("btn.continue"), danger ? GlassButton::Danger : GlassButton::Primary, panel);
    btns->addStretch(1); btns->addWidget(no); btns->addWidget(yes);
    v->addLayout(btns);
    connect(no, &QPushButton::clicked, &dlg, &QDialog::reject);
    connect(yes, &QPushButton::clicked, &dlg, &QDialog::accept);
    dlg.setFixedWidth(520);
    dlg.adjustSize();
    dlg.move(geometry().center() - QPoint(dlg.width() / 2, dlg.height() / 2));
    no->setFocus();
    return dlg.exec() == QDialog::Accepted;
}

void InstallerWindow::doDelete()
{
    const QString path = selectedPartition();
    if (path.isEmpty()) { m_partMsg->setText(T("v.selectPart")); return; }
    if (!confirmDialog(T("pm.delete"), T("pm.deleteAsk").arg(path), true)) return;
    QString err;
    if (!m_dm.removePartition(path, &err)) { m_partMsg->setText(T("pm.failed") + QStringLiteral(" ") + err); return; }
    if (path == m_cfg.rootPart) m_cfg.rootPart.clear();
    if (path == m_cfg.efiPart) m_cfg.efiPart.clear();
    reloadPartitions();
}

void InstallerWindow::doCreate()
{
    const int r = m_table->currentRow();
    QString diskPath = (r >= 0 && m_table->item(r, 0)) ? m_table->item(r, 0)->data(Qt::UserRole + 1).toString() : QString();
    if (diskPath.isEmpty() && m_disks.size() == 1) diskPath = m_disks[0].path;
    if (diskPath.isEmpty()) { m_partMsg->setText(T("v.selectDisk")); return; }

    QDialog dlg(this);
    dlg.setWindowFlags(Qt::Dialog | Qt::FramelessWindowHint);
    dlg.setAttribute(Qt::WA_TranslucentBackground);
    dlg.setStyleSheet(QString::fromUtf8(kStyle));
    auto *outer = new QVBoxLayout(&dlg);
    outer->setContentsMargins(0, 0, 0, 0);
    auto *panel = new GlassPanel(&dlg, 20);
    outer->addWidget(panel);
    auto *v = new QVBoxLayout(panel);
    v->setContentsMargins(32, 28, 32, 24); v->setSpacing(12);
    auto *tl = makeLabel(panel, 16, true); tl->setText(T("pm.create") + QStringLiteral(" — ") + diskPath);
    v->addWidget(tl);
    auto *l1 = makeLabel(panel, 10, true, QStringLiteral("rgba(255,255,255,190)")); l1->setText(T("pm.sizeMb"));
    auto *spin = new QSpinBox(panel);
    spin->setRange(1, 4000000); spin->setValue(20480); spin->setSuffix(QStringLiteral(" MB"));
    auto *l2 = makeLabel(panel, 10, true, QStringLiteral("rgba(255,255,255,190)")); l2->setText(T("pm.type"));
    auto *type = new QComboBox(panel);
    type->addItem(QStringLiteral("ext4"), QStringLiteral("ext4"));
    type->addItem(QStringLiteral("EFI System (fat32)"), QStringLiteral("efi"));
    type->addItem(QStringLiteral("linux-swap"), QStringLiteral("swap"));
    type->addItem(QStringLiteral("bios_grub (1 MB)"), QStringLiteral("biosgrub"));
    connect(type, &QComboBox::currentIndexChanged, &dlg, [spin, type](int) {
        const QString t = type->currentData().toString();
        if (t == QLatin1String("biosgrub")) spin->setValue(1);
        else if (t == QLatin1String("efi")) spin->setValue(512);
        else if (t == QLatin1String("swap")) spin->setValue(4096);
    });
    v->addWidget(l1); v->addWidget(spin); v->addWidget(l2); v->addWidget(type);
    auto *btns = new QHBoxLayout();
    auto *no = new GlassButton(T("btn.cancel"), GlassButton::Secondary, panel);
    auto *yes = new GlassButton(T("pm.create"), GlassButton::Primary, panel);
    btns->addStretch(1); btns->addWidget(no); btns->addWidget(yes);
    v->addLayout(btns);
    connect(no, &QPushButton::clicked, &dlg, &QDialog::reject);
    connect(yes, &QPushButton::clicked, &dlg, &QDialog::accept);
    dlg.setFixedWidth(460); dlg.adjustSize();
    dlg.move(geometry().center() - QPoint(dlg.width() / 2, dlg.height() / 2));
    if (dlg.exec() != QDialog::Accepted) return;
    QString err;
    if (!m_dm.createPartition(diskPath, spin->value(), type->currentData().toString(), &err)) {
        m_partMsg->setText(T("pm.failed") + QStringLiteral(" ") + err); return;
    }
    reloadPartitions();
}

void InstallerWindow::doFormat()
{
    const QString path = selectedPartition();
    if (path.isEmpty()) { m_partMsg->setText(T("v.selectPart")); return; }
    QDialog dlg(this);
    dlg.setWindowFlags(Qt::Dialog | Qt::FramelessWindowHint);
    dlg.setAttribute(Qt::WA_TranslucentBackground);
    dlg.setStyleSheet(QString::fromUtf8(kStyle));
    auto *outer = new QVBoxLayout(&dlg);
    outer->setContentsMargins(0, 0, 0, 0);
    auto *panel = new GlassPanel(&dlg, 20);
    outer->addWidget(panel);
    auto *v = new QVBoxLayout(panel);
    v->setContentsMargins(32, 28, 32, 24); v->setSpacing(12);
    auto *tl = makeLabel(panel, 16, true); tl->setText(T("pm.format") + QStringLiteral(" — ") + path);
    auto *tx = makeLabel(panel, 10); tx->setText(T("pm.formatAsk"));
    auto *fs = new QComboBox(panel);
    fs->addItem(QStringLiteral("ext4  (mkfs.ext4)"), QStringLiteral("ext4"));
    fs->addItem(QStringLiteral("FAT32 / EFI  (mkfs.vfat)"), QStringLiteral("vfat"));
    fs->addItem(QStringLiteral("linux-swap  (mkswap)"), QStringLiteral("swap"));
    v->addWidget(tl); v->addWidget(tx); v->addWidget(fs);
    auto *btns = new QHBoxLayout();
    auto *no = new GlassButton(T("btn.cancel"), GlassButton::Secondary, panel);
    auto *yes = new GlassButton(T("pm.format"), GlassButton::Danger, panel);
    btns->addStretch(1); btns->addWidget(no); btns->addWidget(yes);
    v->addLayout(btns);
    connect(no, &QPushButton::clicked, &dlg, &QDialog::reject);
    connect(yes, &QPushButton::clicked, &dlg, &QDialog::accept);
    dlg.setFixedWidth(460); dlg.adjustSize();
    dlg.move(geometry().center() - QPoint(dlg.width() / 2, dlg.height() / 2));
    no->setFocus();
    if (dlg.exec() != QDialog::Accepted) return;
    QString err;
    if (!m_dm.formatPartition(path, fs->currentData().toString(), &err)) { m_partMsg->setText(T("pm.failed") + QStringLiteral(" ") + err); return; }
    reloadPartitions();
}


QWidget *InstallerWindow::buildAccountPage()
{
    auto *w = new QWidget;
    auto *g = new QGridLayout(w);
    g->setContentsMargins(0, 4, 0, 0);
    g->setHorizontalSpacing(24); g->setVerticalSpacing(4);
    g->setColumnStretch(0, 1); g->setColumnStretch(1, 1);
    const QString dim = QStringLiteral("rgba(255,255,255,190)");
    m_lbFull = makeLabel(w, 10, true, dim); m_edFull = new QLineEdit(w);
    m_lbHost = makeLabel(w, 10, true, dim); m_edHost = new QLineEdit(m_cfg.hostname, w);
    m_lbUser = makeLabel(w, 10, true, dim); m_edUser = new QLineEdit(w);
    m_lbPass = makeLabel(w, 10, true, dim); m_edPass = new QLineEdit(w); m_edPass->setEchoMode(QLineEdit::Password);
    m_lbPass2 = makeLabel(w, 10, true, dim); m_edPass2 = new QLineEdit(w); m_edPass2->setEchoMode(QLineEdit::Password);
    m_errHost = makeLabel(w, 9, false, QStringLiteral("#ffb4ab")); m_errUser = makeLabel(w, 9, false, QStringLiteral("#ffb4ab")); m_errPass = makeLabel(w, 9, false, QStringLiteral("#ffb4ab"));
    m_errHost->setMinimumHeight(18); m_errUser->setMinimumHeight(18); m_errPass->setMinimumHeight(18);
    g->addWidget(m_lbFull, 0, 0, 1, 2); g->addWidget(m_edFull, 1, 0, 1, 2);
    g->addWidget(m_lbHost, 2, 0); g->addWidget(m_edHost, 3, 0); g->addWidget(m_errHost, 4, 0);
    g->addWidget(m_lbUser, 2, 1); g->addWidget(m_edUser, 3, 1); g->addWidget(m_errUser, 4, 1);
    g->addWidget(m_lbPass, 5, 0); g->addWidget(m_edPass, 6, 0);
    g->addWidget(m_lbPass2, 5, 1); g->addWidget(m_edPass2, 6, 1);
    g->addWidget(m_errPass, 7, 0, 1, 2);

    auto *r1 = new QHBoxLayout();
    m_swNoPass = new GlassSwitch(w); m_swNoPass->setChecked(true, false); m_lbNoPass = makeLabel(w, 11);
    r1->addWidget(m_swNoPass); r1->addSpacing(12); r1->addWidget(m_lbNoPass, 1);
    auto *r2 = new QHBoxLayout();
    m_swSwap = new GlassSwitch(w); m_swSwap->setChecked(true, false); m_lbSwap = makeLabel(w, 11);
    r2->addWidget(m_swSwap); r2->addSpacing(12); r2->addWidget(m_lbSwap, 1);
    g->addLayout(r1, 8, 0, 1, 2); g->addLayout(r2, 9, 0, 1, 2);
    g->setRowStretch(10, 1);

    auto refresh = [this] {
        static const QRegularExpression hostRe(QStringLiteral("^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$"));
        static const QRegularExpression userRe(QStringLiteral("^[a-z_][a-z0-9_-]{0,31}$"));
        m_cfg.hostname = m_edHost->text().trimmed();
        m_cfg.user = m_edUser->text();
        m_cfg.fullName = m_edFull->text().trimmed();
        m_cfg.password = m_edPass->text();
        m_cfg.noPassword = m_swNoPass->isChecked();
        m_cfg.swap = m_swSwap->isChecked();
        m_edPass->setEnabled(!m_cfg.noPassword); m_edPass2->setEnabled(!m_cfg.noPassword);
        m_errHost->setText(m_cfg.hostname.isEmpty() || hostRe.match(m_cfg.hostname).hasMatch() ? QString() : T("v.host"));
        m_errUser->setText(m_cfg.user.isEmpty() || userRe.match(m_cfg.user).hasMatch() ? QString() : T("v.user"));
        m_errPass->setText(!m_cfg.noPassword && !m_edPass2->text().isEmpty() && m_edPass2->text() != m_cfg.password ? T("v.passMatch") : QString());
        updateNav();
    };
    connect(m_edHost, &QLineEdit::textChanged, this, refresh);
    auto userTouched = std::make_shared<bool>(false);
    connect(m_edUser, &QLineEdit::textEdited, this, [userTouched] { *userTouched = true; });
    connect(m_edFull, &QLineEdit::textChanged, this, [this, userTouched](const QString &name) {
        if (*userTouched) return;
        static const QStringList cyr = {QStringLiteral("а"),QStringLiteral("б"),QStringLiteral("в"),QStringLiteral("г"),QStringLiteral("д"),QStringLiteral("е"),QStringLiteral("ё"),QStringLiteral("ж"),QStringLiteral("з"),QStringLiteral("и"),QStringLiteral("й"),QStringLiteral("к"),QStringLiteral("л"),QStringLiteral("м"),QStringLiteral("н"),QStringLiteral("о"),QStringLiteral("п"),QStringLiteral("р"),QStringLiteral("с"),QStringLiteral("т"),QStringLiteral("у"),QStringLiteral("ф"),QStringLiteral("х"),QStringLiteral("ц"),QStringLiteral("ч"),QStringLiteral("ш"),QStringLiteral("щ"),QStringLiteral("ъ"),QStringLiteral("ы"),QStringLiteral("ь"),QStringLiteral("э"),QStringLiteral("ю"),QStringLiteral("я"),QStringLiteral("ә"),QStringLiteral("ғ"),QStringLiteral("қ"),QStringLiteral("ң"),QStringLiteral("ө"),QStringLiteral("ұ"),QStringLiteral("ү"),QStringLiteral("һ"),QStringLiteral("і")};
        static const QStringList lat = {"a","b","v","g","d","e","e","zh","z","i","y","k","l","m","n","o","p","r","s","t","u","f","h","c","ch","sh","sh","","y","","e","yu","ya","a","g","q","n","o","u","u","h","i"};
        QString first = name.trimmed().toLower().section(QLatin1Char(' '), 0, 0), out;
        for (const QChar &ch : first) {
            const int i = cyr.indexOf(QString(ch));
            if (i >= 0) out += lat.at(i);
            else if ((ch >= QLatin1Char('a') && ch <= QLatin1Char('z')) || (ch >= QLatin1Char('0') && ch <= QLatin1Char('9'))) out += ch;
        }
        while (!out.isEmpty() && !(out.at(0) >= QLatin1Char('a') && out.at(0) <= QLatin1Char('z'))) out.remove(0, 1);
        m_edUser->setText(out.left(32));
    });
    connect(m_edFull, &QLineEdit::textChanged, this, refresh);
    connect(m_edUser, &QLineEdit::textChanged, this, refresh);
    connect(m_edPass, &QLineEdit::textChanged, this, refresh);
    connect(m_edPass2, &QLineEdit::textChanged, this, refresh);
    connect(m_swNoPass, &GlassSwitch::toggled, this, refresh);
    connect(m_swSwap, &GlassSwitch::toggled, this, refresh);
    bind([this, refresh] {
        m_lbFull->setText(T("acc.full")); m_edFull->setPlaceholderText(T("acc.fullph"));
        m_lbHost->setText(T("acc.host")); m_lbUser->setText(T("acc.user")); m_lbPass->setText(T("acc.pass")); m_lbPass2->setText(T("acc.pass2"));
        m_lbNoPass->setText(T("acc.nopass")); m_lbSwap->setText(T("acc.swap"));
        m_edUser->setPlaceholderText(T("acc.userph"));
        refresh();
    });
    return w;
}


QWidget *InstallerWindow::buildConfirmPage()
{
    auto *w = new QWidget;
    auto *v = new QVBoxLayout(w);
    v->setContentsMargins(0, 4, 0, 0);

    m_sumBox = new QWidget(w);
    auto *sv = new QVBoxLayout(m_sumBox);
    sv->setContentsMargins(0, 0, 0, 0); sv->setSpacing(12);
    auto *frame = new QWidget(m_sumBox);
    frame->setStyleSheet(QStringLiteral("background: rgba(255,255,255,14); border: 1px solid rgba(255,255,255,40); border-radius: 14px;"));
    auto *fl = new QVBoxLayout(frame);
    fl->setContentsMargins(22, 16, 22, 16);
    m_sumRows = makeLabel(frame, 11);
    m_sumRows->setTextFormat(Qt::RichText);
    m_sumRows->setStyleSheet(QStringLiteral("background: transparent; border: none;"));
    fl->addWidget(m_sumRows);
    sv->addWidget(frame);
    m_warnLbl = makeLabel(m_sumBox, 11, true, QStringLiteral("#ffcf70"));
    sv->addWidget(m_warnLbl);
    sv->addStretch(1);
    m_btnInstall = nullptr;
    v->addWidget(m_sumBox, 1);

    m_progBox = new QWidget(w);
    auto *pv = new QVBoxLayout(m_progBox);
    pv->setContentsMargins(0, 10, 0, 0); pv->setSpacing(10);
    m_stageTitle = makeLabel(m_progBox, 20, true);
    m_stageSub = makeLabel(m_progBox, 12, false, QStringLiteral("rgba(255,255,255,175)"));
    m_bar = new GlassProgressBar(m_progBox);
    m_bar->setMinimumHeight(22);
    m_btnLogToggle = new GlassButton(QString(), GlassButton::Secondary, m_progBox);
    m_log = new QPlainTextEdit(m_progBox);
    m_log->setReadOnly(true); m_log->setMaximumBlockCount(4000); m_log->setVisible(false);
    pv->addStretch(1); pv->addWidget(m_stageTitle); pv->addWidget(m_stageSub); pv->addSpacing(8); pv->addWidget(m_bar);
    auto *lr = new QHBoxLayout(); lr->addWidget(m_btnLogToggle); lr->addStretch(1);
    pv->addLayout(lr); pv->addWidget(m_log, 2); pv->addStretch(1);
    connect(m_btnLogToggle, &QPushButton::clicked, this, [this] {
        m_log->setVisible(!m_log->isVisible());
        m_btnLogToggle->setText(m_log->isVisible() ? T("log.hide") : T("log.show"));
    });
    m_progBox->setVisible(false);
    v->addWidget(m_progBox, 1);
    bind([this] {
        m_btnLogToggle->setText(m_log->isVisible() ? T("log.hide") : T("log.show"));
        m_warnLbl->setText(T("warn.format"));
        if (m_installing) { m_stageTitle->setText(stageText(m_lastStage)); m_stageSub->setText(progressLine(m_lastStage, m_lastDetail)); }
        if (m_page == PageConfirm && !m_installing) rebuildSummary();
    });
    return w;
}

void InstallerWindow::rebuildSummary()
{
    if (!m_sumRows) return;
    auto row = [](const QString &k, const QString &v) {
        return QStringLiteral("<tr><td style='color:rgba(255,255,255,150); padding:5px 22px 5px 0;'>%1</td><td style='padding:5px 0;'><b>%2</b></td></tr>").arg(k.toHtmlEscaped(), v.toHtmlEscaped());
    };
    QString html = QStringLiteral("<table>");
    html += row(T("sum.boot"), m_uefi ? QStringLiteral("UEFI") : QStringLiteral("Legacy BIOS"));
    if (m_cfg.mode == QLatin1String("AUTO")) {
        QString d = m_cfg.disk;
        for (const DiskInfo &di : m_disks) if (di.path == m_cfg.disk)
            d = QStringLiteral("%1 — %2, %3 GB").arg(di.model.isEmpty() ? T("disk.unknown") : di.model, di.path, QString::number(di.sizeGB(), 'f', 1));
        html += row(T("sum.target"), d + QStringLiteral("  (") + T("sum.wholeDisk") + QStringLiteral(")"));
    } else {
        html += row(T("sum.root"), m_cfg.rootPart + (m_cfg.formatRoot ? QStringLiteral("  (") + T("sum.formatted") + QStringLiteral(")") : QString()));
        if (m_uefi) html += row(T("sum.efi"), m_cfg.efiPart + (m_cfg.formatEfi ? QStringLiteral("  (") + T("sum.formatted") + QStringLiteral(")") : QString()));
    }
    html += row(T("sum.user"), (m_cfg.fullName.isEmpty() ? QString() : m_cfg.fullName + QStringLiteral(" (")) + m_cfg.user + (m_cfg.fullName.isEmpty() ? QString() : QStringLiteral(")")) + QStringLiteral("  @  ") + m_cfg.hostname + (m_cfg.noPassword ? QStringLiteral("  — ") + T("sum.autologin") : QString()));
    QString lang = m_cfg.lang == QLatin1String("kk") ? QStringLiteral("Қазақша") : m_cfg.lang == QLatin1String("en") ? QStringLiteral("English") : QStringLiteral("Русский");
    html += row(T("sum.region"), lang + QStringLiteral(", ") + m_cfg.timezone + QStringLiteral(", ") + m_cfg.keyboard);
    html += row(T("sum.swap"), m_cfg.swap ? T("yes") : T("no"));
    html += QStringLiteral("</table>");
    m_sumRows->setText(html);
}

QString InstallerWindow::progressLine(const QString &key, const QString &detail) const
{
    if (key == QLatin1String("DONE")) return QStringLiteral("100%");
    if (detail.contains('%')) return detail;
    return QString::number(m_lastPct) + QStringLiteral("%") + (detail.isEmpty() ? QString() : QStringLiteral("  ") + detail);
}

QString InstallerWindow::stageText(const QString &key) const
{
    const QString k = QStringLiteral("st.") + key;
    const QString t = Tr::t(k);
    return t == k ? key : t;
}

void InstallerWindow::startInstall()
{
    if (m_installing) return;
    QString why;
    if (m_cfg.mode == QLatin1String("AUTO") ? m_cfg.disk.isEmpty() : !customValid(&why)) { m_hint->setText(why); return; }
    const QString body = m_cfg.mode == QLatin1String("AUTO")
        ? T("warn.dlgAuto").arg(m_cfg.disk.toHtmlEscaped())
        : T("warn.dlgCustom").arg(m_cfg.rootPart.toHtmlEscaped());
    if (!confirmDialog(T("warn.title"), body, true)) return;

    m_installing = true; m_gotDone = false; m_lastPct = 0; m_lastStage = QStringLiteral("PREPARE"); m_lastDetail.clear(); m_errorText.clear();
    m_stdoutBuf.clear(); m_logTail.clear(); m_log->clear();
    m_sumBox->setVisible(false); m_progBox->setVisible(true);
    m_bar->setValue(0);
    updateNav();
    m_stageTitle->setText(stageText(m_lastStage)); m_stageSub->setText(QStringLiteral("0%"));

    m_proc = new QProcess(this);
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.insert(QStringLiteral("SHASTA_MODE"), m_cfg.mode);
    env.insert(QStringLiteral("SHASTA_DISK"), m_cfg.disk);
    env.insert(QStringLiteral("SHASTA_ROOT"), m_cfg.rootPart);
    env.insert(QStringLiteral("SHASTA_EFI"), m_cfg.efiPart);
    env.insert(QStringLiteral("SHASTA_FMT_ROOT"), m_cfg.formatRoot ? QStringLiteral("1") : QStringLiteral("0"));
    env.insert(QStringLiteral("SHASTA_FMT_EFI"), m_cfg.formatEfi ? QStringLiteral("1") : QStringLiteral("0"));
    env.insert(QStringLiteral("SHASTA_HOSTNAME"), m_cfg.hostname);
    env.insert(QStringLiteral("SHASTA_USER"), m_cfg.user);
    env.insert(QStringLiteral("SHASTA_FULLNAME"), m_cfg.fullName);
    env.insert(QStringLiteral("SHASTA_PASSWORD"), m_cfg.noPassword ? QString() : m_cfg.password);
    env.insert(QStringLiteral("SHASTA_NOPASS"), m_cfg.noPassword ? QStringLiteral("1") : QStringLiteral("0"));
    env.insert(QStringLiteral("SHASTA_SWAP"), m_cfg.swap ? QStringLiteral("1") : QStringLiteral("0"));
    env.insert(QStringLiteral("SHASTA_TZ"), m_cfg.timezone);
    env.insert(QStringLiteral("SHASTA_LANG"), m_cfg.lang);
    env.insert(QStringLiteral("SHASTA_KBD"), m_cfg.keyboard);
    m_proc->setProcessEnvironment(env);
    m_proc->setProcessChannelMode(QProcess::SeparateChannels);
    connect(m_proc, &QProcess::readyReadStandardOutput, this, &InstallerWindow::onBackendOutput);
    connect(m_proc, &QProcess::readyReadStandardError, this, [this] {
        const QString e = QString::fromUtf8(m_proc->readAllStandardError());
        m_log->appendPlainText(e.trimmed());
    });
    connect(m_proc, &QProcess::finished, this, &InstallerWindow::onBackendFinished);
    connect(m_proc, &QProcess::errorOccurred, this, [this](QProcess::ProcessError e) {
        if (e == QProcess::FailedToStart) { m_errorText = T("err.start"); }
    });
    const QString backend = qEnvironmentVariable("SHASTA_BACKEND", QStringLiteral("/usr/local/bin/shasta-install-backend.sh"));
    if (geteuid() == 0) m_proc->start(QStringLiteral("/bin/bash"), {backend});
    else m_proc->start(QStringLiteral("sudo"), {QStringLiteral("-n"), QStringLiteral("-E"), QStringLiteral("/bin/bash"), backend});
}

void InstallerWindow::onBackendOutput()
{
    m_stdoutBuf += QString::fromUtf8(m_proc->readAllStandardOutput());
    int nl;
    while ((nl = m_stdoutBuf.indexOf('\n')) >= 0) {
        const QString line = m_stdoutBuf.left(nl).trimmed();
        m_stdoutBuf.remove(0, nl + 1);
        if (line.startsWith(QLatin1String("PROGRESS|"))) {
            const QStringList f = line.split('|');
            if (f.size() >= 3) {
                const QString key = f[2];
                const QString detail = f.size() >= 4 ? f.mid(3).join('|') : QString();
                if (key == QLatin1String("ERROR")) { m_errorText = detail; continue; }
                m_lastPct = f[1].toInt();
                m_lastStage = key;
                m_lastDetail = detail;
                m_bar->setValue(m_lastPct);
                m_stageTitle->setText(stageText(key));
                m_stageSub->setText(progressLine(key, detail));
                if (key == QLatin1String("DONE")) m_gotDone = true;
            }
        } else if (line.startsWith(QLatin1String("LOG|"))) {
            const QString t = line.mid(4);
            m_log->appendPlainText(t);
            m_logTail << t;
            while (m_logTail.size() > 14) m_logTail.removeFirst();
        }
    }
}

void InstallerWindow::onBackendFinished(int code, QProcess::ExitStatus st)
{
    onBackendOutput();
    m_installing = false;
    const bool ok = (st == QProcess::NormalExit && code == 0 && m_gotDone);
    m_proc->deleteLater(); m_proc = nullptr;
    showFinish(ok, m_errorText);
}


QWidget *InstallerWindow::buildFinishPage()
{
    auto *w = new QWidget;
    auto *v = new QVBoxLayout(w);
    v->setContentsMargins(0, 0, 0, 0); v->setSpacing(10);
    v->addStretch(1);
    m_finIcon = new IconCanvas(GlassIcon::Check, QColor(48, 209, 88), w);
    m_finIcon->setFixedSize(120, 120);
    v->addWidget(m_finIcon, 0, Qt::AlignHCenter);
    m_finTitle = makeLabel(w, 22, true); m_finTitle->setAlignment(Qt::AlignCenter);
    m_finText = makeLabel(w, 12, false, QStringLiteral("rgba(255,255,255,185)")); m_finText->setAlignment(Qt::AlignCenter);
    v->addWidget(m_finTitle); v->addWidget(m_finText);
    m_finLog = new QPlainTextEdit(w);
    m_finLog->setReadOnly(true); m_finLog->setMaximumHeight(150); m_finLog->setVisible(false);
    v->addWidget(m_finLog);
    auto *row = new QHBoxLayout();
    m_btnReboot2 = new GlassButton(QString(), GlassButton::Primary, w); m_btnReboot2->setIcon(GlassIcon::Restart);
    m_btnOff2 = new GlassButton(QString(), GlassButton::Secondary, w); m_btnOff2->setIcon(GlassIcon::Power);
    m_btnRetry = new GlassButton(QString(), GlassButton::Primary, w); m_btnRetry->setIcon(GlassIcon::Restart);
    row->addStretch(1); row->addWidget(m_btnReboot2); row->addWidget(m_btnOff2); row->addWidget(m_btnRetry); row->addStretch(1);
    v->addSpacing(10); v->addLayout(row); v->addStretch(1);
    connect(m_btnReboot2, &QPushButton::clicked, this, [this] { powerAction(QStringLiteral("reboot")); });
    connect(m_btnOff2, &QPushButton::clicked, this, [this] { powerAction(QStringLiteral("poweroff")); });
    connect(m_btnRetry, &QPushButton::clicked, this, [this] { goTo(PageConfirm, -1); });
    bind([this] {
        m_btnReboot2->setText(T("fin.reboot")); m_btnOff2->setText(T("fin.off")); m_btnRetry->setText(T("fin.retry"));
        m_btnReboot2->resize(m_btnReboot2->sizeHint()); m_btnOff2->resize(m_btnOff2->sizeHint());
        if (m_page == PageFinish) {
            m_finTitle->setText(m_finOk ? T("fin.okTitle") : T("fin.errTitle"));
            m_finText->setText(m_finOk ? T("fin.okText") : (m_errorText.isEmpty() ? T("fin.errText") : T("fin.errText") + QStringLiteral("\n") + m_errorText));
        }
    });
    return w;
}

void InstallerWindow::showFinish(bool ok, const QString &message)
{
    m_finOk = ok;
    m_errorText = message;
    m_finIcon->setIcon(ok ? GlassIcon::Check : GlassIcon::Error, ok ? QColor(48, 209, 88) : QColor(255, 105, 97));
    m_btnReboot2->setVisible(ok); m_btnOff2->setVisible(ok); m_btnRetry->setVisible(!ok);
    m_finLog->setVisible(!ok);
    if (!ok) m_finLog->setPlainText(m_logTail.join('\n'));
    goTo(PageFinish, 1);
    if (ok) m_finIcon->animateIn();
}


void InstallerWindow::powerAction(const QString &what)
{
    const bool reboot = what == QLatin1String("reboot");
    if (m_installing) return;
    if (!confirmDialog(reboot ? T("btn.reboot") : T("btn.poweroff"), reboot ? T("pw.rebootAsk") : T("pw.offAsk"), false)) return;
    QStringList args = {QStringLiteral("systemctl"), what};
    if (geteuid() == 0) QProcess::startDetached(args.takeFirst(), args);
    else QProcess::startDetached(QStringLiteral("sudo"), QStringList{QStringLiteral("-n")} + args);
}

void InstallerWindow::goLive()
{
    if (m_installing) return;
    if (!confirmDialog(T("btn.live"), T("pw.liveAsk"), false)) return;
    QFile f(QStringLiteral("/run/shasta-go-live"));
    if (f.open(QIODevice::WriteOnly)) f.close();
    QProcess::startDetached(QStringLiteral("/bin/sh"), {QStringLiteral("-c"),
        QStringLiteral("rm -f /run/shasta-kiosk-active; systemctl start --no-block sddm.service")});
    QApplication::quit();
}
