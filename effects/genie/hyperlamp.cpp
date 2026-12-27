/*
    KWin - the KDE window manager
    This file is part of the KDE project.

    SPDX-FileCopyrightText: 2008 Martin Gräßlin <mgraesslin@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// based on minimize animation by Rivo Laks <rivolaks@hot.ee>

#include "hyperlamp.h"
#include "genie_math.h"
#include "effect/effecthandler.h"
#include <KConfigGroup>
#include <KSharedConfig>
#include <QDebug>
#include <QStringList>
#include <algorithm>

using namespace std::chrono_literals;

namespace KWin
{

void HyperLampAnimation::advance(std::chrono::milliseconds now)
{
    if (frames == 0) {
        clock = now;
    } else {
        clock += std::clamp(now - last, 0ms, frames < 5 ? 20ms : 60ms);
    }
    last = now;
    ++frames;
    timeLine.advance(clock);
}

HyperLampEffect::HyperLampEffect()
{
    reconfigure(ReconfigureAll);
    connect(effects, &EffectsHandler::windowAdded, this, &HyperLampEffect::slotWindowAdded);
    connect(effects, &EffectsHandler::windowDeleted, this, &HyperLampEffect::slotWindowDeleted);

    const auto windows = effects->stackingOrder();
    for (EffectWindow *window : windows) {
        slotWindowAdded(window);
    }

    setVertexSnappingMode(RenderGeometry::VertexSnappingMode::None);
}

bool HyperLampEffect::supported()
{
    return OffscreenEffect::supported() && effects->animationsSupported();
}

void HyperLampEffect::reconfigure(ReconfigureFlags)
{
    m_duration = std::chrono::milliseconds(static_cast<int>(animationTime(560ms)));
    loadIcons();
}

void HyperLampEffect::loadIcons()
{
    m_icons.clear();
    KSharedConfig::Ptr cfg = effects->config();
    cfg->reparseConfiguration();
    const QString all = KConfigGroup(cfg, QStringLiteral("Effect-hypergenie")).readEntry("icons", QString());
    const QStringList recs = all.split(QLatin1Char('~'), Qt::SkipEmptyParts);
    for (const QString &rec : recs) {
        const QStringList f = rec.split(QLatin1Char('|'));
        if (f.size() < 6) {
            continue;
        }
        HyperIcon ic;
        ic.id = f[0].toLower();
        ic.exec = f[1].toLower();
        ic.rect = QRect(f[2].toInt(), f[3].toInt(), f[4].toInt(), f[5].toInt());
        if (f.size() > 6) {
            ic.windows = f[6].split(QLatin1Char(','), Qt::SkipEmptyParts);
        }
        if (ic.rect.isValid()) {
            m_icons.append(ic);
        }
    }
}

QRect HyperLampEffect::iconFor(EffectWindow *w) const
{
    const QString uid = w->internalId().toString();
    for (const HyperIcon &ic : m_icons) {
        if (ic.windows.contains(uid)) {
            return ic.rect;
        }
    }
    QStringList names;
    auto norm = [](QString s) {
        s = s.toLower();
        return s.endsWith(QLatin1String(".desktop")) ? s.chopped(8) : s;
    };
    for (const QString &t : w->windowClass().split(QLatin1Char(' '), Qt::SkipEmptyParts)) {
        names << norm(t);
    }
    for (const HyperIcon &ic : m_icons) {
        const QString last = ic.id.section(QLatin1Char('.'), -1);
        for (const QString &n : std::as_const(names)) {
            if (n.isEmpty()) {
                continue;
            }
            if (n == ic.id || n == last || (!ic.exec.isEmpty() && (n == ic.exec || n.startsWith(ic.exec)))) {
                return ic.rect;
            }
        }
    }
    const QRect own = w->iconGeometry().toRect();
    if (own.isValid() && own.width() > 8) {
        return own;
    }
    const auto stack = effects->stackingOrder();
    for (EffectWindow *d : stack) {
        if (d->windowClass().contains(QLatin1String("hyperdock"), Qt::CaseInsensitive)) {
            const QRectF g = d->frameGeometry();
            return QRect(int(g.center().x()) - 24, int(g.bottom()) - 70, 48, 48);
        }
    }
    return QRect();
}

void HyperLampEffect::prePaintScreen(ScreenPrePaintData &data, std::chrono::milliseconds presentTime)
{
    // We need to mark the screen windows as transformed. Otherwise the
    // whole screen won't be repainted, resulting in artefacts.
    data.mask |= PAINT_SCREEN_WITH_TRANSFORMED_WINDOWS;

    effects->prePaintScreen(data, presentTime);
}

void HyperLampEffect::prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data, std::chrono::milliseconds presentTime)
{
    // Schedule window for transformation if the animation is still in
    //  progress
    auto animationIt = m_animations.find(w);
    if (animationIt != m_animations.end()) {
        (*animationIt).advance(presentTime);
        data.setTransformed();
    }

    effects->prePaintWindow(view, w, data, presentTime);
}

void HyperLampEffect::apply(EffectWindow *w, int mask, WindowPaintData &data, WindowQuadList &quads)
{
    auto animationIt = m_animations.constFind(w);
    if (animationIt != m_animations.constEnd()) {
        // 0 = not minimized, 1 = fully minimized
        const qreal progress = (*animationIt).timeLine.value();

        QRect geo = w->frameGeometry().toRect();
        QRect icon = (*animationIt).icon;
        if (!icon.isValid()) {
            qWarning() << "hyperlamp: нет прямоугольника значка для" << w->windowClass() << "известных значков:" << m_icons.size();
            const QRect vg = effects->virtualScreenGeometry();
            icon = QRect(vg.center().x() - 24, vg.bottom() - 70, 48, 48);
        }
        IconPosition position = Top;
        if (false) {
            QRect extG = geo;
            QPoint pt = cursorPos().toPoint();
            // focussing inside the window is no good, leads to ugly artefacts, find nearest border
            if (extG.contains(pt)) {
                const int d[2][2] = {{pt.x() - extG.x(), extG.right() - pt.x()},
                                     {pt.y() - extG.y(), extG.bottom() - pt.y()}};
                int di = d[1][0];
                position = Top;
                if (d[0][0] < di) {
                    di = d[0][0];
                    position = Left;
                }
                if (d[1][1] < di) {
                    di = d[1][1];
                    position = Bottom;
                }
                if (d[0][1] < di) {
                    position = Right;
                }
                switch (position) {
                case Top:
                    pt.setY(extG.y());
                    break;
                case Left:
                    pt.setX(extG.x());
                    break;
                case Bottom:
                    pt.setY(extG.bottom());
                    break;
                case Right:
                    pt.setX(extG.right());
                    break;
                }
            } else {
                if (pt.y() < geo.y()) {
                    position = Top;
                } else if (pt.x() < geo.x()) {
                    position = Left;
                } else if (pt.y() > geo.bottom()) {
                    position = Bottom;
                } else if (pt.x() > geo.right()) {
                    position = Right;
                }
            }
            icon = QRect(pt, QSize(0, 0));
        } else {
            // Assumption: there is a panel containing the icon position
            EffectWindow *panel = nullptr;
            const auto stackingOrder = effects->stackingOrder();
            for (EffectWindow *window : stackingOrder) {
                if (!window->isDock()) {
                    continue;
                }
                // we have to use intersects as there seems to be a Plasma bug
                // the published icon geometry might be bigger than the panel
                if (window->frameGeometry().intersects(icon)) {
                    panel = window;
                    break;
                }
            }
            if (panel) {
                // Assumption: width of horizontal panel is greater than its height and vice versa
                const QRectF windowScreen = effects->clientArea(ScreenArea, w);

                if (panel->width() >= panel->height()) {
                    // horizontal panel
                    if (icon.center().y() <= windowScreen.center().y()) {
                        position = Top;
                    } else {
                        position = Bottom;
                    }
                } else {
                    // vertical panel
                    if (icon.center().x() <= windowScreen.center().x()) {
                        position = Left;
                    } else {
                        position = Right;
                    }
                }

                // If the panel is hidden, move the icon offscreen so the animation looks correct.
                if (panel->isHidden()) {
                    const QRectF panelScreen = effects->clientArea(ScreenArea, panel);
                    switch (position) {
                    case Bottom:
                        icon.moveTop(panelScreen.y() + panelScreen.height());
                        break;
                    case Top:
                        icon.moveTop(panelScreen.y() - icon.height());
                        break;
                    case Left:
                        icon.moveLeft(panelScreen.x() - icon.width());
                        break;
                    case Right:
                        icon.moveLeft(panelScreen.x() + panelScreen.width());
                        break;
                    }
                }
            } else {
                // we did not find a panel, so it might be autohidden
                QRectF iconScreen = effects->clientArea(ScreenArea, icon.topLeft(), effects->currentDesktop());
                // as the icon geometry could be overlap a screen edge we use an intersection
                QRectF rect = iconScreen.intersected(icon);
                // here we need a different assumption: icon geometry borders one screen edge
                // this assumption might be wrong for e.g. task applet being the only applet in panel
                // in this case the icon borders two screen edges
                // there might be a wrong animation, but not distorted
                if (rect.x() == iconScreen.x()) {
                    position = Left;
                } else if (rect.x() + rect.width() == iconScreen.x() + iconScreen.width()) {
                    position = Right;
                } else if (rect.y() == iconScreen.y()) {
                    position = Top;
                } else {
                    position = Bottom;
                }
            }
        }

        quads = quads.makeGrid(position == Bottom ? 18 : 40);
        float quadFactor; // defines how fast a quad is vertically moved: y coordinates near to window top are slowed down
                          // it is used as quadFactor^3/windowHeight^3
                          // quadFactor is the y position of the quad but is changed towards becoming the window height
                          // by that the factor becomes 1 and has no influence any more
        float offset[2] = {0, 0}; // how far has a quad to be moved? Distance between icon and window multiplied by the progress and by the quadFactor
        float p_progress[2] = {0, 0}; // the factor which defines how far the x values have to be changed
                                      // factor is the current moved y value diveded by the distance between icon and window
        WindowQuad lastQuad;
        lastQuad[0].setX(-1);
        lastQuad[0].setY(-1);
        lastQuad[1].setX(-1);
        lastQuad[1].setY(-1);
        lastQuad[2].setX(-1);
        lastQuad[2].setY(-1);

        if (position == Bottom) {
            const float W = float(geo.width());
            const float H = float(geo.height());
            const float tx = float(icon.center().x() - geo.x());
            const float ty = std::max(float(icon.center().y() - geo.y()), H);
            const float rf = std::clamp(float(std::max(icon.width(), 16)) * 0.9f / std::max(W, 1.0f), 0.02f, 1.0f);
            const float p = float(progress);
            for (WindowQuad &quad : quads) {
                for (int i = 0; i < 4; ++i) {
                    float ox, oy;
                    HyperGenie::warp(float(quad[i].x()), float(quad[i].y()), W, H, tx, ty, rf, p, ox, oy);
                    quad[i].setX(ox);
                    quad[i].setY(oy);
                }
            }
            data.setOpacity(data.opacity() * HyperGenie::opacity(p));
        } else if (position == Top) {
            const float height_cube = float(geo.height()) * float(geo.height()) * float(geo.height());
            const float minY = icon.y() + icon.height() - geo.y();

            for (WindowQuad &quad : quads) {

                if (quad[0].y() != lastQuad[0].y() || quad[2].y() != lastQuad[2].y()) {
                    quadFactor = geo.height() - quad[0].y() + (quad[0].y()) * progress;
                    offset[0] = (geo.y() - icon.height() + geo.height() + quad[0].y() - icon.y()) * progress * ((quadFactor * quadFactor * quadFactor) / height_cube);
                    quadFactor = geo.height() - quad[2].y() + (quad[2].y()) * progress;
                    offset[1] = (geo.y() - icon.height() + geo.height() + quad[2].y() - icon.y()) * progress * ((quadFactor * quadFactor * quadFactor) / height_cube);
                    p_progress[0] = std::min(offset[0] / (geo.y() - icon.height() + geo.height() - icon.y() - float(geo.height() - quad[0].y())), 1.0f);
                    p_progress[1] = std::min(offset[1] / (geo.y() - icon.height() + geo.height() - icon.y() - float(geo.height() - quad[2].y())), 1.0f);
                } else {
                    lastQuad = quad;
                }

                offset[0] = -offset[0];
                offset[1] = -offset[1];

                p_progress[0] = std::abs(p_progress[0]);
                p_progress[1] = std::abs(p_progress[1]);

                // x values are moved towards the center of the icon
                quad[0].setX((icon.x() + icon.width() * (quad[0].x() / geo.width()) - (quad[0].x() + geo.x())) * p_progress[0] + quad[0].x());
                quad[1].setX((icon.x() + icon.width() * (quad[1].x() / geo.width()) - (quad[1].x() + geo.x())) * p_progress[0] + quad[1].x());
                quad[2].setX((icon.x() + icon.width() * (quad[2].x() / geo.width()) - (quad[2].x() + geo.x())) * p_progress[1] + quad[2].x());
                quad[3].setX((icon.x() + icon.width() * (quad[3].x() / geo.width()) - (quad[3].x() + geo.x())) * p_progress[1] + quad[3].x());

                quad[0].setY(std::max(minY, float(quad[0].y()) + offset[0]));
                quad[1].setY(std::max(minY, float(quad[1].y()) + offset[0]));
                quad[2].setY(std::max(minY, float(quad[2].y()) + offset[1]));
                quad[3].setY(std::max(minY, float(quad[3].y()) + offset[1]));
            }
        } else if (position == Left) {
            const float width_cube = float(geo.width()) * float(geo.width()) * float(geo.width());
            const float minX = icon.x() + icon.width() - geo.x();

            for (WindowQuad &quad : quads) {

                if (quad[0].x() != lastQuad[0].x() || quad[1].x() != lastQuad[1].x()) {
                    quadFactor = geo.width() - quad[0].x() + (quad[0].x()) * progress;
                    offset[0] = (geo.x() - icon.width() + geo.width() + quad[0].x() - icon.x()) * progress * ((quadFactor * quadFactor * quadFactor) / width_cube);
                    quadFactor = geo.width() - quad[1].x() + (quad[1].x()) * progress;
                    offset[1] = (geo.x() - icon.width() + geo.width() + quad[1].x() - icon.x()) * progress * ((quadFactor * quadFactor * quadFactor) / width_cube);
                    p_progress[0] = std::min(offset[0] / (geo.x() - icon.width() + geo.width() - icon.x() - float(geo.width() - quad[0].x())), 1.0f);
                    p_progress[1] = std::min(offset[1] / (geo.x() - icon.width() + geo.width() - icon.x() - float(geo.width() - quad[1].x())), 1.0f);
                } else {
                    lastQuad = quad;
                }

                offset[0] = -offset[0];
                offset[1] = -offset[1];

                p_progress[0] = std::abs(p_progress[0]);
                p_progress[1] = std::abs(p_progress[1]);

                // y values are moved towards the center of the icon
                quad[0].setY((icon.y() + icon.height() * (quad[0].y() / geo.height()) - (quad[0].y() + geo.y())) * p_progress[0] + quad[0].y());
                quad[1].setY((icon.y() + icon.height() * (quad[1].y() / geo.height()) - (quad[1].y() + geo.y())) * p_progress[1] + quad[1].y());
                quad[2].setY((icon.y() + icon.height() * (quad[2].y() / geo.height()) - (quad[2].y() + geo.y())) * p_progress[1] + quad[2].y());
                quad[3].setY((icon.y() + icon.height() * (quad[3].y() / geo.height()) - (quad[3].y() + geo.y())) * p_progress[0] + quad[3].y());

                quad[0].setX(std::max(minX, float(quad[0].x()) + offset[0]));
                quad[1].setX(std::max(minX, float(quad[1].x()) + offset[1]));
                quad[2].setX(std::max(minX, float(quad[2].x()) + offset[1]));
                quad[3].setX(std::max(minX, float(quad[3].x()) + offset[0]));
            }
        } else if (position == Right) {
            const float width_cube = float(geo.width()) * float(geo.width()) * float(geo.width());
            const float maxX = icon.x() - geo.x();

            for (WindowQuad &quad : quads) {

                if (quad[0].x() != lastQuad[0].x() || quad[1].x() != lastQuad[1].x()) {
                    quadFactor = quad[0].x() + (geo.width() - quad[0].x()) * progress;
                    offset[0] = (icon.x() + quad[0].x() - geo.x()) * progress * ((quadFactor * quadFactor * quadFactor) / width_cube);
                    quadFactor = quad[1].x() + (geo.width() - quad[1].x()) * progress;
                    offset[1] = (icon.x() + quad[1].x() - geo.x()) * progress * ((quadFactor * quadFactor * quadFactor) / width_cube);
                    p_progress[0] = std::min(offset[0] / (icon.x() - geo.x() - float(quad[0].x())), 1.0f);
                    p_progress[1] = std::min(offset[1] / (icon.x() - geo.x() - float(quad[1].x())), 1.0f);
                } else {
                    lastQuad = quad;
                }

                p_progress[0] = std::abs(p_progress[0]);
                p_progress[1] = std::abs(p_progress[1]);

                // y values are moved towards the center of the icon
                quad[0].setY((icon.y() + icon.height() * (quad[0].y() / geo.height()) - (quad[0].y() + geo.y())) * p_progress[0] + quad[0].y());
                quad[1].setY((icon.y() + icon.height() * (quad[1].y() / geo.height()) - (quad[1].y() + geo.y())) * p_progress[1] + quad[1].y());
                quad[2].setY((icon.y() + icon.height() * (quad[2].y() / geo.height()) - (quad[2].y() + geo.y())) * p_progress[1] + quad[2].y());
                quad[3].setY((icon.y() + icon.height() * (quad[3].y() / geo.height()) - (quad[3].y() + geo.y())) * p_progress[0] + quad[3].y());

                quad[0].setX(std::min(maxX, float(quad[0].x()) + offset[0]));
                quad[1].setX(std::min(maxX, float(quad[1].x()) + offset[1]));
                quad[2].setX(std::min(maxX, float(quad[2].x()) + offset[1]));
                quad[3].setX(std::min(maxX, float(quad[3].x()) + offset[0]));
            }
        }
    }
}

void HyperLampEffect::postPaintScreen()
{
    auto animationIt = m_animations.begin();
    while (animationIt != m_animations.end()) {
        if ((*animationIt).timeLine.done()) {
            unredirect(animationIt.key());
            animationIt = m_animations.erase(animationIt);
        } else {
            ++animationIt;
        }
    }

    effects->addRepaintFull();

    // Call the next effect.
    effects->postPaintScreen();
}

void HyperLampEffect::slotWindowAdded(EffectWindow *w)
{
    connect(w, &EffectWindow::minimizedChanged, this, [this, w]() {
        if (w->isMinimized()) {
            slotWindowMinimized(w);
        } else {
            slotWindowUnminimized(w);
        }
    });
}

void HyperLampEffect::slotWindowDeleted(EffectWindow *w)
{
    m_animations.remove(w);
}

void HyperLampEffect::slotWindowMinimized(EffectWindow *w)
{
    if (effects->activeFullScreenEffect()) {
        return;
    }

    HyperLampAnimation &animation = m_animations[w];

    if (animation.timeLine.running()) {
        animation.timeLine.toggleDirection();
    } else {
        animation.visibleRef = EffectWindowVisibleRef(w, EffectWindow::PAINT_DISABLED_BY_MINIMIZE);
        animation.icon = iconFor(w);
        animation.frames = 0;
        animation.timeLine.setDirection(TimeLine::Forward);
        animation.timeLine.setDuration(m_duration);
        animation.timeLine.setEasingCurve(QEasingCurve::Linear);
    }

    redirect(w);
    effects->addRepaintFull();
}

void HyperLampEffect::slotWindowUnminimized(EffectWindow *w)
{
    if (effects->activeFullScreenEffect()) {
        return;
    }

    HyperLampAnimation &animation = m_animations[w];

    if (animation.timeLine.running()) {
        animation.timeLine.toggleDirection();
    } else {
        animation.visibleRef = EffectWindowVisibleRef(w, EffectWindow::PAINT_DISABLED_BY_MINIMIZE);
        animation.icon = iconFor(w);
        animation.frames = 0;
        animation.timeLine.setDirection(TimeLine::Backward);
        animation.timeLine.setDuration(m_duration);
        animation.timeLine.setEasingCurve(QEasingCurve::Linear);
    }

    redirect(w);
    effects->addRepaintFull();
}

bool HyperLampEffect::isActive() const
{
    return !m_animations.isEmpty();
}

} // namespace

#include "moc_hyperlamp.cpp"
