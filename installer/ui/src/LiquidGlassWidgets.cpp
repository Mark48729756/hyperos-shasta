#include "HelloView.hpp"
#include <QPixmap>
#include "LiquidGlassWidgets.hpp"

#include <QEnterEvent>
#include <QGraphicsOpacityEffect>
#include <QLinearGradient>
#include <QMouseEvent>
#include <QPainter>
#include <QPainterPath>
#include <QParallelAnimationGroup>
#include <QPropertyAnimation>
#include <QRadialGradient>
#include <cmath>


static QPen strokePen(const QColor &c, qreal w) { QPen p(c, w); p.setCapStyle(Qt::RoundCap); p.setJoinStyle(Qt::RoundJoin); return p; }

void drawGlassIcon(QPainter &p, GlassIcon icon, const QRectF &rect, const QColor &color, qreal progress)
{
    p.save();
    p.setRenderHint(QPainter::Antialiasing, true);
    const qreal s = std::min(rect.width(), rect.height());
    const QPointF c = rect.center();
    p.translate(c.x() - s / 2, c.y() - s / 2);
    p.scale(s / 100.0, s / 100.0);
    const qreal lw = 6.0;
    p.setBrush(Qt::NoBrush);
    p.setPen(strokePen(color, lw));

    switch (icon) {
    case GlassIcon::Logo: {
        static const QPixmap ours = [] {
            QPixmap m;
            for (const char *f : {"/usr/share/hyperos/logo.png", "/usr/share/plymouth/themes/hyperos/logo.png"}) if (m.isNull()) m.load(QString::fromLatin1(f));
            return m;
        }();
        if (!ours.isNull()) {
            p.setRenderHint(QPainter::SmoothPixmapTransform, true);
            p.drawPixmap(QRectF(2, 2, 96, 96), ours.scaled(256, 256, Qt::KeepAspectRatio, Qt::SmoothTransformation), QRectF(0, 0, 256, 256));
            break;
        }
        QPainterPath hex;
        for (int i = 0; i < 6; ++i) {
            const qreal a = M_PI / 3.0 * i - M_PI / 2.0;
            const QPointF pt(50 + 40 * std::cos(a), 50 + 40 * std::sin(a));
            if (i == 0) hex.moveTo(pt); else hex.lineTo(pt);
        }
        hex.closeSubpath();
        QLinearGradient g(20, 10, 80, 90);
        g.setColorAt(0, QColor(110, 190, 255)); g.setColorAt(1, QColor(80, 110, 255));
        p.setBrush(g); p.setPen(strokePen(QColor(255, 255, 255, 160), 2.5));
        p.drawPath(hex);
        p.setPen(strokePen(Qt::white, 7));
        p.drawLine(QPointF(38, 33), QPointF(38, 67)); p.drawLine(QPointF(62, 33), QPointF(62, 67)); p.drawLine(QPointF(38, 50), QPointF(62, 50));
        break;
    }
    case GlassIcon::Nvme: {
        p.drawRoundedRect(QRectF(10, 28, 80, 44), 8, 8);
        p.setBrush(color); p.setPen(Qt::NoPen);
        p.drawRoundedRect(QRectF(20, 38, 22, 24), 3, 3);
        p.drawRoundedRect(QRectF(48, 38, 12, 24), 3, 3);
        p.setPen(strokePen(color, 4));
        for (int i = 0; i < 5; ++i) p.drawLine(QPointF(66 + i * 4.5, 66), QPointF(66 + i * 4.5, 72));
        break;
    }
    case GlassIcon::Sata: {
        p.drawRoundedRect(QRectF(14, 22, 72, 56), 9, 9);
        p.setBrush(color); p.setPen(Qt::NoPen);
        p.drawEllipse(QPointF(50, 50), 13, 13);
        p.setBrush(QColor(0, 0, 0, 120)); p.drawEllipse(QPointF(50, 50), 4, 4);
        p.setBrush(color); p.drawEllipse(QPointF(76, 68), 3.2, 3.2);
        break;
    }
    case GlassIcon::Usb: {
        p.drawLine(QPointF(50, 84), QPointF(50, 22));
        p.drawLine(QPointF(50, 62), QPointF(28, 46)); p.drawLine(QPointF(28, 46), QPointF(28, 38));
        p.drawLine(QPointF(50, 52), QPointF(72, 38));
        p.setBrush(color); p.setPen(Qt::NoPen);
        p.drawEllipse(QPointF(50, 86), 7, 7);
        p.drawRect(QRectF(22, 28, 12, 10));
        p.drawEllipse(QPointF(72, 34), 6, 6);
        QPainterPath tri; tri.moveTo(50, 8); tri.lineTo(41, 24); tri.lineTo(59, 24); tri.closeSubpath(); p.drawPath(tri);
        break;
    }
    case GlassIcon::Shield: {
        QPainterPath sh;
        sh.moveTo(50, 10); sh.lineTo(86, 24); sh.lineTo(86, 52);
        sh.cubicTo(86, 72, 68, 86, 50, 92); sh.cubicTo(32, 86, 14, 72, 14, 52); sh.lineTo(14, 24); sh.closeSubpath();
        p.drawPath(sh);
        p.drawPolyline(QPolygonF({QPointF(34, 52), QPointF(46, 64), QPointF(68, 38)}));
        break;
    }
    case GlassIcon::Gear: {
        p.setPen(strokePen(color, 5));
        QPainterPath g;
        const int teeth = 8;
        for (int i = 0; i < teeth * 2; ++i) {
            const qreal a0 = M_PI * 2 * i / (teeth * 2) - M_PI / (teeth * 2);
            const qreal rr = (i % 2 == 0) ? 40 : 30;
            const QPointF pt(50 + rr * std::cos(a0), 50 + rr * std::sin(a0));
            if (i == 0) g.moveTo(pt); else g.lineTo(pt);
        }
        g.closeSubpath();
        p.drawPath(g);
        p.drawEllipse(QPointF(50, 50), 12, 12);
        break;
    }
    case GlassIcon::Check: {
        p.setPen(strokePen(color, 7));
        QPainterPath circ; circ.arcMoveTo(QRectF(8, 8, 84, 84), 90);
        circ.arcTo(QRectF(8, 8, 84, 84), 90, -360.0 * std::min(1.0, progress * 1.5));
        p.drawPath(circ);
        const qreal t = std::max(0.0, (progress - 0.45) / 0.55);
        const QPointF a(28, 52), b(44, 67), cc(73, 36);
        QPainterPath chk; chk.moveTo(a);
        const qreal l1 = 24.0, l2 = 42.0;
        const qreal run = t * (l1 + l2);
        if (run <= l1) chk.lineTo(a + (b - a) * (run / l1));
        else { chk.lineTo(b); chk.lineTo(b + (cc - b) * ((run - l1) / l2)); }
        if (t > 0) p.drawPath(chk);
        break;
    }
    case GlassIcon::Power: {
        p.drawArc(QRectF(18, 20, 64, 64), 120 * 16, 300 * 16);
        p.drawLine(QPointF(50, 12), QPointF(50, 46));
        break;
    }
    case GlassIcon::Restart: {
        const QRectF rc(18, 18, 64, 64);
        p.drawArc(rc, 70 * 16, 310 * 16);
        const qreal th = 20.0 * M_PI / 180.0, r = 32.0;
        const QPointF e(50 + r * std::cos(th), 50 - r * std::sin(th));
        const QPointF tg(-std::sin(th), -std::cos(th));
        const QPointF nm(-tg.y(), tg.x());
        const QPointF tip = e + tg * 10, b1 = e - tg * 4 + nm * 11, b2 = e - tg * 4 - nm * 11;
        p.setBrush(color); p.setPen(Qt::NoPen);
        QPainterPath ar; ar.moveTo(tip); ar.lineTo(b1); ar.lineTo(b2); ar.closeSubpath(); p.drawPath(ar);
        break;
    }
    case GlassIcon::Globe: {
        p.drawEllipse(QPointF(50, 50), 38, 38);
        p.drawEllipse(QPointF(50, 50), 17, 38);
        p.drawLine(QPointF(12, 50), QPointF(88, 50));
        p.drawArc(QRectF(16, 22, 68, 40), 0, 180 * 16);
        p.drawArc(QRectF(16, 38, 68, 40), 180 * 16, 180 * 16);
        break;
    }
    case GlassIcon::Keyboard: {
        p.drawRoundedRect(QRectF(8, 26, 84, 50), 9, 9);
        p.setPen(strokePen(color, 5));
        for (int i = 0; i < 5; ++i) p.drawPoint(QPointF(24 + i * 13, 42));
        for (int i = 0; i < 4; ++i) p.drawPoint(QPointF(30 + i * 13, 54));
        p.drawLine(QPointF(30, 66), QPointF(70, 66));
        break;
    }
    case GlassIcon::Disk: {
        p.drawEllipse(QPointF(50, 50), 38, 38);
        p.drawEllipse(QPointF(50, 50), 10, 10);
        break;
    }
    case GlassIcon::Warning: {
        QPainterPath tri; tri.moveTo(50, 12); tri.lineTo(92, 84); tri.lineTo(8, 84); tri.closeSubpath();
        p.drawPath(tri);
        p.drawLine(QPointF(50, 38), QPointF(50, 60));
        p.setBrush(color); p.setPen(Qt::NoPen); p.drawEllipse(QPointF(50, 72), 4, 4);
        break;
    }
    case GlassIcon::Error: {
        p.drawEllipse(QPointF(50, 50), 40, 40);
        p.drawLine(QPointF(34, 34), QPointF(66, 66)); p.drawLine(QPointF(66, 34), QPointF(34, 66));
        break;
    }
    case GlassIcon::Auto: {
        p.drawEllipse(QPointF(50, 50), 40, 40);
        p.setBrush(color); p.setPen(Qt::NoPen);
        QPainterPath b; b.moveTo(54, 18); b.lineTo(30, 54); b.lineTo(47, 54); b.lineTo(42, 82); b.lineTo(70, 44); b.lineTo(52, 44); b.closeSubpath();
        p.drawPath(b);
        break;
    }
    case GlassIcon::Manual: {
        p.drawRoundedRect(QRectF(8, 24, 84, 52), 8, 8);
        p.drawLine(QPointF(38, 24), QPointF(38, 76)); p.drawLine(QPointF(66, 24), QPointF(66, 76));
        break;
    }
    case GlassIcon::Live: {
        p.drawRoundedRect(QRectF(10, 20, 80, 52), 8, 8);
        p.drawLine(QPointF(34, 84), QPointF(66, 84)); p.drawLine(QPointF(50, 72), QPointF(50, 84));
        break;
    }
    case GlassIcon::Arrow: {
        p.drawLine(QPointF(20, 50), QPointF(80, 50));
        p.drawPolyline(QPolygonF({QPointF(56, 26), QPointF(80, 50), QPointF(56, 74)}));
        break;
    }
    }
    p.restore();
}


GlassBackground::GlassBackground(QWidget *parent) : QWidget(parent)
{
    setAttribute(Qt::WA_OpaquePaintEvent);
}

void GlassBackground::paintEvent(QPaintEvent *)
{
    QPainter p(this);
    p.drawImage(rect(), helloWallpaper(size()));
    p.fillRect(rect(), QColor(6, 14, 28, 70));
}


GlassPanel::GlassPanel(QWidget *parent, qreal radius) : QWidget(parent), m_radius(radius)
{
    setAttribute(Qt::WA_TranslucentBackground);
}

void GlassPanel::paintEvent(QPaintEvent *)
{
    QPainter p(this);
    p.setRenderHint(QPainter::Antialiasing, true);
    const QRectF r = QRectF(rect()).adjusted(0.5, 0.5, -0.5, -0.5);
    QPainterPath path; path.addRoundedRect(r, m_radius, m_radius);
    if (parentWidget()) {
        p.save();
        p.setClipPath(path);
        const QPoint o = mapTo(window(), QPoint(0, 0));
        p.drawImage(rect(), helloWallpaper(window()->size(), true), QRect(o, size()));
        p.restore();
    }
    p.fillPath(path, QColor(22, 27, 40, 168));
    p.save(); p.setClipPath(path);
    QLinearGradient sheen(0, 0, 0, height() * 0.45);
    sheen.setColorAt(0, QColor(255, 255, 255, 30)); sheen.setColorAt(1, QColor(255, 255, 255, 0));
    p.fillRect(QRectF(0, 0, width(), height() * 0.45), sheen);
    p.restore();
    p.setPen(QPen(QColor(255, 255, 255, 45), 1.0));
    p.drawPath(path);
    QLinearGradient edge(0, 0, 0, height());
    edge.setColorAt(0, QColor(255, 255, 255, 70)); edge.setColorAt(0.15, QColor(255, 255, 255, 0));
    p.setPen(QPen(QBrush(edge), 1.0));
    p.drawPath(path);
}


GlassButton::GlassButton(const QString &text, Kind kind, QWidget *parent) : QPushButton(text, parent), m_kind(kind)
{
    setCursor(Qt::PointingHandCursor);
    setFocusPolicy(Qt::StrongFocus);
    setMinimumHeight(kind == Round ? 46 : 44);
    if (kind == Round) setFixedSize(46, 46);
    m_spring.setInterval(16);
    connect(&m_spring, &QTimer::timeout, this, [this] { spring(); });
}

QSize GlassButton::sizeHint() const
{
    if (m_kind == Round) return {46, 46};
    const int w = fontMetrics().horizontalAdvance(text()) + (m_hasIcon ? 80 : 56);
    return {std::max(w, 120), 44};
}

void GlassButton::enterEvent(QEnterEvent *e)
{
    auto *a = new QPropertyAnimation(this, "hoverLevel", this);
    a->setDuration(160); a->setEndValue(1.0); a->start(QAbstractAnimation::DeleteWhenStopped);
    QPushButton::enterEvent(e);
}
void GlassButton::leaveEvent(QEvent *e)
{
    auto *a = new QPropertyAnimation(this, "hoverLevel", this);
    a->setDuration(220); a->setEndValue(0.0); a->start(QAbstractAnimation::DeleteWhenStopped);
    QPushButton::leaveEvent(e);
}

void GlassButton::spring()
{
    const qreal dt = 0.016, k = 420, c = 13;
    m_pullV += ((m_aim - m_pull) * k - m_pullV * c) * dt; m_pull += m_pullV * dt;
    m_pV += ((m_pAim - m_p) * k - m_pV * c) * dt; m_p += m_pV * dt;
    if (!isDown() && std::abs(m_p - 1) < 0.0008 && m_pull.manhattanLength() < 0.0015 && std::abs(m_pV) < 0.01) { m_p = 1; m_pull = {}; m_pullV = {}; m_pV = 0; m_spring.stop(); }
    update();
}
void GlassButton::mousePressEvent(QMouseEvent *e) { m_pAim = 0.93; m_spring.start(); QPushButton::mousePressEvent(e); }
void GlassButton::mouseMoveEvent(QMouseEvent *e)
{
    if (e->buttons() & Qt::LeftButton) {
        const QPointF d = e->position() - QPointF(width() / 2.0, height() / 2.0);
        const auto soft = [](qreal v, qreal s) { const qreal o = std::max(0.0, std::abs(v) - s * 0.35); return (v < 0 ? -o : o) / (s + o) * 0.22; };
        m_aim = {soft(d.x(), width()), soft(d.y(), height())};
    }
    QPushButton::mouseMoveEvent(e);
}
void GlassButton::mouseReleaseEvent(QMouseEvent *e) { m_pAim = 1; m_aim = {}; m_spring.start(); QPushButton::mouseReleaseEvent(e); }

void GlassButton::paintEvent(QPaintEvent *)
{
    QPainter p(this);
    p.translate(width() / 2.0 + m_pull.x() * 14, height() / 2.0 + m_pull.y() * 10);
    p.scale(m_p * (1 + std::abs(m_pull.x()) * 0.5 - std::abs(m_pull.y()) * 0.4) * 0.97, m_p * (1 + std::abs(m_pull.y()) * 0.5 - std::abs(m_pull.x()) * 0.4) * 0.95);
    p.translate(-width() / 2.0, -height() / 2.0);
    p.setRenderHint(QPainter::Antialiasing, true);
    p.setRenderHint(QPainter::TextAntialiasing, true);
    const QRectF r = QRectF(rect()).adjusted(1, 1, -1, -1);
    const qreal rad = (m_kind == Round) ? r.width() / 2 : r.height() / 2;
    QPainterPath path; path.addRoundedRect(r, rad, rad);
    QColor top, bottom, border; QColor fg = Qt::white;
    switch (m_kind) {
    case Primary: top = QColor(70, 140, 255); bottom = QColor(30, 90, 235); border = QColor(255, 255, 255, 110); break;
    case Danger:  top = QColor(255, 105, 97); bottom = QColor(225, 55, 55); border = QColor(255, 255, 255, 100); break;
    default:      top = QColor(255, 255, 255, 38); bottom = QColor(255, 255, 255, 20); border = QColor(255, 255, 255, 60); break;
    }
    if (!isEnabled()) { top.setAlpha(top.alpha() / 3); bottom.setAlpha(bottom.alpha() / 3); fg.setAlpha(90); border.setAlpha(25); }
    QLinearGradient g(0, r.top(), 0, r.bottom());
    g.setColorAt(0, top.lighter(100 + int(18 * m_hover))); g.setColorAt(1, bottom.lighter(100 + int(12 * m_hover)));
    p.fillPath(path, g);
    p.save(); p.setClipPath(path);
    QLinearGradient sheen(0, r.top(), 0, r.top() + r.height() * 0.5);
    sheen.setColorAt(0, QColor(255, 255, 255, 55)); sheen.setColorAt(1, QColor(255, 255, 255, 0));
    p.fillRect(QRectF(r.left(), r.top(), r.width(), r.height() * 0.5), sheen);
    p.restore();
    p.setPen(QPen(border, 1.0)); p.drawPath(path);
    if (hasFocus()) { p.setPen(QPen(QColor(140, 190, 255, 200), 2.0)); p.drawPath(path); }
    if (isDown()) p.fillPath(path, QColor(0, 0, 0, 40));

    if (m_kind == Round) {
        drawGlassIcon(p, m_icon, QRectF(r.center().x() - 11, r.center().y() - 11, 22, 22), fg);
    } else {
        QRectF tr = r;
        if (m_hasIcon) {
            p.save();
            if (m_flip) { p.translate(r.left() + 25, 0); p.scale(-1, 1); p.translate(-(r.left() + 25), 0); }
            drawGlassIcon(p, m_icon, QRectF(r.left() + 16, r.center().y() - 9, 18, 18), fg);
            p.restore(); tr.setLeft(r.left() + 38);
        }
        p.setPen(fg);
        QFont f = font(); f.setWeight(QFont::DemiBold); p.setFont(f);
        p.drawText(tr, Qt::AlignCenter, text());
    }
}


GlassProgressBar::GlassProgressBar(QWidget *parent) : QWidget(parent)
{
    setMinimumHeight(18);
    m_timer.setInterval(30);
    connect(&m_timer, &QTimer::timeout, this, [this] { m_shine += 0.012; if (m_shine > 1.4) m_shine = -0.4; update(); });
    m_timer.start();
}

void GlassProgressBar::setValue(int v)
{
    v = std::clamp(v, 0, 100);
    m_value = v;
    auto *a = new QPropertyAnimation(this, "shown", this);
    a->setDuration(350); a->setEasingCurve(QEasingCurve::OutCubic); a->setEndValue(double(v)); a->start(QAbstractAnimation::DeleteWhenStopped);
}

void GlassProgressBar::paintEvent(QPaintEvent *)
{
    QPainter p(this);
    p.setRenderHint(QPainter::Antialiasing, true);
    const QRectF r = QRectF(rect()).adjusted(1, 1, -1, -1);
    const qreal rad = r.height() / 2;
    QPainterPath track; track.addRoundedRect(r, rad, rad);
    p.fillPath(track, QColor(255, 255, 255, 28));
    p.setPen(QPen(QColor(255, 255, 255, 45), 1)); p.drawPath(track);
    const qreal w = std::max(r.height(), r.width() * m_shown / 100.0);
    if (m_shown <= 0.01) return;
    const QRectF fr(r.left(), r.top(), std::min(w, r.width()), r.height());
    QPainterPath fill; fill.addRoundedRect(fr, rad, rad);
    QLinearGradient g(fr.left(), 0, fr.right(), 0);
    g.setColorAt(0, QColor(60, 150, 255)); g.setColorAt(1, QColor(110, 90, 255));
    p.fillPath(fill, g);
    p.save(); p.setClipPath(fill);
    QLinearGradient top(0, fr.top(), 0, fr.bottom());
    top.setColorAt(0, QColor(255, 255, 255, 90)); top.setColorAt(0.5, QColor(255, 255, 255, 10)); top.setColorAt(1, QColor(0, 0, 0, 30));
    p.fillRect(fr, top);
    const qreal sx = fr.left() + fr.width() * m_shine;
    QLinearGradient sh(sx - 40, 0, sx + 40, 0);
    sh.setColorAt(0, QColor(255, 255, 255, 0)); sh.setColorAt(0.5, QColor(255, 255, 255, 110)); sh.setColorAt(1, QColor(255, 255, 255, 0));
    p.fillRect(fr, sh);
    p.restore();
}


GlassSwitch::GlassSwitch(QWidget *parent) : QWidget(parent)
{
    setCursor(Qt::PointingHandCursor);
    setFixedSize(54, 30);
}

void GlassSwitch::setChecked(bool c, bool animate)
{
    if (m_checked == c && !animate) return;
    m_checked = c;
    if (animate) {
        auto *a = new QPropertyAnimation(this, "knob", this);
        a->setDuration(200); a->setEasingCurve(QEasingCurve::OutCubic); a->setEndValue(c ? 1.0 : 0.0); a->start(QAbstractAnimation::DeleteWhenStopped);
    } else { m_knob = c ? 1.0 : 0.0; update(); }
}

void GlassSwitch::mouseReleaseEvent(QMouseEvent *e)
{
    if (e->button() == Qt::LeftButton && rect().contains(e->position().toPoint())) { setChecked(!m_checked); emit toggled(m_checked); }
}

void GlassSwitch::paintEvent(QPaintEvent *)
{
    QPainter p(this);
    p.setRenderHint(QPainter::Antialiasing, true);
    const QRectF r = QRectF(rect()).adjusted(1, 1, -1, -1);
    QPainterPath path; path.addRoundedRect(r, r.height() / 2, r.height() / 2);
    QColor off(255, 255, 255, 40), on(48, 209, 88);
    QColor c(int(off.red() + (on.red() - off.red()) * m_knob), int(off.green() + (on.green() - off.green()) * m_knob),
             int(off.blue() + (on.blue() - off.blue()) * m_knob), int(off.alpha() + (255 - off.alpha()) * m_knob));
    p.fillPath(path, c);
    p.setPen(QPen(QColor(255, 255, 255, 60), 1)); p.drawPath(path);
    const qreal d = r.height() - 6;
    const qreal x = r.left() + 3 + (r.width() - d - 6) * m_knob;
    QRadialGradient g(QPointF(x + d / 2, r.top() + 3 + d * 0.35), d);
    g.setColorAt(0, QColor(255, 255, 255)); g.setColorAt(1, QColor(225, 230, 240));
    p.setBrush(g); p.setPen(Qt::NoPen);
    p.drawEllipse(QRectF(x, r.top() + 3, d, d));
}


ChoiceCard::ChoiceCard(GlassIcon icon, QWidget *parent) : QWidget(parent), m_icon(icon)
{
    setCursor(Qt::PointingHandCursor);
    setMinimumSize(260, 150);
    setAttribute(Qt::WA_Hover, true);
}

void ChoiceCard::setTexts(const QString &title, const QString &subtitle, const QString &badge)
{
    m_title = title; m_subtitle = subtitle; m_badge = badge; update();
}

void ChoiceCard::setSelected(bool s)
{
    if (m_selected == s) return;
    m_selected = s;
    auto *a = new QPropertyAnimation(this, "glow", this);
    a->setDuration(220); a->setEndValue(s ? 1.0 : 0.0); a->start(QAbstractAnimation::DeleteWhenStopped);
}

void ChoiceCard::enterEvent(QEnterEvent *) { m_hovered = true; update(); }
void ChoiceCard::leaveEvent(QEvent *) { m_hovered = false; update(); }
void ChoiceCard::mouseReleaseEvent(QMouseEvent *e)
{
    if (e->button() == Qt::LeftButton && rect().contains(e->position().toPoint())) emit clicked();
}

void ChoiceCard::paintEvent(QPaintEvent *)
{
    QPainter p(this);
    p.setRenderHint(QPainter::Antialiasing, true);
    p.setRenderHint(QPainter::TextAntialiasing, true);
    const QRectF r = QRectF(rect()).adjusted(2, 2, -2, -2);
    QPainterPath path; path.addRoundedRect(r, 18, 18);
    p.fillPath(path, QColor(255, 255, 255, int(16 + 12 * (m_hovered ? 1 : 0) + 18 * m_glow)));
    if (m_glow > 0.01) {
        QRadialGradient g(r.center().x(), r.top(), r.width() * 0.8);
        g.setColorAt(0, QColor(80, 150, 255, int(70 * m_glow))); g.setColorAt(1, QColor(80, 150, 255, 0));
        p.save(); p.setClipPath(path); p.fillRect(r, g); p.restore();
    }
    QColor border = m_selected ? QColor(110, 170, 255, 230) : QColor(255, 255, 255, m_hovered ? 90 : 55);
    p.setPen(QPen(border, m_selected ? 2.0 : 1.0)); p.drawPath(path);

    const qreal isz = 56;
    drawGlassIcon(p, m_icon, QRectF(r.left() + 20, r.top() + 20, isz, isz), m_selected ? QColor(140, 195, 255) : QColor(235, 240, 250));
    const qreal tx = r.left() + 20 + isz + 16;
    p.setPen(Qt::white);
    QFont tf = font(); tf.setPointSizeF(tf.pointSizeF() + 3); tf.setWeight(QFont::DemiBold); p.setFont(tf);
    const QRectF titleRect(tx, r.top() + 18, r.right() - tx - 14, 34);
    p.drawText(titleRect, Qt::AlignLeft | Qt::AlignVCenter, p.fontMetrics().elidedText(m_title, Qt::ElideRight, int(titleRect.width())));
    QFont sf = font(); sf.setPointSizeF(sf.pointSizeF() - 0.5); p.setFont(sf);
    p.setPen(QColor(255, 255, 255, 165));
    p.drawText(QRectF(tx, r.top() + 54, r.right() - tx - 14, r.height() - 64), Qt::AlignLeft | Qt::AlignTop | Qt::TextWordWrap, m_subtitle);
    if (!m_badge.isEmpty()) {
        QFont bf = font(); bf.setPointSizeF(bf.pointSizeF() - 1.5); bf.setWeight(QFont::DemiBold); p.setFont(bf);
        const int bw = p.fontMetrics().horizontalAdvance(m_badge) + 20;
        const QRectF br(r.right() - bw - 12, r.bottom() - 34, bw, 22);
        QPainterPath bp; bp.addRoundedRect(br, 11, 11);
        p.fillPath(bp, QColor(48, 209, 88, 60)); p.setPen(QColor(140, 235, 165)); p.drawText(br, Qt::AlignCenter, m_badge);
    }
}


IconCanvas::IconCanvas(GlassIcon icon, const QColor &color, QWidget *parent) : QWidget(parent), m_icon(icon), m_color(color)
{
    setAttribute(Qt::WA_TranslucentBackground);
}

void IconCanvas::animateIn()
{
    auto *a = new QPropertyAnimation(this, "progress", this);
    a->setDuration(900); a->setStartValue(0.0); a->setEndValue(1.0); a->setEasingCurve(QEasingCurve::InOutCubic);
    a->start(QAbstractAnimation::DeleteWhenStopped);
}

void IconCanvas::paintEvent(QPaintEvent *)
{
    QPainter p(this);
    drawGlassIcon(p, m_icon, QRectF(rect()).adjusted(2, 2, -2, -2), m_color, m_progress);
}


FadeStack::FadeStack(QWidget *parent) : QStackedWidget(parent) {}

void FadeStack::fadeTo(int index, int direction)
{
    if (index == currentIndex() || index < 0 || index >= count()) return;
    if (m_busy) { setCurrentIndex(index); return; }
    QWidget *from = currentWidget();
    QWidget *to = widget(index);
    m_busy = true;
    auto *effOut = new QGraphicsOpacityEffect(from); from->setGraphicsEffect(effOut);
    auto *effIn = new QGraphicsOpacityEffect(to); to->setGraphicsEffect(effIn);
    effIn->setOpacity(0.0);
    to->setGeometry(0, 0, width(), height());
    to->show(); to->raise();
    const int shift = 36 * direction;
    auto *group = new QParallelAnimationGroup(this);
    auto *fo = new QPropertyAnimation(effOut, "opacity"); fo->setDuration(260); fo->setStartValue(1.0); fo->setEndValue(0.0);
    auto *fi = new QPropertyAnimation(effIn, "opacity"); fi->setDuration(340); fi->setStartValue(0.0); fi->setEndValue(1.0);
    auto *so = new QPropertyAnimation(from, "pos"); so->setDuration(300); so->setStartValue(QPoint(0, 0)); so->setEndValue(QPoint(-shift, 0)); so->setEasingCurve(QEasingCurve::InCubic);
    auto *si = new QPropertyAnimation(to, "pos"); si->setDuration(380); si->setStartValue(QPoint(shift, 0)); si->setEndValue(QPoint(0, 0)); si->setEasingCurve(QEasingCurve::OutCubic);
    group->addAnimation(fo); group->addAnimation(fi); group->addAnimation(so); group->addAnimation(si);
    connect(group, &QParallelAnimationGroup::finished, this, [this, from, to, index, group] {
        setCurrentIndex(index);
        from->setGraphicsEffect(nullptr); to->setGraphicsEffect(nullptr);
        from->move(0, 0); to->move(0, 0);
        m_busy = false;
        group->deleteLater();
    });
    group->start();
}

void fadeWidget(QWidget *w, bool on, int ms)
{
    const bool was = w->property("fadeOn").isValid() ? w->property("fadeOn").toBool() : !w->isHidden();
    if (was == on) return;
    w->setProperty("fadeOn", on);
    auto *e = new QGraphicsOpacityEffect(w);
    e->setOpacity(on ? 0.0 : 1.0);
    w->setGraphicsEffect(e);
    if (on) w->show();
    auto *a = new QPropertyAnimation(e, "opacity", e);
    a->setDuration(ms); a->setStartValue(on ? 0.0 : 1.0); a->setEndValue(on ? 1.0 : 0.0); a->setEasingCurve(QEasingCurve::InOutQuad);
    QObject::connect(a, &QPropertyAnimation::finished, w, [w, on] { if (!on) w->hide(); QTimer::singleShot(0, w, [w] { w->setGraphicsEffect(nullptr); }); });
    a->start();
}
