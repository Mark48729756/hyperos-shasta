/*
    SPDX-FileCopyrightText: 2026 Embededly Inc.
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Dissolves the snapshot of the old look; mixed.x: whole screen, mixed.y: top bar, bar: its share of the height
uniform sampler2D sampler;
uniform vec2 mixed;
uniform float bar;
varying vec2 texcoord0;
void main(void)
{
    float a = 1.0 - texcoord0.y < bar ? mixed.y : mixed.x;
    gl_FragColor = vec4(texture2D(sampler, texcoord0).rgb * a, a);
}
