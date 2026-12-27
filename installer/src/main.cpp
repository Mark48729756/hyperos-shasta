#include <QApplication>
#include <QFont>
#include <QFontDatabase>
#include <QScreen>

#include "InstallerWindow.hpp"

int main(int argc, char *argv[])
{
    QApplication::setHighDpiScaleFactorRoundingPolicy(Qt::HighDpiScaleFactorRoundingPolicy::PassThrough);
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("shasta-installer"));
    app.setApplicationDisplayName(QStringLiteral("HyperOS Shasta"));

    QFont font(QStringLiteral("Noto Sans"));
    font.setStyleHint(QFont::SansSerif);
    font.setPointSize(11);
    font.setFamilies({QStringLiteral("Noto Sans"), QStringLiteral("DejaVu Sans"), QStringLiteral("Liberation Sans")});
    QApplication::setFont(font);

    bool kiosk = qEnvironmentVariableIntValue("SHASTA_KIOSK") == 1;
    bool windowed = false;
    for (int i = 1; i < argc; ++i) {
        const QString a = QString::fromLocal8Bit(argv[i]);
        if (a == QLatin1String("--kiosk")) kiosk = true;
        else if (a == QLatin1String("--windowed")) windowed = true;
    }

    InstallerWindow w(kiosk);
    if (windowed) {
        w.resize(1280, 800);
        w.show();
    } else {
        w.setWindowFlag(Qt::FramelessWindowHint, true);
        if (kiosk) w.setWindowFlag(Qt::WindowStaysOnTopHint, true);
        w.showFullScreen();
    }
    return app.exec();
}
