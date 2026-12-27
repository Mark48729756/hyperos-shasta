/*
    Wobbly windows physics from KWin 6.6 (src/plugins/wobblywindows): a 4x4 spring grid shaping a Bezier surface.
    Kept identical so that glass windows move like all others while exposing the displacement of every point.

    SPDX-FileCopyrightText: 2008 Cédric Borgese <cedric.borgese@gmail.com>
    SPDX-License-Identifier: GPL-2.0-or-later
*/
#pragma once

#include <QPointF>
#include <QRectF>
#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>

namespace KWin
{

struct WobblyParams
{
    qreal stiffness = 0.15, drag = 0.80, moveFactor = 0.10;
    qreal maxVelocity = 1000, stopVelocity = 0.5, maxAcceleration = 1000, stopAcceleration = 0.5;
    static WobblyParams level(int l)
    {
        static const qreal t[5][3] = {{0.15, 0.80, 0.10}, {0.10, 0.85, 0.10}, {0.06, 0.90, 0.10}, {0.03, 0.92, 0.20}, {0.01, 0.97, 0.25}};
        WobblyParams p;
        const auto &r = t[std::clamp(l, 0, 4)];
        p.stiffness = r[0];
        p.drag = r[1];
        p.moveFactor = r[2];
        return p;
    }
};

class WobblyModel
{
public:
    static constexpr int N = 4;
    using Grid = std::array<QPointF, N * N>;

    // the window was grabbed or (un)maximized
    void begin(const QRectF &g, std::chrono::milliseconds now)
    {
        if (!m_live) {
            m_origin = grid(g);
            m_pos = m_origin;
            m_vel.fill(QPointF());
            m_rest = -1;
            m_pin.fill(false);
            m_clock = now;
            m_live = true;
        }
    }
    void grab(const QRectF &g, const QPointF &cursor, bool resize)
    {
        m_moving = true;
        m_rest = -1;
        const int ix = int((cursor.x() - g.x()) / (g.width() / (N - 1)) + 0.5), iy = int((cursor.y() - g.y()) / (g.height() / (N - 1)) + 0.5);
        m_pin[std::clamp(iy * N + ix, 0, N * N - 1)] = true;
        m_free = {!resize, !resize, !resize, !resize};  // when resizing, an edge wobbles only after it has moved
        m_start = g;
    }
    void moved(const QRectF &g)
    {
        m_free[0] |= g.top() != m_start.top();
        m_free[1] |= g.left() != m_start.left();
        m_free[2] |= g.right() != m_start.right();
        m_free[3] |= g.bottom() != m_start.bottom();
    }
    void release() { m_moving = false; }
    void throb(qreal magnitude)  // maximized or restored
    {
        m_moving = false;
        m_rest = -1;
        m_free = {true, true, true, true};
        for (int j = 0; j < N; ++j) {
            for (int i = 0; i < N; ++i) {
                m_vel[j * N + i] = QPointF(magnitude * (i / qreal(N - 1) - 0.5), magnitude * (j / qreal(N - 1) - 0.5));
                if (i > 0 && j > 0 && i < N - 1 && j < N - 1) {
                    m_pin[j * N + i] = true;
                }
            }
        }
    }

    bool live() const { return m_live; }
    // advance the time; returns false once the window has settled
    bool advance(const QRectF &g, std::chrono::milliseconds now, const WobblyParams &p)
    {
        using namespace std::chrono_literals;
        if (now - m_clock > 250ms) {
            m_clock = now - 250ms;  // do not replay time lost to a stall
        }
        while (m_live && now > m_clock) {
            const auto step = std::min(now - m_clock, std::chrono::milliseconds(10));
            m_clock += step;
            if (m_rest >= 0) {  // almost at rest: ease the remaining offset out
                m_rest = std::min<qreal>(1, m_rest + step.count() / 160.0);
                const qreal k = (1 - m_rest) * (1 - m_rest) * (1 + 2 * m_rest);
                m_origin = grid(g);
                for (int i = 0; i < N * N; ++i) {
                    m_pos[i] = m_origin[i] + m_left[i] * k;
                }
                m_live = m_rest < 1;
            } else if (!update(g, step.count(), p)) {
                m_left = shift();
                m_vel.fill(QPointF());
                m_rest = 0;
            }
        }
        return m_live;
    }
    // offsets of the control points from their rest position
    Grid shift() const
    {
        Grid d;
        for (int i = 0; i < N * N; ++i) {
            d[i] = m_pos[i] - m_origin[i];
        }
        return d;
    }

    static QPointF bezier(const Grid &c, qreal u, qreal v)
    {
        const qreal a = 1 - u, b = 1 - v;
        const qreal px[4] = {a * a * a, 3 * a * a * u, 3 * a * u * u, u * u * u}, py[4] = {b * b * b, 3 * b * b * v, 3 * b * v * v, v * v * v};
        QPointF r;
        for (int j = 0; j < N; ++j) {
            for (int i = 0; i < N; ++i) {
                r += c[j * N + i] * (px[i] * py[j]);
            }
        }
        return r;
    }

private:
    static Grid grid(const QRectF &g)
    {
        Grid r;
        for (int j = 0; j < N; ++j) {
            for (int i = 0; i < N; ++i) {
                r[j * N + i] = QPointF(g.x() + g.width() * i / (N - 1), g.y() + g.height() * j / (N - 1));
            }
        }
        return r;
    }
    // blend every point with its neighbours
    static void smooth(Grid &d)
    {
        Grid r;
        for (int j = 0; j < N; ++j) {
            for (int i = 0; i < N; ++i) {
                QPointF sum;
                int n = 0;
                for (int y = std::max(0, j - 1); y <= std::min(N - 1, j + 1); ++y) {
                    for (int x = std::max(0, i - 1); x <= std::min(N - 1, i + 1); ++x) {
                        if (x != i || y != j) {
                            sum += d[y * N + x];
                            ++n;
                        }
                    }
                }
                r[j * N + i] = (sum + d[j * N + i] * n) / (2.0 * n);
            }
        }
        d = r;
    }
    static QPointF bound(const QPointF &v, qreal max) { return {std::clamp(v.x(), -max, max), std::clamp(v.y(), -max, max)}; }

    bool update(const QRectF &g, qreal time, const WobblyParams &p)
    {
        m_origin = grid(g);
        const qreal xl = g.width() / (N - 1), yl = g.height() / (N - 1);
        Grid acc;
        for (int j = 0; j < N; ++j) {
            for (int i = 0; i < N; ++i) {
                const int k = j * N + i;
                if (m_pin[k]) {
                    acc[k] = (m_origin[k] - m_pos[k]) * p.stiffness;
                    continue;
                }
                QPointF sum;
                int n = 0;
                const auto pull = [&](int x, int y, const QPointF &rest) {
                    if (x >= 0 && y >= 0 && x < N && y < N) {
                        sum += m_pos[y * N + x] - m_pos[k] - rest;
                        ++n;
                    }
                };
                pull(i - 1, j, QPointF(-xl, 0));
                pull(i + 1, j, QPointF(xl, 0));
                pull(i, j - 1, QPointF(0, -yl));
                pull(i, j + 1, QPointF(0, yl));
                acc[k] = sum * p.stiffness / n;
            }
        }
        smooth(acc);
        qreal accSum = 0, velSum = 0;
        for (int k = 0; k < N * N; ++k) {
            const QPointF a = bound(acc[k], p.maxAcceleration);
            m_vel[k] = a * time + m_vel[k] * p.drag;
            accSum += std::abs(a.x()) + std::abs(a.y());
        }
        smooth(m_vel);
        for (int k = 0; k < N * N; ++k) {
            m_vel[k] = bound(m_vel[k], p.maxVelocity);
            m_pos[k] += m_vel[k] * time * p.moveFactor;
            velSum += std::abs(m_vel[k].x()) + std::abs(m_vel[k].y());
        }
        for (int j = 0; j < N; ++j) {
            for (int i = 0; i < N; ++i) {
                const int k = j * N + i;
                if ((!m_free[0] && j < N - 1) || (!m_free[3] && j > 0)) {
                    m_pos[k].setY(m_origin[k].y());
                }
                if ((!m_free[1] && i < N - 1) || (!m_free[2] && i > 0)) {
                    m_pos[k].setX(m_origin[k].x());
                }
            }
        }
        return m_moving || accSum >= p.stopAcceleration || velSum >= p.stopVelocity;
    }

    Grid m_origin, m_pos, m_vel, m_left;
    qreal m_rest = -1;  // 0..1: easing out, -1: still moving
    std::array<bool, N * N> m_pin{};
    std::array<bool, 4> m_free{true, true, true, true};  // top, left, right, bottom
    QRectF m_start;
    std::chrono::milliseconds m_clock{0};
    bool m_live = false, m_moving = false;
};

} // namespace KWin
