#include <QApplication>
#include <QKeyEvent>
#include <QLocale>
#include <QPropertyAnimation>
#include <QScreen>
#include <cstdio>

#include "HelloPaths.hpp"
#include "HelloView.hpp"
#include "LiquidGlassWidgets.hpp"

class Hello : public QWidget
{
public:
    Hello(bool wait, const QString &lang) : m_wait(wait)
    {
        setWindowTitle(QStringLiteral("HyperHello"));
        setWindowFlags(Qt::FramelessWindowHint | Qt::WindowStaysOnTopHint);
        setCursor(Qt::BlankCursor);
        m_view = new HelloView(lang, !wait, this);
        if (wait) {
            m_btn = new GlassButton(QString(), GlassButton::Primary, this);
            m_btn->hide();
            m_view->onFirst = [this] { setCursor(Qt::ArrowCursor); m_btn->show(); m_btn->raise(); m_btn->setFocus(); };
            m_view->onWord = [this](int i) { m_btn->setText(QString::fromUtf8(helloWords()[size_t(i)].button)); place(); };
            connect(m_btn, &QPushButton::clicked, this, [this] { leave(); });
            for (const auto &w : helloWords()) if (lang == QLatin1String(w.lang)) m_btn->setText(QString::fromUtf8(w.button));
        } else {
            m_view->onEnd = [this] { leave(); };
        }
    }
    HelloView *view() const { return m_view; }

protected:
    void resizeEvent(QResizeEvent *) override { m_view->setGeometry(rect()); place(); }
    void mousePressEvent(QMouseEvent *) override { if (!m_wait) leave(); }
    void keyPressEvent(QKeyEvent *e) override
    {
        if (!m_wait || (m_btn->isVisible() && (e->key() == Qt::Key_Return || e->key() == Qt::Key_Enter || e->key() == Qt::Key_Space))) leave();
    }

private:
    void place() { if (m_btn) { const QSize s(std::max(200, m_btn->sizeHint().width()), 48); m_btn->setGeometry((width() - s.width()) / 2, int(height() * 0.80), s.width(), s.height()); } }
    void leave()
    {
        if (m_leaving) return;
        m_leaving = true;
        if (m_btn) {
            const QRect r = m_btn->geometry();
            printf("leave %d %d %d %d\n", r.x(), r.y(), r.width(), r.height());
            fflush(stdout);
            m_btn->hide();
        }
        auto *a = new QPropertyAnimation(this, "windowOpacity", this);
        a->setDuration(650); a->setStartValue(1.0); a->setEndValue(0.0); a->setEasingCurve(QEasingCurve::InOutQuad);
        connect(a, &QPropertyAnimation::finished, qApp, &QCoreApplication::quit);
        a->start();
    }
    bool m_wait, m_leaving = false;
    HelloView *m_view;
    GlassButton *m_btn = nullptr;
};

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("hyperhello"));
    const QStringList a = app.arguments();
    QString lang = qEnvironmentVariable("LANG").left(2);
    if (a.contains(QLatin1String("--lang"))) lang = a.value(a.indexOf(QLatin1String("--lang")) + 1);
    Hello w(a.contains(QLatin1String("--wait")), lang);
    const int s = a.indexOf(QLatin1String("--shot"));
    if (s > 0) {
        w.resize(1600, 900);
        w.show();
        auto *t = new QTimer(&w);
        QElapsedTimer clock;
        clock.start();
        QObject::connect(t, &QTimer::timeout, &w, [&w, clock, dir = a.value(s + 1)] { w.grab().toImage().save(dir + QStringLiteral("/%1.bmp").arg(clock.elapsed(), 6, 10, QLatin1Char('0'))); });
        t->start(150);
    } else {
        w.setGeometry(app.primaryScreen()->geometry());
        w.showFullScreen();
    }
    return app.exec();
}