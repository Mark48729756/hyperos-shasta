// SPDX-FileCopyrightText: 2026 Embededly Inc.
// SPDX-License-Identifier: GPL-2.0-or-later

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

inline void warp(float x, float y, float W, float H, float tx, float ty, float rf, float p, float &ox, float &oy)
{
    const float D = 0.42f;
    const float v = std::clamp(y / std::max(H, 1.0f), 0.0f, 1.0f);
    const float delay = D * std::pow(1.0f - v, 0.8f);
    const float tau = smooth((p - delay) / (1.0f - D));

    const float a = std::clamp(p / 0.26f, 0.0f, 1.0f);
    const float bump = std::sin(a * 3.14159265f);
    const float lift = -std::min(0.035f * H, 30.0f) * bump * bump;
    const float squash = 1.0f - 0.035f * bump;

    const float r = (1.0f + (rf - 1.0f) * tau) * squash;
    const float cx = W * 0.5f + (tx - W * 0.5f) * tau;
    ox = cx + (x - W * 0.5f) * r;
    oy = y * (1.0f - tau) + ty * tau + lift * (1.0f - tau);
}

inline float opacity(float p)
{
    const float blur = 1.0f - 0.18f * std::sin(std::clamp(p, 0.0f, 1.0f) * 3.14159265f);
    const float fade = 1.0f - smooth((p - 0.88f) / 0.12f);
    return blur * fade;
}

} // namespace HyperGenie
