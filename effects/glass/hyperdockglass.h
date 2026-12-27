/*
    SPDX-FileCopyrightText: 2026 Embededly Inc.
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Liquid glass for HyperOS surfaces. Refracts the real content behind a window, not the wallpaper.
// The part of the frame under the plate is copied into a texture before the window is painted, blurred, and
// sampled by the shader (bevel profile, Snell refraction, dispersion, highlights).
// Clients publish the plate geometry in $XDG_RUNTIME_DIR/hyperos-glass-<name>.json as {x,y,w,h,r,o}, logical pixels.
#pragma once

#include "effect/offscreeneffect.h"
#include "effect/effectwindow.h"

#include <QDateTime>
#include <QFileSystemWatcher>
#include <QHash>
#include <QRectF>
#include <QElapsedTimer>
#include <QSet>
#include <QTimer>
#include "core/colorspace.h"
#include "wobblymodel.h"
#include <chrono>
#include <cmath>
#include <map>
#include <memory>
#include <vector>

namespace KWin
{
class GLShader;
class GLTexture;
class GLFramebuffer;

class HyperDockGlassEffect : public OffscreenEffect
{
    Q_OBJECT

public:
    HyperDockGlassEffect();
    ~HyperDockGlassEffect() override;

    static bool supported();
    void reconfigure(ReconfigureFlags flags) override;
    void prePaintScreen(ScreenPrePaintData &data, std::chrono::milliseconds presentTime) override;
    void paintScreen(const RenderTarget &renderTarget, const RenderViewport &viewport, int mask, const Region &region, LogicalOutput *screen) override;
    void paintWindow(const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, int mask, const Region &region, WindowPaintData &data) override;
    void prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data, std::chrono::milliseconds presentTime) override;
#if KWIN_EFFECT_API_VERSION >= 237 && KWIN_PLUGIN_VERSION_NUM >= QT_VERSION_CHECK(6, 7, 80)
    bool drawWindow(
#else
    void drawWindow(
#endif
        const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, int mask,
#if KWIN_EFFECT_API_VERSION >= 237
        const Region &region,
#else
        const QRegion &region,
#endif
        WindowPaintData &data) override;
    void postPaintScreen() override;
    bool isActive() const override { return (m_shader != nullptr && (!m_plates.isEmpty() || !m_wob.empty())) || m_theme != Theme::Idle || !m_old.empty(); }
    // Run after wobbly windows and minimize animations, which deform the finished window together with the glass
    int requestedEffectChainPosition() const override { return 97; }

protected:
    void apply(EffectWindow *w, int mask, WindowPaintData &data, WindowQuadList &quads) override;

private:
    struct Plate { QRectF rect; qreal radius = 28; qreal opacity = 1; qreal blur = 0; };
    static QString glassKey(const EffectWindow *w);
    Plate plateOf(const EffectWindow *w, const QString &key) const;
    void loadPlates();
    void loadShader();
    // every window has its own backdrop
    struct Level { std::unique_ptr<GLTexture> tex; std::unique_ptr<GLFramebuffer> fbo; };
    struct Backdrop { std::unique_ptr<GLTexture> tex; std::unique_ptr<GLFramebuffer> fbo; QRect src; std::vector<Level> chain; Level out; bool sharp = false; QElapsedTimer age; std::shared_ptr<ColorDescription> color; };
    // Theme switch: a snapshot of the old look stays on screen while clients repaint, then dissolves into the new one.
    enum class Theme { Idle, Hold, Reveal };
    Theme m_theme = Theme::Idle;
    std::map<LogicalOutput *, Level> m_old;
    std::unique_ptr<GLShader> m_veil;
    qreal m_open = 0;
    std::chrono::milliseconds m_themeTime{0};
    QTimer m_themeGuard;
    void themeSignal();
    void themeFrame(const RenderTarget &renderTarget, const RenderViewport &viewport, LogicalOutput *screen);
    Backdrop *ensureBackdrop(const QString &key, const QSize &size);
    void claimAnimations(EffectWindow *w);
    void steady();  // replaces the stock wobble on glass windows
    static constexpr qreal OpenTime = 0.22, CloseTime = 0.17;
    struct Wobble {
        WobblyModel model;  // same physics as the KWin effect
        WobblyModel::Grid shift{};  // control point offsets in this frame
        qreal far = 0;  // largest offset
        qreal age = 0;  // seconds since the window appeared
        bool held = false, seen = false, live = false;
        bool drawn = false;  // has shown real content
        bool closing = false;
        qreal out = 0;  // seconds since closing started
        QElapsedTimer since;
        EffectWindowDeletedRef keep;  // keeps the closed window alive while it fades
        qreal opacity() const { return closing ? std::pow(1 - std::min(1.0, out / CloseTime), 1.4) : std::min(1.0, age / 0.15); }
        bool busy() const { return closing || age < OpenTime; }
    };
    std::map<const EffectWindow *, Wobble> m_wob;
    const Wobble *wob(const EffectWindow *w) const { const auto it = m_wob.find(w); return it == m_wob.end() ? nullptr : &it->second; }
    void opened(EffectWindow *w);
    void closed(EffectWindow *w);
    WobblyParams m_wobParams;
    std::chrono::milliseconds m_wobTime{0};
    bool m_wobblyOn = false, m_wobMove = true, m_wobResize = true;
    void wobble(EffectWindow *w, const QString &key, std::chrono::milliseconds now, qreal dt);
    void maximized(EffectWindow *w);
    // margin around the plate, in steps, so that the capture is not resized on every frame
    qreal reach(const EffectWindow *w) const { const Wobble *b = wob(w); return margin() + (b && b->live ? 64 * std::ceil((b->far + 4) / 64) : 0); }
    QElapsedTimer m_steadyAge;
    void capture(const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, const QString &key, const Region &region);
    qreal blurRadius(const Plate &p) const;
    Rect near(const EffectWindow *w, const Region &changed, const Rect &area) const;
    Region m_fresh;  // repainted in the current frame
    qreal margin() const { return m_strength + m_bevel + 8; }

    bool blurChain(Backdrop *b, qreal radius);
    std::unique_ptr<GLShader> m_shader, m_down, m_up;
    int m_quality = 2;  // 2 full, 1 blur only, 0 opaque
    std::map<QString, Backdrop> m_backdrops;
    QHash<QString, Plate> m_plates;
    QFileSystemWatcher m_watcher;
    void touchAll();
    QTimer m_later;
    QSet<const EffectWindow *> m_dirty;  // plates whose backdrop changed
    QHash<const EffectWindow *, QList<Region>> m_own;
    QSet<const EffectWindow *> m_asked;  // already asked for a full repaint
    QSet<const EffectWindow *> m_above;  // plates below the window being visited
    QHash<const EffectWindow *, QRectF> m_areas;  // plate areas on screen

    // settings
    float m_strength = 18, m_bevel = 22, m_blurPx = 2.5f, m_ior = 1.5f, m_dispersion = 0.05f, m_specular = 1.0f, m_saturation = 1.2f, m_tintAlpha = 0.07f;
    float m_density = 0.5f;  // 0 clearer, 0.5 default, 1 denser
};

} // namespace KWin
