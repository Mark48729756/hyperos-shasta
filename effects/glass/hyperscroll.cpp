// SPDX-FileCopyrightText: 2026 Embededly Inc.
// SPDX-License-Identifier: GPL-2.0-or-later

#include "input.h"
#include "input_event.h"
#include "plugin.h"
#include "pointer_input.h"
#include "wayland/seat.h"
#include "wayland/surface.h"
#include "wayland_server.h"
#include "window.h"

#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QPointer>
#include <QTimer>
#include <chrono>
#include <cmath>

namespace KWin
{
class HyperScroll : public Plugin, public InputEventFilter
{
    Q_OBJECT
public:
    HyperScroll() : InputEventFilter(InputFilterOrder::XWayland)
    {
        m_tick.setInterval(8);
        m_tick.setTimerType(Qt::PreciseTimer);
        connect(&m_tick, &QTimer::timeout, this, &HyperScroll::step);
        input()->installInputEventFilter(this);
    }
    ~HyperScroll() override
    {
        cursor(false);
        if (input()) input()->uninstallInputEventFilter(this);
    }

    bool pointerButton(PointerButtonEvent *e) override
    {
        if (e->button == Qt::MiddleButton && e->state == PointerButtonState::Pressed && m_state == Idle) {
            if (!suits(e)) return false;
            m_state = Pending; m_start = m_pos = e->position; m_native = e->nativeButton; m_surface = waylandServer()->seat()->focusedPointerSurface();
            return true;
        }
        if (m_state == Idle) return false;
        if (e->button == Qt::MiddleButton && e->state == PointerButtonState::Released) {
            const bool click = m_state == Pending;
            stop();
            if (click && m_surface && waylandServer()->seat()->focusedPointerSurface() == m_surface) replay(e->timestamp);
            return true;
        }
        if (e->state == PointerButtonState::Pressed) { m_swallow |= e->button; return true; }
        if (m_swallow & e->button) { m_swallow &= ~Qt::MouseButtons(e->button); return true; }
        return false;
    }

    bool pointerMotion(PointerMotionEvent *e) override
    {
        if (m_state == Idle) return false;
        m_pos = e->position;
        if (m_state == Pending) {
            const QPointF d = m_pos - m_start;
            if (std::hypot(d.x(), d.y()) < DeadZone) return true;
            m_state = Scrolling; m_restX = m_restY = 0; m_clock.start(); m_tick.start(); cursor(true);
        }
        return true;
    }

    bool pointerAxis(PointerAxisEvent *) override { return m_state == Scrolling; }

private:
    enum State { Idle, Pending, Scrolling };
    static constexpr qreal DeadZone = 12;

    bool suits(const PointerButtonEvent *e) const
    {
        if (e->modifiers != Qt::NoModifier || (e->buttons & ~Qt::MouseButtons(Qt::MiddleButton))) return false;
        SeatInterface *seat = waylandServer()->seat();
        if (seat->isDrag() || !seat->focusedPointerSurface() || input()->pointer()->isConstrained()) return false;
        const Window *w = input()->pointer()->focus();
        if (!w || w->isFullScreen() || !(w->isNormalWindow() || w->isDialog() || w->isUtility())) return false;
        const QString c = w->resourceClass().toLower();
        static const char *const own[] = {"blender", "freecad", "gimp", "krita", "inkscape", "godot", "unity", "openscad", "kicad", "prusa", "orca-slicer", "cura", "bambu", "steam_app", "gamescope", "virtualbox", "virt-viewer", "virt-manager", "remote-viewer", "krdc", "remmina", "darktable", "qcad", "librecad", "minecraft", "roblox", "sober", "wps", ".exe"};
        for (const char *n : own) if (c.contains(QLatin1String(n))) return false;
        return !QFile::exists(QDir::homePath() + QStringLiteral("/.config/hyperos/no-autoscroll"));
    }

    void replay(std::chrono::microseconds t)
    {
        SeatInterface *seat = waylandServer()->seat();
        seat->setTimestamp(t);
        seat->notifyPointerButton(m_native, PointerButtonState::Pressed); seat->notifyPointerFrame();
        seat->notifyPointerButton(m_native, PointerButtonState::Released); seat->notifyPointerFrame();
    }

    static qreal speed(qreal d)
    {
        const qreal a = std::abs(d) - DeadZone;
        return a <= 0 ? 0 : std::copysign(std::min(9000.0, 3.0 * a + 0.008 * std::pow(a, 2.2)), d);
    }

    void step()
    {
        SeatInterface *seat = waylandServer()->seat();
        if (m_state != Scrolling || !m_surface || seat->focusedPointerSurface() != m_surface || !(input()->pointer()->buttons() & Qt::MiddleButton)) { stop(); return; }
        const qreal dt = std::min(0.05, m_clock.nsecsElapsed() / 1e9); m_clock.restart();
        const QPointF d = m_pos - m_start;
        m_restX += speed(d.x()) * dt; m_restY += speed(d.y()) * dt;
        const auto send = [&](Qt::Orientation o, qreal &rest) {
            if (std::abs(rest) < 1) return false;
            const qreal n = std::trunc(rest); rest -= n;
            seat->notifyPointerAxis(o, n, 0, PointerAxisSource::Continuous); return true;
        };
        seat->setTimestamp(std::chrono::duration_cast<std::chrono::microseconds>(std::chrono::steady_clock::now().time_since_epoch()));
        const bool x = send(Qt::Horizontal, m_restX), y = send(Qt::Vertical, m_restY);
        if (x || y) seat->notifyPointerFrame();
    }

    void stop()
    {
        m_tick.stop(); cursor(false); m_state = Idle; m_swallow = Qt::NoButton;
    }

    void cursor(bool on)
    {
        if (on == m_cursor || !input()) return;
        m_cursor = on;
        if (on) input()->pointer()->setEffectsOverrideCursor(Qt::SizeAllCursor); else input()->pointer()->removeEffectsOverrideCursor();
    }

    State m_state = Idle;
    QPointF m_start, m_pos;
    quint32 m_native = 0;
    QPointer<SurfaceInterface> m_surface;
    Qt::MouseButtons m_swallow = Qt::NoButton;
    qreal m_restX = 0, m_restY = 0;
    QTimer m_tick;
    QElapsedTimer m_clock;
    bool m_cursor = false;
};

class HyperScrollFactory : public PluginFactory
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID PluginFactory_iid FILE "hyperscroll.json")
    Q_INTERFACES(KWin::PluginFactory)
public:
    std::unique_ptr<Plugin> create() const override { return std::make_unique<HyperScroll>(); }
};
} // namespace KWin

#include "hyperscroll.moc"