/*
    SPDX-FileCopyrightText: 2026 Embededly Inc.
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Dual Kawase blur, downsample pass
uniform sampler2D sampler;
uniform vec2 halfpixel;
uniform float offset;
varying vec2 texcoord0;
vec4 t(vec2 p) { return texture2D(sampler, p); }
void main(void)
{
    vec2 uv = texcoord0, o = halfpixel * offset;
    gl_FragColor = (t(uv) * 4.0 + t(uv - o) + t(uv + o) + t(uv + vec2(o.x, -o.y)) + t(uv + vec2(-o.x, o.y))) / 8.0;
}
