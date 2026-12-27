/*
    SPDX-FileCopyrightText: 2026 Embededly Inc.
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Dual Kawase blur, upsample pass
uniform sampler2D sampler;
uniform vec2 halfpixel;
uniform float offset;
varying vec2 texcoord0;
vec4 t(vec2 p) { return texture2D(sampler, p); }
void main(void)
{
    vec2 uv = texcoord0, o = halfpixel * offset;
    gl_FragColor = (t(uv + vec2(-o.x * 2.0, 0.0)) + t(uv + vec2(o.x * 2.0, 0.0)) + t(uv + vec2(0.0, o.y * 2.0)) + t(uv + vec2(0.0, -o.y * 2.0))
          + (t(uv + vec2(-o.x, o.y)) + t(uv + o) + t(uv + vec2(o.x, -o.y)) + t(uv - o)) * 2.0) / 12.0;
}
