/*
    SPDX-FileCopyrightText: 2026 Embededly Inc.
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Genie deformation. No KWin dependencies, so it can be tested on its own.
// Window-local coordinates, origin at the top left; p: 0 = in place, 1 = minimized into the icon.
// The window first lifts and narrows slightly, then its bottom is drawn into a neck above the icon while
// the top lags behind. Everything is driven by tau(v, p), so the mesh neither folds nor tears.
#pragma once
#include <algorithm>
#include <cmath>

namespace HyperGenie
{

inline float smooth(float t)
{
    t = std::clamp(t, 0.0f, 1.0f);
    return t * t * (3.0f - 2.0f * t);
}

// W, H: window size; tx, ty: icon centre in window coordinates; rf: icon width / window width
inline void warp(float x, float y, float W, float H, float tx, float ty, float rf, float p, float &ox, float &oy)
{
    const float D = 0.42f;  // lag of the top behind the bottom
    const float v = std::clamp(y / std::max(H, 1.0f), 0.0f, 1.0f);  // 0 = top of the window, 1 = bottom
    const float delay = D * std::pow(1.0f - v, 0.8f);
    const float tau = smooth((p - delay) / (1.0f - D));  // 0..1: how far this point has been drawn in

    // anticipation: lift and slight squeeze
    const float a = std::clamp(p / 0.26f, 0.0f, 1.0f);
    const float bump = std::sin(a * 3.14159265f);
    const float lift = -std::min(0.035f * H, 30.0f) * bump * bump;
    const float squash = 1.0f - 0.035f * bump;

    const float r = (1.0f + (rf - 1.0f) * tau) * squash;  // width: from full size to the icon
    const float cx = W * 0.5f + (tx - W * 0.5f) * tau;  // the axis of the funnel moves to the icon
    ox = cx + (x - W * 0.5f) * r;
    oy = y * (1.0f - tau) + ty * tau + lift * (1.0f - tau);
}

// slightly translucent on the way, fades out at the very end
inline float opacity(float p)
{
    const float blur = 1.0f - 0.18f * std::sin(std::clamp(p, 0.0f, 1.0f) * 3.14159265f);
    const float fade = 1.0f - smooth((p - 0.88f) / 0.12f);
    return blur * fade;
}

} // namespace HyperGenie
