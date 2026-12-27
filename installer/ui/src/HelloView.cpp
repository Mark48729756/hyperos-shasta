#include "HelloView.hpp"
#include "HelloPaths.hpp"

#include <QFile>
#include <QImageReader>
#include <QPaintEvent>
#include <QPainter>
#include <algorithm>
#include <cmath>
#include <thread>

namespace {
constexpr float kFar = 1e4f;
float smooth01(float t) { t = std::clamp(t, 0.f, 1.f); return t * t * (3 - 2 * t); }
float easeInOut(float t) { t = std::clamp(t, 0.f, 1.f); return 0.5f - 0.5f * std::cos(t * float(M_PI)); }

template<class F> void parallelRows(int y0, int y1, F &&f)
{
    const int n = std::clamp(int(std::thread::hardware_concurrency()), 1, 6), h = y1 - y0;
    if (n == 1 || h < 40) { f(y0, y1); return; }
    std::vector<std::thread> t;
    for (int i = 1; i < n; ++i) t.emplace_back([&, i] { f(y0 + h * i / n, y0 + h * (i + 1) / n); });
    f(y0, y0 + h / n);
    for (auto &x : t) x.join();
}
}

const QImage &helloWallpaper(const QSize &size, bool blurred)
{
    static QImage sharp, soft;
    if (sharp.size() != size && !size.isEmpty()) {
        QImage src;
        for (const char *f : {"/usr/share/wallpapers/HyperWave-Ember/contents/images/3840x2160.jpg", "/usr/share/sddm/themes/hyperos/background.jpg"}) {
            QImageReader r(QString::fromLatin1(f));
            const QSize full = r.size();
            if (full.isValid()) r.setScaledSize(full.scaled(size, Qt::KeepAspectRatioByExpanding));
            src = r.read();
            if (!src.isNull()) break;
        }
        sharp = QImage(size, QImage::Format_RGB32);
        QPainter p(&sharp);
        if (src.isNull()) {
            QLinearGradient g(0, 0, size.width(), size.height());
            g.setColorAt(0, QColor(38, 110, 150)); g.setColorAt(0.5, QColor(70, 160, 150)); g.setColorAt(1, QColor(24, 60, 110));
            p.fillRect(sharp.rect(), g);
        } else {
            p.drawImage((size.width() - src.width()) / 2, (size.height() - src.height()) / 2, src);
        }
        p.end();
        QImage s = sharp;
        for (int d : {2, 4, 8, 16, 32}) s = s.scaled(std::max(1, size.width() / d), std::max(1, size.height() / d), Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
        for (int d : {16, 8, 4, 2, 1}) s = s.scaled(std::max(1, size.width() / d), std::max(1, size.height() / d), Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
        soft = s.convertToFormat(QImage::Format_RGB32);
    }
    return blurred ? soft : sharp;
}

HelloView::HelloView(const QString &lang, bool once, QWidget *parent) : QWidget(parent), m_once(once)
{
    setObjectName(QStringLiteral("hello"));
    setAttribute(Qt::WA_OpaquePaintEvent);
    const auto &w = helloWords();
    for (size_t i = 0; i < w.size(); ++i) if (lang == QLatin1String(w[i].lang)) m_word = int(i);
    for (const char *f : {"/usr/share/plymouth/themes/hyperos/logo.png", "/usr/share/hyperos/logo.png"})
        if (m_logo.isNull() && QFile::exists(QString::fromLatin1(f))) m_logo.load(QString::fromLatin1(f));
    m_timer.setTimerType(Qt::PreciseTimer);
    connect(&m_timer, &QTimer::timeout, this, [this] { tick(); });
    m_timer.start(16);
    m_life.start();
    enter(Splash);
}

void HelloView::skipIntro() { m_black = 0; m_morph = 1; enter(Write); }

void HelloView::enter(Phase p)
{
    m_phase = p;
    m_clock.start();
    m_timer.setInterval(p == Hold ? 40 : 16);
}

void HelloView::resizeEvent(QResizeEvent *)
{
    const int w = std::min(int(width() * 0.92), 1500), h = std::min(int(height() * 0.62), 760);
    m_area = QRect((width() - w) / 2, int(height() * 0.44) - h / 2, w, h);
    m_dist.assign(size_t(w) * h, kFar);
    m_field.assign(size_t(w) * h, kFar);
    m_glass = QImage(w, h, QImage::Format_ARGB32_Premultiplied);
    m_glass.fill(Qt::transparent);
    helloWallpaper(size());
    m_logoAt = {float(width() / 2 - m_area.x()), float(height() * 0.42 - m_area.y())};
    layoutWord(m_word);
    if (m_phase == Hold || m_phase == Melt) extendTo(m_total);
    update();
}

void HelloView::layoutWord(int index)
{
    m_word = index;
    const HelloWord &w = helloWords()[size_t(index)];
    float x0 = kFar, x1 = -kFar;
    for (const auto &s : w.strokes)
        for (size_t i = 0; i + 1 < s.xy.size(); i += 2) { x0 = std::min(x0, s.xy[i] / 1000.f); x1 = std::max(x1, s.xy[i] / 1000.f); }
    const float unit = std::min(m_area.height() * 0.145f, m_area.width() * 0.6f / (x1 - x0));
    const float ox = m_area.width() / 2.f - (x0 + x1) / 2 * unit, base = m_area.height() * 0.60f;
    m_strokes.clear();
    m_total = 0;
    for (const auto &s : w.strokes) {
        std::vector<Pt> v;
        for (size_t i = 0; i + 1 < s.xy.size(); i += 2) {
            v.push_back({ox + s.xy[i] / 1000.f * unit, base - s.xy[i + 1] / 1000.f * unit});
            if (v.size() > 1) m_total += std::hypot(v.back().x - v[v.size() - 2].x, v.back().y - v[v.size() - 2].y);
        }
        if (v.size() == 1) v.push_back({v[0].x + 0.5f, v[0].y});
        m_strokes.push_back(std::move(v));
    }
    m_tube = m_radius = std::max(4.f, unit * 0.078f);
    std::fill(m_dist.begin(), m_dist.end(), kFar);
    m_si = m_pi = 0; m_segDone = 0; m_done = 0;
    m_tip = m_strokes[0][0];
    m_box = QRect();
}

void HelloView::stamp(const Pt &a, const Pt &b)
{
    const float reach = m_tube * 3.4f + 6;
    const int W = m_area.width(), H = m_area.height();
    const int x0 = std::max(0, int(std::min(a.x, b.x) - reach)), x1 = std::min(W - 1, int(std::max(a.x, b.x) + reach));
    const int y0 = std::max(0, int(std::min(a.y, b.y) - reach)), y1 = std::min(H - 1, int(std::max(a.y, b.y) + reach));
    const float dx = b.x - a.x, dy = b.y - a.y, l2 = std::max(1e-6f, dx * dx + dy * dy);
    for (int y = y0; y <= y1; ++y) {
        float *row = &m_dist[size_t(y) * W];
        for (int x = x0; x <= x1; ++x) {
            const float px = x + 0.5f - a.x, py = y + 0.5f - a.y, t = std::clamp((px * dx + py * dy) / l2, 0.f, 1.f);
            const float ex = px - t * dx, ey = py - t * dy, d = ex * ex + ey * ey;
            if (d < row[x] * row[x]) row[x] = std::sqrt(d);
        }
    }
    m_box |= QRect(QPoint(x0, y0), QPoint(x1, y1));
}

void HelloView::extendTo(float len)
{
    while (m_done < len && m_si < m_strokes.size()) {
        const auto &s = m_strokes[m_si];
        if (m_pi + 1 >= s.size()) { ++m_si; m_pi = 0; m_segDone = 0; if (m_si < m_strokes.size()) m_tip = m_strokes[m_si][0]; continue; }
        const Pt a = s[m_pi], b = s[m_pi + 1];
        const float seg = std::hypot(b.x - a.x, b.y - a.y), left = seg - m_segDone, take = std::min(left, len - m_done);
        const float k = seg > 0 ? (m_segDone + take) / seg : 1;
        const Pt to{a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k};
        stamp(m_tip, to);
        m_tip = to; m_done += take; m_segDone += take;
        if (take >= left - 1e-4f) { ++m_pi; m_segDone = 0; }
        if (take <= 0) break;
    }
}

void HelloView::tick()
{
    if (m_area.isEmpty() || !isVisible() || !m_seen) return;
    const float t = m_clock.elapsed() / 1000.f;
    switch (m_phase) {
    case Splash:
        if (!m_live && (window()->isActiveWindow() || t > 1.6f)) { m_live = true; m_clock.start(); break; }
        if (m_live && t > 0.45f) enter(Morph);
        break;
    case Morph:
        m_morph = std::min(1.f, t / 1.15f);
        m_black = 1 - smooth01((t - 0.35f) / 1.3f);
        m_drop = m_tube * 2.6f * smooth01((m_morph - 0.35f) / 0.4f);
        if (m_morph >= 1) enter(Write);
        break;
    case Write: {
        if (m_black > 0) m_black = std::max(0.f, m_black - 0.03f);
        const float dur = std::clamp(0.6f + m_total / m_tube * 0.0098f, 1.2f, 2.9f), k = std::min(1.f, t / dur);
        extendTo(m_total * easeInOut(k) + (k >= 1 ? 1.f : 0.f));
        m_drop = m_tube * (m_firstDone ? 1.75f : 2.6f - 0.85f * smooth01(k * 5)) * (1 - 0.43f * smooth01((k - 0.86f) / 0.14f));
        if (k >= 1) {
            m_drop = 0;
            enter(Hold);
            if (!m_firstDone) { m_firstDone = true; if (onFirst) onFirst(); }
        }
        break;
    }
    case Hold:
        if (t > (m_once ? 1.0f : 2.1f)) {
            if (m_once) { m_timer.stop(); if (onEnd) onEnd(); return; }
            enter(Melt);
        }
        break;
    case Melt: {
        const float k = std::min(1.f, t / 0.55f);
        m_radius = m_tube * (1 - k * k * 1.15f);
        if (k >= 1) {
            m_radius = 0;
            shade(); update(m_area);
            layoutWord((m_word + 1) % int(helloWords().size()));
            if (onWord) onWord(m_word);
            enter(Write);
            return;
        }
        break;
    }
    }
    shade();
    const bool whole = m_black > 0 || m_phase == Splash || m_phase == Morph;
    if (whole || m_wasWhole) update();
    else update(m_area);
    m_wasWhole = whole;
}

HelloView::Pt HelloView::morphPoint() const
{
    const float k = smooth01((m_morph - 0.42f) / 0.58f);
    return {m_logoAt.x + (m_tip.x - m_logoAt.x) * k, m_logoAt.y + (m_tip.y - m_logoAt.y) * k + std::sin(k * float(M_PI)) * m_tube * 5};
}

void HelloView::shade()
{
    const int W = m_area.width(), H = m_area.height();
    const float R = std::max(0.5f, m_tube);
    QRect box = m_box;
    Pt drop = m_tip;
    if (m_phase == Morph) drop = morphPoint();
    const float reach = R * 2.6f + 8;
    if (m_drop > 0.5f) box |= QRect(QPoint(int(drop.x - m_drop - reach), int(drop.y - m_drop - reach)), QPoint(int(drop.x + m_drop + reach), int(drop.y + m_drop + reach)));
    box &= QRect(2, 2, W - 4, H - 4);
    const QRect wipe = (m_shown | box) & m_glass.rect();
    uchar *bits = m_glass.bits();
    const qsizetype bpl = m_glass.bytesPerLine();
    for (int y = wipe.top(); y <= wipe.bottom(); ++y) std::fill_n(reinterpret_cast<QRgb *>(bits + y * bpl) + wipe.left(), wipe.width(), 0u);
    m_shown = box;
    if (box.isEmpty() || (m_radius <= 0.2f && m_drop < 0.5f)) return;

    const float rad = m_radius, dr = m_drop, k = R * 1.5f;
    const bool line = !m_box.isEmpty();
    parallelRows(box.top() - 1, box.bottom() + 2, [&](int y0, int y1) {
        for (int y = y0; y < y1; ++y) {
            const float *d = &m_dist[size_t(y) * W];
            float *f = &m_field[size_t(y) * W];
            for (int x = box.left() - 1; x <= box.right() + 1; ++x) {
                float v = line ? d[x] - rad : kFar;
                if (dr > 0.5f) {
                    const float c = std::hypot(x + 0.5f - drop.x, y + 0.5f - drop.y) - dr, h = std::max(k - std::abs(v - c), 0.f) / k;
                    v = std::min(v, c) - h * h * k * 0.25f;
                }
                f[x] = v;
            }
        }
    });

    const QImage &bg = helloWallpaper(size());
    const int bw = bg.width(), bh = bg.height(), ax = m_area.x(), ay = m_area.y();
    const float ang = m_life.elapsed() / 1000.f * 0.55f;
    float lx = -0.62f + 0.28f * std::sin(ang), ly = -0.66f + 0.16f * std::cos(ang * 0.8f), lz = 0.5f;
    { const float l = std::sqrt(lx * lx + ly * ly + lz * lz); lx /= l; ly /= l; lz /= l; }
    float hx = lx, hy = ly, hz = lz + 1; { const float l = std::sqrt(hx * hx + hy * hy + hz * hz); hx /= l; hy /= l; hz /= l; }
    float gx2 = -lx, gy2 = -ly, gz2 = lz + 1; { const float l = std::sqrt(gx2 * gx2 + gy2 * gy2 + gz2 * gz2); gx2 /= l; gy2 /= l; gz2 /= l; }
    const int sh = std::max(3, int(R * 0.55f));
    parallelRows(box.top(), box.bottom() + 1, [&](int y0, int y1) {
        for (int y = y0; y < y1; ++y) {
            const float *f = &m_field[size_t(y) * W];
            const float *fs = &m_field[size_t(std::max(box.top(), y - sh)) * W];
            QRgb *out = reinterpret_cast<QRgb *>(bits + y * bpl);
            for (int x = box.left(); x <= box.right(); ++x) {
                const float d = f[x];
                const float s = 1 - std::clamp((fs[x] + R * 0.4f) / (R * 1.9f), 0.f, 1.f);
                float shadow = 0.34f * s * s;
                if (d > 0.5f) { if (shadow > 0.004f) out[x] = qRgba(0, 0, 0, int(shadow * 255)); continue; }
                const float aa = std::clamp(0.5f - d, 0.f, 1.f);
                float nx = f[x + 1] - f[x - 1], ny = m_field[size_t(y + 1) * W + x] - m_field[size_t(y - 1) * W + x];
                const float nl = std::sqrt(nx * nx + ny * ny);
                if (nl > 1e-4f) { nx /= nl; ny /= nl; }
                const float u = (1 - std::clamp(-d / R, 0.f, 1.f)) * std::clamp((nl - 0.5f) / 1.1f, 0.f, 1.f), nz = std::sqrt(std::max(0.f, 1 - u * u)), px = nx * u, py = ny * u;
                const float bend = u * u * R * 2.1f;
                auto at = [&](float mul) {
                    const int sx = std::clamp(int(ax + x - nx * bend * mul), 0, bw - 1), sy = std::clamp(int(ay + y - ny * bend * mul), 0, bh - 1);
                    return reinterpret_cast<const QRgb *>(bg.constScanLine(sy))[sx];
                };
                float r = qRed(at(1.12f)), g = qGreen(at(1.f)), b = qBlue(at(0.88f));
                const float body = 0.30f + 0.16f * nz;
                r += (255 - r) * body; g += (255 - g) * body; b += (255 - b) * body;
                const float s1 = std::pow(std::max(0.f, px * hx + py * hy + nz * hz), 46.f), s2 = std::pow(std::max(0.f, px * gx2 + py * gy2 + nz * gz2), 30.f) * 0.4f;
                const float rim = std::pow(1 - nz, 2.2f), lit = std::max(0.f, nx * lx + ny * ly), dark = std::max(0.f, -(nx * lx + ny * ly));
                const float add = 255 * (s1 * 0.95f + s2 + rim * (0.16f + 0.55f * lit)), mul = 1 - 0.30f * dark * u * u;
                r = std::min(255.f, r * mul + add); g = std::min(255.f, g * mul + add); b = std::min(255.f, b * mul + add);
                const float a = aa + shadow * (1 - aa);
                out[x] = qRgba(int(r * aa), int(g * aa), int(b * aa), int(a * 255 + 0.5f));
            }
        }
    });
}

void HelloView::paintEvent(QPaintEvent *e)
{
    if (!m_seen) { m_seen = true; m_clock.start(); m_life.start(); }
    QPainter p(this);
    const QRect r = e->rect();
    if (m_black < 1) p.drawImage(r, helloWallpaper(size()), r);
    if (m_black > 0) p.fillRect(r, QColor(0, 0, 0, int(m_black * 255)));
    p.drawImage(m_area.topLeft(), m_glass);
    if (m_phase <= Morph && !m_logo.isNull()) {
        const float k = m_phase == Morph ? m_morph : 0, e2 = k * k * (3 - 2 * k), side = height() * 0.20f * (1 - 0.86f * e2);
        p.setRenderHint(QPainter::SmoothPixmapTransform);
        p.setOpacity(1 - smooth01((k - 0.45f) / 0.35f));
        const Pt c = k > 0 ? morphPoint() : m_logoAt;
        p.translate(m_area.x() + c.x, m_area.y() + c.y);
        p.rotate(420 * e2 * e2);
        p.drawPixmap(QRectF(-side / 2, -side / 2, side, side), m_logo, QRectF(m_logo.rect()));
    }
}