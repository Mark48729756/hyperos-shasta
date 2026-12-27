/*
    SPDX-FileCopyrightText: 2026 Embededly Inc.
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "hyperdockglass.h"

#include "core/rendertarget.h"
#include "core/renderviewport.h"
#include "effect/effecthandler.h"
#include "scene/scene.h"            // RenderView (KWin 6.6)
#include "effect/effectwindow.h"
#include "opengl/glframebuffer.h"
#include "opengl/glshader.h"
#include "opengl/glshadermanager.h"
#include "opengl/gltexture.h"
#include "opengl/glutils.h"

#include <KConfigGroup>
#include <KSharedConfig>
#include <QElapsedTimer>
#include <QFile>
#include <QImage>
#include <QGuiApplication>
#include <QMatrix4x4>
#include <QPalette>
#include <QDir>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>

#include <QVector2D>
#include <epoxy/gl.h>
#include <cmath>
#include <utility>

// KWin 6.5+ passes a Region in device coordinates, earlier versions a QRegion
#if KWIN_EFFECT_API_VERSION >= 237
#define HDG_PAINT(d) (d).devicePaint
#else
#define HDG_PAINT(d) (d).paint
#endif

#if KWIN_EFFECT_API_VERSION >= 237 && KWIN_PLUGIN_VERSION_NUM >= QT_VERSION_CHECK(6, 7, 80)
#define HDG_DONE(call) return call
#else
#define HDG_DONE(call) do { call; return; } while (0)
#endif

// Y axis direction when rendering into our own textures
#define HDG_FLIP false

namespace KWin
{

static QString runtimeDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
}

static QRect deviceRect(RenderView *view, const QRectF &g)
{
    const QRectF vp = view->viewport();
    const qreal s = view->scale();
    return QRectF((g.x() - vp.x()) * s, (g.y() - vp.y()) * s, g.width() * s, g.height() * s).toAlignedRect();
}

static QString shelf(const EffectWindow *w, const QString &key);

HyperDockGlassEffect::HyperDockGlassEffect()
{
    reconfigure(ReconfigureAll);
    loadShader();
    // Clients replace the file atomically (rename), so watch the directory. No polling.
    m_watcher.addPath(runtimeDir());
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &HyperDockGlassEffect::loadPlates);
    connect(effects, &EffectsHandler::windowAdded, this, &HyperDockGlassEffect::claimAnimations);
    connect(effects, &EffectsHandler::windowAdded, this, &HyperDockGlassEffect::opened);
    connect(effects, &EffectsHandler::windowClosed, this, &HyperDockGlassEffect::closed);
    connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) {
        if (const auto it = m_backdrops.find(shelf(w, QStringLiteral("konsole"))); it != m_backdrops.end()) {
            effects->makeOpenGLContextCurrent();
            m_backdrops.erase(it);
        }
        m_areas.remove(w); m_asked.remove(w); m_above.remove(w); m_dirty.remove(w); m_own.remove(w); m_wob.erase(w); touchAll(); });
    // The window set changed, so the content behind the glass may have changed too
    connect(effects, &EffectsHandler::windowAdded, this, &HyperDockGlassEffect::touchAll);
    connect(effects, &EffectsHandler::windowClosed, this, &HyperDockGlassEffect::touchAll);
    connect(effects, &EffectsHandler::stackingOrderChanged, this, &HyperDockGlassEffect::touchAll);
    connect(effects, &EffectsHandler::desktopChanged, this, &HyperDockGlassEffect::touchAll);
    m_later.setSingleShot(true);
    connect(&m_later, &QTimer::timeout, this, [this] {
        for (auto it = m_areas.cbegin(); it != m_areas.cend(); ++it) {
            if (m_dirty.contains(it.key())) {
                effects->addRepaint(it.value().toAlignedRect());
            }
        }
    });
    loadPlates();
    QFile::remove(runtimeDir() + QStringLiteral("/hyperos-theme-hold"));
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &HyperDockGlassEffect::themeSignal);
    m_themeGuard.setSingleShot(true);
    connect(&m_themeGuard, &QTimer::timeout, this, [this] {  // The theme switcher never reported completion: do not leave the screen frozen
        QFile::remove(runtimeDir() + QStringLiteral("/hyperos-theme-hold"));
        themeSignal();
    });
    setVertexSnappingMode(RenderGeometry::VertexSnappingMode::None);
}

HyperDockGlassEffect::~HyperDockGlassEffect()
{
    const auto last = std::exchange(m_wob, {});  // release closing windows while the effect is still intact
    effects->makeOpenGLContextCurrent();
    m_backdrops.clear();
    m_shader.reset();
    m_down.reset();
    m_up.reset();
    m_old.clear();
    m_veil.reset();
}

// hyper-appearance creates hyperos-theme-hold before switching the theme and removes it when repainting is done
void HyperDockGlassEffect::themeSignal()
{
    const bool hold = QFile::exists(runtimeDir() + QStringLiteral("/hyperos-theme-hold"));
    if (hold && m_theme == Theme::Idle && m_veil) {
        m_theme = Theme::Hold;
        m_open = 0;
        m_themeGuard.start(3000);
        effects->addRepaintFull();
    } else if (!hold && m_theme == Theme::Hold) {
        m_themeGuard.stop();
        m_theme = Theme::Reveal;
        m_themeTime = std::chrono::milliseconds(0);
        effects->addRepaintFull();
    }
}

void HyperDockGlassEffect::themeFrame(const RenderTarget &renderTarget, const RenderViewport &viewport, LogicalOutput *screen)
{
    if (m_theme == Theme::Idle) {
        m_old.clear();
        return;
    }
    const QRectF area(viewport.renderRect());
    const qreal s = viewport.scale();
    const QSize px(std::lround(area.width() * s), std::lround(area.height() * s));
    Level &old = m_old[screen];
    if (!old.tex) {
        if (m_theme != Theme::Hold) {
            return;
        }
        old.tex = GLTexture::allocate(GL_RGBA8, px);
        if (old.tex) {
            old.tex->setFilter(GL_LINEAR);
            old.tex->setWrapMode(GL_CLAMP_TO_EDGE);
            old.fbo = std::make_unique<GLFramebuffer>(old.tex.get());
        }
        if (!old.tex || !old.fbo->valid() || !old.fbo->blitFromRenderTarget(renderTarget, viewport, Rect(area.toAlignedRect()), Rect(QRect(QPoint(0, 0), px)))) {
            old = Level{};
        }
        return;  // the old look is still on screen
    }
    const auto ease = [](qreal t) { t = std::clamp(t, 0.0, 1.0); return t * t * (3 - 2 * t); };
    // Dark icons fading to white pass through the background colour; keep that moment short in the top bar
    const qreal bar = screen ? effects->clientArea(MaximizeArea, screen, effects->currentDesktop()).top() - area.top() : 0;
    ShaderManager::instance()->pushShader(m_veil.get());
    QMatrix4x4 m = viewport.projectionMatrix();
    m.translate(area.x() * s, area.y() * s);
    m_veil->setUniform(GLShader::Mat4Uniform::ModelViewProjectionMatrix, m);
    m_veil->setUniform("bar", float(std::clamp(bar / std::max(1.0, area.height()), 0.0, 0.2)));
    m_veil->setUniform("mixed", QVector2D(1 - ease(m_open), 1 - ease((m_open - 0.38) / 0.24)));
    const GLboolean blend = glIsEnabled(GL_BLEND);
    glEnable(GL_BLEND);
    glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
    old.tex->bind();
    old.tex->render(QSizeF(px));
    old.tex->unbind();
    if (!blend) {
        glDisable(GL_BLEND);
    }
    ShaderManager::instance()->popShader();
}

bool HyperDockGlassEffect::supported()
{
    return OffscreenEffect::supported();
}

QString HyperDockGlassEffect::glassKey(const EffectWindow *w)
{
    // The dock owns other windows as well (menu, dragged icon). Only the main one is glass; match it by title.
    static const std::pair<QLatin1String, QLatin1String> known[] = {
        {QLatin1String("hyperdock"), QLatin1String("HyperDock")},
        {QLatin1String("hypercontrol"), QLatin1String("HyperControl")},
        {QLatin1String("hyperspotlight"), QLatin1String("Spotlight")},
        {QLatin1String("hypershot"), QLatin1String("HyperShot")},
        {QLatin1String("hypermenu"), QLatin1String("HyperOS")},
        {QLatin1String("hypersettings"), QLatin1String()},
        {QLatin1String("hypermusic"), QLatin1String()},
        {QLatin1String("hyperphotos"), QLatin1String()},
        {QLatin1String("hyperstore"), QLatin1String()},
        {QLatin1String("hypernotes"), QLatin1String()},
        {QLatin1String("hyperword"), QLatin1String("\u0001")},  // main window only: the caption ends with HyperWord
        {QLatin1String("hyperfinder"), QLatin1String()},
        {QLatin1String("hyperdeb"), QLatin1String()},
        {QLatin1String("hyperinstaller"), QLatin1String()},
        {QLatin1String("hyperabout"), QLatin1String()},
        {QLatin1String("hypertasks"), QLatin1String()},
        {QLatin1String("hypergate"), QLatin1String()},
        {QLatin1String("hyperpdf"), QLatin1String()},
        {QLatin1String("hypercalc"), QLatin1String()},  // single window, any caption
    };
    const QString cls = w->windowClass();
    if (cls.contains(QLatin1String("konsole"), Qt::CaseInsensitive)) {  // Third-party client: derive the plate from the window itself
        return w->isNormalWindow() && !w->isDialog() ? QStringLiteral("konsole") : QString();
    }
    for (const auto &[key, title] : known) {
        if (cls.contains(key, Qt::CaseInsensitive) && (title.isEmpty() || w->caption() == title || (title == QLatin1String("\u0001") && w->caption().endsWith(QLatin1String("HyperWord")) && w->isNormalWindow()))) {
            return key;
        }
    }
    return QString();
}

void HyperDockGlassEffect::reconfigure(ReconfigureFlags)
{
    KSharedConfig::Ptr cfg = effects->config();
    cfg->reparseConfiguration();
    const KConfigGroup g(cfg, QStringLiteral("Effect-hyperdockglass"));
    m_strength = g.readEntry("Strength", 18.0);
    m_bevel = g.readEntry("Bevel", 22.0);
    m_blurPx = g.readEntry("BlurPx", 6.0);
    m_ior = g.readEntry("Ior", 1.5);
    m_dispersion = g.readEntry("Dispersion", 0.05);
    m_specular = g.readEntry("Specular", 1.0);
    m_saturation = g.readEntry("Saturation", 1.2);
    m_tintAlpha = g.readEntry("TintAlpha", 0.07);
    m_quality = std::clamp(g.readEntry("Quality", 2), 0, 2);
    m_density = std::clamp(g.readEntry("Density", 0.5), 0.0, 1.0);
    // Follow the settings of the stock wobbly windows effect
    const KConfigGroup wg(cfg, QStringLiteral("Effect-wobblywindows"));
    m_wobParams = WobblyParams::level(wg.readEntry("WobblynessLevel", 0));
    if (wg.readEntry("AdvancedMode", false) || wg.readEntry("Settings", QStringLiteral("Auto")) == QLatin1String("Custom")) {
        m_wobParams.stiffness = wg.readEntry("Stiffness", 15.0) / 100;
        m_wobParams.drag = wg.readEntry("Drag", 80.0) / 100;
        m_wobParams.moveFactor = wg.readEntry("MoveFactor", 10.0) / 100;
    }
    m_wobMove = wg.readEntry("MoveWobble", true);
    m_wobResize = wg.readEntry("ResizeWobble", true);
    touchAll();
    effects->addRepaintFull();
}

void HyperDockGlassEffect::loadShader()
{
#if KWIN_EFFECT_API_VERSION >= 237 && KWIN_PLUGIN_VERSION_NUM >= QT_VERSION_CHECK(6, 7, 0)
    const QString name = QStringLiteral("hyperdockglass_core.frag");
#else
    const QString name = QStringLiteral("hyperdockglass.frag");
#endif
    const QString path = QStandardPaths::locate(QStandardPaths::GenericDataLocation, QStringLiteral("kwin/shaders/") + name);
    m_shader = ShaderManager::instance()->generateShaderFromFile(ShaderTrait::MapTexture, QString(), path);
    if (m_shader && !m_shader->isValid()) {
        m_shader.reset();
    }
    const QString tail = name.contains(QLatin1String("_core")) ? QStringLiteral("_core.frag") : QStringLiteral(".frag");
    const auto pass = [&tail](const QString &n) {
        auto s = ShaderManager::instance()->generateShaderFromFile(ShaderTrait::MapTexture, QString(), QStandardPaths::locate(QStandardPaths::GenericDataLocation, QStringLiteral("kwin/shaders/") + n + tail));
        if (s && !s->isValid()) {
            s.reset();
        }
        return s;
    };
    m_down = pass(QStringLiteral("hyperglass_down"));
    m_up = pass(QStringLiteral("hyperglass_up"));
    m_veil = pass(QStringLiteral("hypertheme"));
    if (!m_shader) {
        qCritical() << "HyperDockGlass: failed to load shader" << path;
    }
}

void HyperDockGlassEffect::loadPlates()
{
    QHash<QString, Plate> next;
    for (const auto &key : {QStringLiteral("hyperdock"), QStringLiteral("hypercontrol"), QStringLiteral("hyperspotlight"), QStringLiteral("hypershot"), QStringLiteral("hypermenu"), QStringLiteral("hypersettings"), QStringLiteral("hypermusic"), QStringLiteral("hyperphotos"), QStringLiteral("hyperstore"), QStringLiteral("hypercalc"), QStringLiteral("hypernotes"), QStringLiteral("hyperword"), QStringLiteral("hyperfinder"), QStringLiteral("hyperdeb"), QStringLiteral("hyperinstaller"), QStringLiteral("hyperabout"), QStringLiteral("hypertasks"), QStringLiteral("hypergate"), QStringLiteral("hyperpdf")}) {
        QFile f(runtimeDir() + QStringLiteral("/hyperos-glass-") + key + QStringLiteral(".json"));
        if (!f.open(QIODevice::ReadOnly)) {
            continue;
        }
        const QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
        Plate p;
        p.rect = QRectF(o.value(QStringLiteral("x")).toDouble(), o.value(QStringLiteral("y")).toDouble(),
                        o.value(QStringLiteral("w")).toDouble(), o.value(QStringLiteral("h")).toDouble());
        p.radius = o.value(QStringLiteral("r")).toDouble(28);
        p.opacity = o.value(QStringLiteral("o")).toDouble(1);
        p.blur = o.value(QStringLiteral("b")).toDouble(0);
        if (p.rect.isValid()) {
            next.insert(key, p);
        }
    }
    Plate term;
    term.rect = QRectF(0, 0, 1, 1);  // the real size is filled in by plateOf()
    next.insert(QStringLiteral("konsole"), term);
    bool changed = next.size() != m_plates.size();
    for (auto it = next.cbegin(); !changed && it != next.cend(); ++it) {
        const Plate old = m_plates.value(it.key());
        changed = old.rect != it->rect || old.radius != it->radius || old.opacity != it->opacity || old.blur != it->blur;
    }
    if (!changed) {
        return;
    }
    m_plates = next;
    const auto windows = effects->stackingOrder();  // a window may be mapped before its plate arrives
    for (EffectWindow *w : windows) {
        if (!glassKey(w).isEmpty()) {
            w->addRepaintFull();
        }
    }
    for (auto it = m_areas.cbegin(); it != m_areas.cend(); ++it) {
        effects->addRepaint(it.value());
        const Plate p = plateOf(it.key(), glassKey(it.key()));
        effects->addRepaint(p.rect.translated(it.key()->frameGeometry().topLeft()).adjusted(-2, -2, 2, 2));
    }
}

HyperDockGlassEffect::Plate HyperDockGlassEffect::plateOf(const EffectWindow *w, const QString &key) const
{
    Plate p = m_plates.value(key);
    if (key == QLatin1String("konsole")) {
        const QRectF f = w->frameGeometry(), a = effects->clientArea(MaximizeArea, w);
        p.rect = QRectF(QPointF(0, 0), f.size());
        p.blur = 8;  // small text on top needs a stronger blur
        p.radius = w->isFullScreen() || f.contains(a) ? 0 : 20;
    }
    return p;
}

// There may be several terminal windows, each with its own backdrop. Key them by address: this also runs for
// deleted windows, which must not be queried.
static QString shelf(const EffectWindow *w, const QString &key)
{
    return key == QLatin1String("konsole") ? key + QString::number(quintptr(w), 16) : key;
}

HyperDockGlassEffect::Backdrop *HyperDockGlassEffect::ensureBackdrop(const QString &key, const QSize &size)
{
    Backdrop &b = m_backdrops[key];
    if (size.isEmpty()) {  // lookup only
        return b.tex ? &b : nullptr;
    }
    if (b.tex && b.tex->size() == size) {
        return &b;
    }
    b.src = QRect();
    b.chain.clear();
    b.out = Level{};
    b.fbo.reset();
    b.tex = GLTexture::allocate(GL_RGBA8, size, int(std::log2(std::max(size.width(), size.height()))) + 1);
    if (!b.tex) {
        return nullptr;
    }
    b.tex->setFilter(GL_LINEAR_MIPMAP_LINEAR);
    b.tex->setWrapMode(GL_CLAMP_TO_EDGE);
    b.fbo = std::make_unique<GLFramebuffer>(b.tex.get());
    if (!b.fbo->valid()) {
        b = Backdrop{};
        return nullptr;
    }
    return &b;
}

// Dual Kawase blur: downsample the backdrop through a chain and upsample it back. The result is kept until
// the backdrop changes, so animations inside the window do not recompute it.
bool HyperDockGlassEffect::blurChain(Backdrop *b, qreal radius)
{
    if (!m_down || !m_up) {
        return false;
    }
    // A light blur (dock) resolves to full size to avoid visible steps on text; a strong one is fine at half size.
    const int n = std::clamp(int(std::lround(std::log2(std::max<qreal>(radius, 2) / 1.6))), 1, 5);
    const float offset = std::clamp(float(radius / std::pow(2.0, n)), 1.0f, 2.0f);
    const bool sharp = radius < 9;
    const QSize base = b->tex->size();
    if (int(b->chain.size()) != n || b->sharp != sharp || b->chain[0].tex->size() != QSize(std::max(1, base.width() / 2), std::max(1, base.height() / 2))) {
        b->chain.clear();
        b->out = Level{};
        b->sharp = sharp;
        const auto level = [](const QSize &size) {
            Level l;
            l.tex = GLTexture::allocate(GL_RGBA8, size);
            if (l.tex) {
                l.tex->setFilter(GL_LINEAR);
                l.tex->setWrapMode(GL_CLAMP_TO_EDGE);
                l.fbo = std::make_unique<GLFramebuffer>(l.tex.get());
            }
            return l;
        };
        for (int i = 1; i <= n; ++i) {
            b->chain.push_back(level(QSize(std::max(1, base.width() >> i), std::max(1, base.height() >> i))));
        }
        if (sharp) {
            b->out = level(base);
        }
        bool ok = !sharp || (b->out.tex && b->out.fbo->valid());
        for (const Level &l : b->chain) {
            ok &= l.tex && l.fbo->valid();
        }
        if (!ok) {
            b->chain.clear();
            b->out = Level{};
            return false;
        }
    }
    const GLboolean blend = glIsEnabled(GL_BLEND);
    glDisable(GL_BLEND);
    const auto pass = [&](GLShader *shader, GLTexture *from, const Level &to) {
        const QSize sz = to.tex->size();
        GLFramebuffer::pushFramebuffer(to.fbo.get());
        ShaderManager::instance()->pushShader(shader);
        QMatrix4x4 m;
        m.ortho(0, sz.width(), HDG_FLIP ? 0 : sz.height(), HDG_FLIP ? sz.height() : 0, -1, 1);
        shader->setUniform(GLShader::Mat4Uniform::ModelViewProjectionMatrix, m);
        shader->setUniform("halfpixel", QVector2D(0.5f / from->width(), 0.5f / from->height()));
        shader->setUniform("offset", offset);
        from->bind();
        from->render(QSizeF(sz));
        from->unbind();
        ShaderManager::instance()->popShader();
        GLFramebuffer::popFramebuffer();
    };
    b->tex->setFilter(GL_LINEAR);
    pass(m_down.get(), b->tex.get(), b->chain[0]);
    for (int i = 1; i < n; ++i) {
        pass(m_down.get(), b->chain[i - 1].tex.get(), b->chain[i]);
    }
    for (int i = n - 1; i > 0; --i) {
        pass(m_up.get(), b->chain[i].tex.get(), b->chain[i - 1]);
    }
    if (sharp) {
        pass(m_up.get(), b->chain[0].tex.get(), b->out);
    }
    if (blend) {
        glEnable(GL_BLEND);
    }
    return true;
}

// Our windows animate their own opening and closing. Take the grab roles so that scale or glide
// do not render them without the glass in the meantime.
void HyperDockGlassEffect::claimAnimations(EffectWindow *w)
{
    const QString cls = w->windowClass().toLower();
    bool ours = false;
    for (const auto *n : {"hyperdock", "hypercontrol", "hyperspotlight", "hypershot", "hypermenu", "hypersettings", "hypermusic", "hyperphotos", "hyperstore", "hypercalc", "hypernotes", "hyperword", "hyperfinder", "hyperdeb", "hyperinstaller", "hyperabout", "hypertasks", "hypergate", "hyperpdf", "konsole"}) {
        ours |= cls.contains(QLatin1String(n));
    }
    // dialogs are not glass and use the regular KWin animations
    if (ours && glassKey(w).isEmpty() && w->isDialog()) {
        return;
    }
    if (ours) {
        const QVariant me = QVariant::fromValue(static_cast<void *>(this));
        w->setData(WindowAddedGrabRole, me);
        w->setData(WindowClosedGrabRole, me);
    }
}

// Small plates are refreshed as a whole, full screen ones only around the change
Rect HyperDockGlassEffect::near(const EffectWindow *w, const Region &changed, const Rect &area) const
{
    const qreal blur = plateOf(w, glassKey(w)).blur;
    if (blur < 20) {
        return area;
    }
    const int g = std::lround(margin() + 2 * blur);
    return Rect(QRect(changed.intersected(area).boundingRect()).adjusted(-g, -g, g, g)) & area;
}

// A wobbling window is drawn away from its nominal position while the backdrop is captured underneath it.
// Drive the wobble here so that the shader knows where each point really ends up.
void HyperDockGlassEffect::steady()
{
    if (m_steadyAge.isValid() && m_steadyAge.elapsed() < 1000) {
        return;
    }
    m_steadyAge.start();
    Effect *wobbly = effects->findEffect(QStringLiteral("wobblywindows"));
    m_wobblyOn = wobbly != nullptr;  // global switch in System Settings
    if (!wobbly) {
        return;
    }
    const auto windows = effects->stackingOrder();
    for (EffectWindow *w : windows) {
        if (!w->isUserMove() && !w->isUserResize() && !glassKey(w).isEmpty()) {
            QObject::disconnect(w, nullptr, wobbly, nullptr);
            connect(w, &EffectWindow::windowMaximizedStateChanged, this, &HyperDockGlassEffect::maximized, Qt::UniqueConnection);
        }
    }
}

static bool canWobble(const QString &key)
{
    static const QSet<QString> movable{QStringLiteral("hypercalc"), QStringLiteral("hypermusic"), QStringLiteral("hyperphotos"), QStringLiteral("hyperstore"), QStringLiteral("hypersettings"), QStringLiteral("hypernotes"), QStringLiteral("hyperword"), QStringLiteral("hyperfinder"), QStringLiteral("hyperdeb"), QStringLiteral("hyperinstaller"), QStringLiteral("hyperabout"), QStringLiteral("hypertasks"), QStringLiteral("hypergate"), QStringLiteral("hyperpdf"), QStringLiteral("konsole")};
    return movable.contains(key);
}

// Create the state before the first frame, otherwise the window flashes at full size
void HyperDockGlassEffect::opened(EffectWindow *w)
{
    const QString key = glassKey(w);
    if (!canWobble(key) || !m_shader || m_quality == 0) {
        return;
    }
    Wobble &b = m_wob[w];
    b.seen = b.live = true;
    b.age = key == QLatin1String("hypercalc") ? 1 : 0;  // the calculator has its own opening animation
    b.drawn = b.age > 0 || w->isWaylandClient();  // Wayland windows are mapped with content, X11 ones start empty
    b.since.start();
    if (!b.drawn) {
        connect(w, &EffectWindow::windowDamaged, this, [this](EffectWindow *x) {
            if (const auto it = m_wob.find(x); it != m_wob.end()) {
                it->second.drawn = true;
            }
        });
    }
}

// Keep the closed window for a moment to shrink and fade it together with the glass
void HyperDockGlassEffect::closed(EffectWindow *w)
{
    const QString key = glassKey(w);
    if (!canWobble(key) || !m_shader || m_quality == 0 || w->isMinimized() || !w->isOnCurrentDesktop()) {
        return;
    }
    Wobble &b = m_wob[w];
    b.seen = b.live = b.closing = true;
    b.out = 0;
    b.keep = EffectWindowDeletedRef(w);
    w->addRepaintFull();
}

void HyperDockGlassEffect::wobble(EffectWindow *w, const QString &key, std::chrono::milliseconds now, qreal dt)
{
    if (!canWobble(key)) {
        return;
    }
    Wobble &b = m_wob[w];
    const QRectF f = w->frameGeometry();
    if (!b.seen) {
        b.seen = true;
        b.age = 1;  // the window was open before the effect was loaded
    } else if (b.closing) {
        b.out += dt;
    } else if (b.drawn || b.since.elapsed() > 1500) {
        b.age = std::min(1.0, b.age + dt);
    }
    const bool held = !b.closing && m_wobblyOn && ((w->isUserMove() && m_wobMove) || (w->isUserResize() && m_wobResize));
    if (held && !b.held) {
        b.model.begin(f, now);
        b.model.grab(f, effects->cursorPos(), w->isUserResize());
    }
    if (b.model.live()) {
        b.model.moved(f);
        if (!held && b.held) {
            b.model.release();
        }
        b.model.advance(f, now, m_wobParams);
    }
    b.held = held;
    b.live = b.model.live() || b.busy();
    b.shift = b.model.live() ? b.model.shift() : WobblyModel::Grid{};
    if (b.busy()) {  // grow from the centre with an ease-out; shrink slightly when closing
        const qreal t = b.closing ? std::min(1.0, b.out / CloseTime) : 1 - b.age / OpenTime, k = b.closing ? -0.06 * t * (2 - t) : -0.07 * t * t * t;
        for (int y = 0; y < WobblyModel::N; ++y) {
            for (int x = 0; x < WobblyModel::N; ++x) {
                b.shift[y * WobblyModel::N + x] += QPointF((x / 3.0 - 0.5) * f.width(), (y / 3.0 - 0.5) * f.height()) * k;
            }
        }
    }
    b.far = 0;
    for (const QPointF &d : b.shift) {
        b.far = std::max(b.far, std::hypot(d.x(), d.y()));
    }
}

void HyperDockGlassEffect::maximized(EffectWindow *w)
{
    if (!m_wobblyOn || !m_wobMove || !m_wobResize || w->isUserMove() || !canWobble(glassKey(w))) {
        return;
    }
    Wobble &b = m_wob[w];
    const QRectF f = w->frameGeometry(), a = effects->clientArea(MaximizeArea, w);
    const bool out = (f.top() == a.top() && f.bottom() == a.bottom()) || (f.left() == a.left() && f.right() == a.right());
    b.model.begin(f, std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()));
    b.model.throb(out ? 10 : -30);
    w->addRepaintFull();
}

void HyperDockGlassEffect::postPaintScreen()
{
    std::vector<EffectWindowDeletedRef> done;  // dropping a reference erases its entry in m_wob, so do it after the loop
    for (auto &[w, b] : m_wob) {
        if (!b.live) {
            continue;
        }
        effects->addRepaint(m_areas.contains(w) ? m_areas.value(w).toAlignedRect() : w->frameGeometry().toAlignedRect());
        if (b.closing && b.out >= CloseTime) {
            done.push_back(b.keep);
        }
    }
    if (m_theme == Theme::Reveal || (m_theme == Theme::Idle && !m_old.empty())) {
        effects->addRepaintFull();
    }
    effects->postPaintScreen();
    for (EffectWindowDeletedRef &r : done) {
        for (auto &[w, b] : m_wob) {
            if (b.closing && b.out >= CloseTime) {
                b.live = false;
                b.keep = EffectWindowDeletedRef();
            }
        }
        r = EffectWindowDeletedRef();
    }
}

void HyperDockGlassEffect::apply(EffectWindow *w, int mask, WindowPaintData &data, WindowQuadList &quads)
{
    Q_UNUSED(mask)
    Q_UNUSED(data)
    const Wobble *it = wob(w);
    if (!it || !it->live) {
        return;
    }
    const qreal fw = std::max(1.0, w->frameGeometry().width()), fh = std::max(1.0, w->frameGeometry().height());
    quads = quads.makeRegularGrid(20, 20);
    for (WindowQuad &q : quads) {
        for (int i = 0; i < 4; ++i) {
            const QPointF d = WobblyModel::bezier(it->shift, q[i].x() / fw, q[i].y() / fh);
            q[i].move(q[i].x() + d.x(), q[i].y() + d.y());
        }
    }
}

void HyperDockGlassEffect::touchAll()
{
    for (auto it = m_areas.cbegin(); it != m_areas.cend(); ++it) {
        m_dirty.insert(it.key());
    }
}

qreal HyperDockGlassEffect::blurRadius(const Plate &p) const
{
    const qreal base = p.blur > 0 ? p.blur : m_quality == 1 ? 8.0 : m_blurPx;
    if (base >= 20) {  // full screen sheet: not affected by the density setting
        return base;
    }
    // Higher density scatters the backdrop more and keeps labels readable
    return std::min(19.0, base * (m_density <= 0.5 ? 0.4 + 1.2 * m_density : 1.0 + 6.0 * (m_density - 0.5)));
}

void HyperDockGlassEffect::prePaintScreen(ScreenPrePaintData &data, std::chrono::milliseconds presentTime)
{
    m_above.clear();
    if (isActive() && m_quality > 0) {
        steady();
        // The window has moved but the plate position is one frame old: update it now and repaint
        // everything underneath, otherwise a stale backdrop trails behind.
        const qreal dt = std::clamp(qreal((presentTime - m_wobTime).count()), 1.0, 34.0) / 1000.0;
        m_wobTime = presentTime;
        for (auto &[w, b] : m_wob) {  // no plate from the client yet
            if (!m_areas.contains(w) && b.live) {
                wobble(const_cast<EffectWindow *>(w), glassKey(w), presentTime, dt);
                data.paint += Rect(w->frameGeometry().toAlignedRect());
            }
        }
        for (auto it = m_areas.begin(); it != m_areas.end(); ++it) {
            const QString key = glassKey(it.key());
            if (key.isEmpty() || !m_plates.contains(key)) {
                continue;
            }
            wobble(const_cast<EffectWindow *>(it.key()), key, presentTime, dt);
            const qreal rr = reach(it.key());
            const QRectF now = plateOf(it.key(), key).rect.translated(it.key()->frameGeometry().topLeft()).adjusted(-rr, -rr, rr, rr);
            if (const Wobble *b = wob(it.key()); now != it.value() || (b && b->live)) {
                data.paint += Rect(it.value().toAlignedRect());
                data.paint += Rect(now.toAlignedRect());
                it.value() = now;
                m_dirty.insert(it.key());
            }
        }
    }
    if (m_theme != Theme::Idle) {
        if (m_theme == Theme::Reveal) {
            m_open += m_themeTime.count() ? std::clamp(qreal((presentTime - m_themeTime).count()), 0.0, 40.0) / 420.0 : 0.0;
            m_themeTime = presentTime;
            if (m_open >= 1) {
                m_theme = Theme::Idle;
            }
        }
        data.paint += Rect(effects->virtualScreenGeometry());  // the snapshot covers the whole screen
    }
    effects->prePaintScreen(data, presentTime);
    // Some effects request repaints on the screen directly, bypassing windows. The rim samples pixels next to
    // the plate, so refresh the whole plate when anything nearby changes.
    if (isActive() && m_quality > 0) {
        for (auto it = m_areas.cbegin(); it != m_areas.cend(); ++it) {
            const Rect area(it.value().toAlignedRect());
            if (data.paint.intersects(area) || (data.mask & PAINT_SCREEN_TRANSFORMED)) {
                m_dirty.insert(it.key());
                data.paint += near(it.key(), data.paint, area);
            }
        }
    }
}

void HyperDockGlassEffect::prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data, std::chrono::milliseconds presentTime)
{
    if (isActive() && m_quality > 0) {
        const QString key = glassKey(w);
        if (!key.isEmpty() && m_plates.contains(key)) {
            const qreal rr = reach(w);
            m_areas[w] = plateOf(w, key).rect.translated(w->frameGeometry().topLeft()).adjusted(-rr, -rr, rr, rr);  // including the margin sampled by the rim
        } else if (!key.isEmpty()) {
            m_areas.remove(w);
        }
        if (const Wobble *b = wob(w); b && b->live) {
            data.setTransformed();
            if (b->busy()) {
                data.setTranslucent();  // let KWin paint what is behind
            }
        }
        // Windows are visited bottom to top. When something below the glass changes, refresh the glass as well:
        // the rim samples pixels beside the plate. Windows above it do not matter.
        for (auto it = m_areas.cbegin(); it != m_areas.cend(); ++it) {
            const qreal blur = plateOf(it.key(), glassKey(it.key())).blur;
            const Rect dr(deviceRect(view, it.value()));
            if (m_above.contains(it.key())) {
                continue;
            }
            if (it.key() != w && (HDG_PAINT(data).intersects(dr) || (data.mask & PAINT_WINDOW_TRANSFORMED))) {
                m_dirty.insert(it.key());  // content below changed, recapture
            }
            if (!HDG_PAINT(data).intersects(dr)) {
                continue;
            }
            if (blur < 20) {
                HDG_PAINT(data) += dr;
            } else if (it.key() != w) {  // full screen sheet: only the area around the change
                const int g = std::lround((margin() + 2 * blur) * view->scale());
                HDG_PAINT(data) += Rect(QRect(HDG_PAINT(data).intersected(dr).boundingRect()).adjusted(-g, -g, g, g)) & dr;
            }
        }
        if (!key.isEmpty()) {
            m_above.insert(w);
            auto &own = m_own[w];  // damage caused by the window itself in recent frames (buffer age repairs)
            own.prepend(HDG_PAINT(data));
            own.resize(std::min<qsizetype>(own.size(), 5));
        }
    }
    effects->prePaintWindow(view, w, data, presentTime);
}

// Everything repainted in this frame, including buffer repairs and the cursor area
void HyperDockGlassEffect::paintScreen(const RenderTarget &renderTarget, const RenderViewport &viewport, int mask, const Region &region, LogicalOutput *screen)
{
    m_fresh = region;
    effects->paintScreen(renderTarget, viewport, mask, region, screen);
    m_fresh = Region();
    if (m_theme != Theme::Idle || !m_old.empty()) {
        themeFrame(renderTarget, viewport, screen);
    }
    // The plate was only partially repainted: request a full refresh with the next frame
    if (isActive() && m_quality > 0) {
        for (auto it = m_areas.cbegin(); it != m_areas.cend(); ++it) {
            const Rect dev(viewport.mapToDeviceCoordinatesAligned(RectF(it.value() & QRectF(viewport.renderRect()))));
            const QRect hit = region.intersected(dev).boundingRect();
            if (plateOf(it.key(), glassKey(it.key())).blur < 20 && (hit.width() > 80 || hit.height() > 80) && !region.contains(dev)) {
                // ask once: a plate covered by an opaque window never gets a full repaint
                if (!m_asked.contains(it.key())) {
                    m_asked.insert(it.key());
                    effects->addRepaint(it.value().toAlignedRect());
                }
            } else {
                m_asked.remove(it.key());
            }
        }
    }
}

// Capture here rather than in drawWindow(): this is called with the real screen even while the window is
// redirected by another effect.
void HyperDockGlassEffect::paintWindow(const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, int mask, const Region &region, WindowPaintData &data)
{
    if (isActive() && m_quality > 0) {
        const Wobble *b = wob(w);
        if (b && b->busy()) {
            data.setOpacity(data.opacity() * b->opacity());
        }
        const QString key = glassKey(w);
        if (!key.isEmpty() && m_plates.value(key).rect.isValid()) {
            capture(renderTarget, viewport, w, key, region);
            if ((mask & PAINT_WINDOW_TRANSFORMED) && !(b && b->live)) {
                Q_EMIT w->windowDamaged(w);  // effects that deform the window cache its texture; have it updated
            }
        }
    }
    effects->paintWindow(renderTarget, viewport, w, mask, region, data);
}

void HyperDockGlassEffect::capture(const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, const QString &key, const Region &region)
{
    const Plate plate = plateOf(w, key);
    const qreal s = viewport.scale(), m = reach(w);
    // extra margin: rays at the rim reach outside the plate
    const QRect srcI = (plate.rect.translated(w->frameGeometry().topLeft()).adjusted(-m, -m, m, m) & QRectF(viewport.renderRect())).toAlignedRect();
    const QSize px(std::lround(srcI.width() * s), std::lround(srcI.height() * s));
    if (px.width() < 8 || px.height() < 8) {
        return;
    }
    Backdrop *bd = ensureBackdrop(shelf(w, key), px);
    if (!bd) {
        return;
    }
    // A clean backdrop exists only where this frame has been repainted. Elsewhere the buffer still holds the
    // previous frame, already with the glass and possibly the cursor. The region is clipped to the window,
    // so use the frame region outside of it.
    const Rect full(viewport.mapToDeviceCoordinatesAligned(Rect(srcI)));
    const Rect own(viewport.mapToDeviceCoordinatesAligned(RectF(w->frameGeometry())));
    // Only the window itself changed: the blurred backdrop is still valid.
    // KWin dims the image when the brightness changes, so a backdrop captured before that no longer matches
    const auto color = renderTarget.colorDescription();
    bool relit = !bd->color || !color || !(*bd->color == *color);
    if (bd->src == srcI && !m_dirty.contains(w) && !relit) {
        Region other = m_fresh & full;
        for (const Region &r : m_own.value(w)) {
            other -= r;
        }
        if (other.isEmpty()) {
            return;
        }
    }
    // Behind a strongly blurred sheet eight updates per second are enough
    if (!relit && plate.blur >= 20 && bd->src == srcI && bd->age.isValid() && bd->age.elapsed() < 120) {
        m_dirty.insert(w);
        if (!m_later.isActive()) {
            m_later.start(130);
        }
        return;
    }
    bd->age.start();
    bd->color = color;
    const Region valid = (m_fresh & full) - (Region(own) - region);
    m_dirty.remove(w);
    const Rect whole(QRect(QPoint(0, 0), px));
    bool copied = false;
    if (valid.contains(full)) {
        copied = bd->fbo->blitFromRenderTarget(renderTarget, viewport, Rect(srcI), whole);
        bd->src = srcI;
    } else if (bd->src != srcI || relit) {
        // The window moved but the frame is only partially fresh: take it as is and request one clean frame
        copied = bd->fbo->blitFromRenderTarget(renderTarget, viewport, Rect(srcI), whole);
        bd->src = srcI;
        effects->addRepaint(srcI);
    } else {
        const Region fresh = viewport.mapFromDeviceCoordinatesContained(valid);
        for (const Rect &fr : fresh.rects()) {
            const QRect r = QRect(fr).translated(-srcI.topLeft()) & QRect(QPoint(0, 0), srcI.size());
            if (r.width() < 1 || r.height() < 1) {
                continue;
            }
            const QRect to = QRectF(r.x() * s, r.y() * s, r.width() * s, r.height() * s).toRect() & QRect(QPoint(0, 0), px);
            copied |= bd->fbo->blitFromRenderTarget(renderTarget, viewport, Rect(r.translated(srcI.topLeft())), Rect(to));
        }
    }
    const qreal radius = blurRadius(plate) * s;
    if (!copied) {
        return;
    }
    if (blurChain(bd, radius)) {
        return;
    }
    bd->chain.clear();
    bd->tex->setFilter(GL_LINEAR_MIPMAP_LINEAR);
    bd->tex->bind();
    bd->tex->generateMipmaps();
    bd->tex->unbind();
}

#if KWIN_EFFECT_API_VERSION >= 237 && KWIN_PLUGIN_VERSION_NUM >= QT_VERSION_CHECK(6, 7, 80)
bool HyperDockGlassEffect::drawWindow(
#else
void HyperDockGlassEffect::drawWindow(
#endif
    const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, int mask,
#if KWIN_EFFECT_API_VERSION >= 237
    const Region &region,
#else
    const QRegion &region,
#endif
    WindowPaintData &data)
{
    const QString key = isActive() ? glassKey(w) : QString();
    if (key.isEmpty()) {
        HDG_DONE(OffscreenEffect::drawWindow(renderTarget, viewport, w, mask, region, data));
    }
    const Plate plate = plateOf(w, key);
    const qreal s = viewport.scale();
    const QRectF frame = w->frameGeometry();
    Backdrop *bd = ensureBackdrop(shelf(w, key), QSize());
    const bool ready = bd && !bd->src.isNull();
    const int quality = ready ? m_quality : 0;  // no backdrop yet: draw a solid plate
    const bool chained = ready && !bd->chain.empty();
    const qreal radius = blurRadius(plate) * s;

    // Draw the window with our shader, backdrop bound to texture unit 1
    redirect(w);
    setShader(w, m_shader.get());
    glActiveTexture(GL_TEXTURE1);
    if (ready) {
        (!chained ? bd->tex : bd->sharp ? bd->out.tex : bd->chain[0].tex)->bind();
    }
    glActiveTexture(GL_TEXTURE0);

    ShaderManager::instance()->pushShader(m_shader.get());
    m_shader->setUniform("backdrop", 1);
    const QRectF &pr = plate.rect;
    // The capture is tied to its screen position, sample it at the same place
    const QRectF have = ready ? QRectF(bd->src) : frame;
    m_shader->setUniform("winSize", QVector2D(frame.width() * s, frame.height() * s));
    m_shader->setUniform("srcRect", QVector4D((have.x() - frame.x()) * s, (have.y() - frame.y()) * s, have.width() * s, have.height() * s));
    m_shader->setUniform("plate", QVector4D(pr.x() * s, pr.y() * s, pr.width() * s, pr.height() * s));
    // Control point offsets: the shader samples the backdrop where the pixel really is
    const Wobble *wob = this->wob(w);
    const bool bent = wob && wob->live;
    m_shader->setUniform("wobOn", bent ? 1.0f : 0.0f);
    if (bent) {
        for (int i = 0; i < 8; ++i) {
            const QPointF a = wob->shift[i * 2] * s, b = wob->shift[i * 2 + 1] * s;
            m_shader->setUniform(QByteArray("wob" + QByteArray::number(i)).constData(), QVector4D(a.x(), a.y(), b.x(), b.y()));
        }
    }
    m_shader->setUniform("plateOpacity", float(plate.opacity));
    m_shader->setUniform("radius", float(plate.radius * s));
    m_shader->setUniform("strength", float(m_strength * s));
    m_shader->setUniform("bevel", float(m_bevel * s));
    m_shader->setUniform("ior", m_ior);
    m_shader->setUniform("dispersion", m_dispersion);
    m_shader->setUniform("blurPx", float(radius));
    m_shader->setUniform("chain", chained ? 1.0f : 0.0f);
    m_shader->setUniform("quality", quality);
    const QColor back = QGuiApplication::palette().color(QPalette::Window);
    const bool term = key == QLatin1String("konsole");
    m_shader->setUniform("term", term ? float(std::max(1.0, w->contentsRect().top()) * s) : 0.0f);
    m_shader->setUniform("solid", term ? QVector3D(0.10f, 0.11f, 0.15f) : back.lightnessF() < 0.5 ? QVector3D(0.17f, 0.17f, 0.19f) : QVector3D(0.92f, 0.92f, 0.94f));
    m_shader->setUniform("pxScale", float(s));
    m_shader->setUniform("specular", m_specular);
    m_shader->setUniform("satur", m_saturation);
    const bool sheet = plate.radius < 0.5;  // full screen sheet
    m_shader->setUniform("tintAlpha", sheet ? m_tintAlpha : m_tintAlpha * std::min(1.0f, m_density * 2));
    m_shader->setUniform("density", sheet ? 0.0f : std::max(0.0f, m_density - 0.5f) * 1.76f);
#if KWIN_EFFECT_API_VERSION >= 237 && KWIN_PLUGIN_VERSION_NUM >= QT_VERSION_CHECK(6, 7, 90)
    m_shader->setUniform("yInverted", 1);
#else
    m_shader->setUniform("yInverted", 0);
#endif

#if KWIN_EFFECT_API_VERSION >= 237 && KWIN_PLUGIN_VERSION_NUM >= QT_VERSION_CHECK(6, 7, 80)
    const bool result = OffscreenEffect::drawWindow(renderTarget, viewport, w, mask, region, data);
#else
    OffscreenEffect::drawWindow(renderTarget, viewport, w, mask, region, data);
#endif
    ShaderManager::instance()->popShader();
    glActiveTexture(GL_TEXTURE1);
    glBindTexture(GL_TEXTURE_2D, 0);
    glActiveTexture(GL_TEXTURE0);
#if KWIN_EFFECT_API_VERSION >= 237 && KWIN_PLUGIN_VERSION_NUM >= QT_VERSION_CHECK(6, 7, 80)
    return result;
#endif
}

} // namespace KWin

#include "moc_hyperdockglass.cpp"
