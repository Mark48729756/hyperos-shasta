/*
    SPDX-FileCopyrightText: 2026 Embededly Inc.
    SPDX-FileCopyrightText: 2008 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "hyperlamp.h"

namespace KWin
{

KWIN_EFFECT_FACTORY_SUPPORTED(HyperLampEffect,
                              "metadata.json",
                              return HyperLampEffect::supported();)

} // namespace KWin

#include "main.moc"
