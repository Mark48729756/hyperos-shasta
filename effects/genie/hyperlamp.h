/*
    KWin - the KDE window manager
    This file is part of the KDE project.

    SPDX-FileCopyrightText: 2008 Martin Gräßlin <mgraesslin@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include "effect/effectwindow.h"
#include "effect/offscreeneffect.h"
#include "effect/timeline.h"

#include <QList>
#include <QRect>
#include <QString>

namespace KWin
{

struct HyperLampAnimation
{
    EffectWindowVisibleRef visibleRef;
    TimeLine timeLine;
    QRect icon;  // fixed at the start: the dock may move its icons meanwhile
    std::chrono::milliseconds last{0}, clock{0};
    int frames = 0;
    void advance(std::chrono::milliseconds now);
};

class HyperLampEffect : public OffscreenEffect
{
    Q_OBJECT

public:
    HyperLampEffect();

    void reconfigure(ReconfigureFlags) override;
    void prePaintScreen(ScreenPrePaintData &data, std::chrono::milliseconds presentTime) override;
    void prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data, std::chrono::milliseconds presentTime) override;
    void postPaintScreen() override;
    bool isActive() const override;
    void loadIcons();
    QRect iconFor(EffectWindow *w) const;

    int requestedEffectChainPosition() const override
    {
        return 50;
    }

    static bool supported();

protected:
    void apply(EffectWindow *window, int mask, WindowPaintData &data, WindowQuadList &quads) override;

public Q_SLOTS:
    void slotWindowAdded(KWin::EffectWindow *w);
    void slotWindowDeleted(KWin::EffectWindow *w);
    void slotWindowMinimized(KWin::EffectWindow *w);
    void slotWindowUnminimized(KWin::EffectWindow *w);

private:
    struct HyperIcon {
        QString id;
        QString exec;
        QRect rect;
        QStringList windows;  // ids of the windows of this application
    };
    QList<HyperIcon> m_icons;
    std::chrono::milliseconds m_duration;
    QHash<EffectWindow *, HyperLampAnimation> m_animations;

    enum IconPosition {
        Top,
        Bottom,
        Left,
        Right
    };
};

} // namespace
