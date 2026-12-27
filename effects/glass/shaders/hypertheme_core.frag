#version 140
// SPDX-FileCopyrightText: 2026 Embededly Inc.
// SPDX-License-Identifier: GPL-2.0-or-later
uniform sampler2D sampler;
uniform vec2 mixed;
uniform float bar;
in vec2 texcoord0;
out vec4 fragColor;
void main(void)
{
    float a = 1.0 - texcoord0.y < bar ? mixed.y : mixed.x;
    fragColor = vec4(texture(sampler, texcoord0).rgb * a, a);
}
