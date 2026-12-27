#pragma once
#include <QPlainTextEdit>
#include <QProcess>
#include <QSet>
#include <QWidget>
#include <functional>
#include <vector>

#include "DiskManager.hpp"
#include "LiquidGlassWidgets.hpp"

class QCheckBox;
class QComboBox;
class QLabel;
class QLineEdit;
class QTableWidget;
class QVBoxLayout;

// Параметры установки, собранные мастером.
struct InstallConfig {
    QString lang = QStringLiteral("ru");
    QString timezone = QStringLiteral("Asia/Almaty");
    QString keyboard = QStringLiteral("us,kz,ru");
    QString mode = QStringLiteral("AUTO");     // AUTO | CUSTOM
    QString disk;                              // AUTO: целевой диск
    QString rootPart, efiPart;                 // CUSTOM
    bool formatRoot = true, formatEfi = true;
    QString hostname = QStringLiteral("hyperos-shasta");
    QString user, password;
    bool noPassword = false;
    bool swap = true;
};

// Главное окно: 6-шаговый мастер установки HyperOS Shasta.
class InstallerWindow : public QWidget {
    Q_OBJECT
public:
    explicit InstallerWindow(bool kiosk, QWidget *parent = nullptr);
    void startManual(const QString &lang);      // без приветствия, сразу к разметке

protected:
    void resizeEvent(QResizeEvent *) override;
    void keyPressEvent(QKeyEvent *) override;

private:
    enum Page { PageLang = 0, PageMode, PageDisk, PageParts, PageAccount, PageConfirm, PageFinish };

    // построение страниц
    QWidget *buildLangPage();
    QWidget *buildModePage();
    QWidget *buildDiskPage();
    QWidget *buildPartsPage();
    QWidget *buildAccountPage();
    QWidget *buildConfirmPage();
    QWidget *buildFinishPage();
    void buildChrome();

    // навигация
    void goTo(int page, int direction);
    void next();
    void back();
    void updateNav();
    bool pageValid(QString *why = nullptr) const;
    int nextPageOf(int page) const;
    int prevPageOf(int page) const;

    // тексты
    void bind(const std::function<void()> &f);
    void retranslateAll();
    void applyLanguage(const QString &code);
    void applyKeyboard();

    // диски
    void reloadDisks();
    void reloadPartitions();
    void rebuildSummary();
    bool customValid(QString *why) const;
    QString selectedPartition() const;
    void doDelete();
    void doCreate();
    void doFormat();
    void assignRole(const QString &role);

    // установка
    void startInstall();
    void onBackendOutput();
    void onBackendFinished(int code, QProcess::ExitStatus st);
    void showFinish(bool ok, const QString &message);
    QString stageText(const QString &key) const;
    QString progressLine(const QString &key, const QString &detail) const;

    // питание и киоск
    void powerAction(const QString &what);
    void goLive();
    bool confirmDialog(const QString &title, const QString &text, bool danger);

    bool m_kiosk;
    bool m_uefi;
    InstallConfig m_cfg;
    DiskManager m_dm;
    std::vector<std::function<void()>> m_retr;

    GlassBackground *m_bg = nullptr;
    GlassPanel *m_card = nullptr;
    FadeStack *m_stack = nullptr;
    QLabel *m_title = nullptr, *m_subtitle = nullptr, *m_hint = nullptr, *m_brand = nullptr;
    GlassButton *m_btnBack = nullptr, *m_btnNext = nullptr;
    GlassButton *m_btnLive = nullptr, *m_btnReboot = nullptr, *m_btnOff = nullptr;
    QWidget *m_dots = nullptr;
    int m_page = PageLang;

    // страница языка
    QComboBox *m_cbLang = nullptr, *m_cbTz = nullptr, *m_cbKbd = nullptr;
    QLineEdit *m_kbdTest = nullptr;
    QLabel *m_lbLang = nullptr, *m_lbTz = nullptr, *m_lbKbd = nullptr, *m_lbTest = nullptr;

    // страница режима
    ChoiceCard *m_cardAuto = nullptr, *m_cardCustom = nullptr;

    // страница дисков
    QVBoxLayout *m_diskList = nullptr;
    std::vector<ChoiceCard *> m_diskCards;
    QVector<DiskInfo> m_disks;
    QLabel *m_diskEmpty = nullptr;
    GlassButton *m_btnDiskRefresh = nullptr;

    // менеджер разделов
    QTableWidget *m_table = nullptr;
    QLabel *m_partMsg = nullptr;
    GlassButton *m_pbDel = nullptr, *m_pbNew = nullptr, *m_pbFmt = nullptr, *m_pbRoot = nullptr, *m_pbEfi = nullptr, *m_pbRefresh = nullptr;
    QString m_partFmtMark;                     // не используется для хранения, оставлено для читаемости

    // учётная запись
    QLineEdit *m_edHost = nullptr, *m_edUser = nullptr, *m_edPass = nullptr, *m_edPass2 = nullptr;
    QLabel *m_lbHost = nullptr, *m_lbUser = nullptr, *m_lbPass = nullptr, *m_lbPass2 = nullptr, *m_lbNoPass = nullptr, *m_lbSwap = nullptr;
    QLabel *m_errHost = nullptr, *m_errUser = nullptr, *m_errPass = nullptr;
    GlassSwitch *m_swNoPass = nullptr, *m_swSwap = nullptr;

    // подтверждение и ход установки
    QWidget *m_sumBox = nullptr, *m_progBox = nullptr;
    QLabel *m_sumRows = nullptr, *m_warnLbl = nullptr;
    GlassButton *m_btnInstall = nullptr, *m_btnLogToggle = nullptr;
    QLabel *m_stageTitle = nullptr, *m_stageSub = nullptr;
    GlassProgressBar *m_bar = nullptr;
    QPlainTextEdit *m_log = nullptr;
    QProcess *m_proc = nullptr;
    QString m_lastStage, m_lastDetail, m_errorText, m_stdoutBuf;
    QStringList m_logTail;
    int m_lastPct = 0;
    bool m_installing = false, m_gotDone = false;

    // завершение
    IconCanvas *m_finIcon = nullptr;
    QLabel *m_finTitle = nullptr, *m_finText = nullptr;
    QPlainTextEdit *m_finLog = nullptr;
    GlassButton *m_btnReboot2 = nullptr, *m_btnOff2 = nullptr, *m_btnRetry = nullptr;
    bool m_finOk = false;
};
