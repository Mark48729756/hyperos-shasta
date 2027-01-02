#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float shut;
    float side;
    float rad;
    float lw;
    float blue;
};
const float PI = 3.14159265;

vec2 ellipse(vec2 p0, vec2 ab) {
    vec2 p = abs(p0), k = vec2(0.70710678);
    for (int i = 0; i < 3; ++i) {
        vec2 e = (ab.x * ab.x - ab.y * ab.y) * vec2(k.x * k.x * k.x, -k.y * k.y * k.y) / ab;
        vec2 r = k * ab - e, q = p - e;
        k = clamp((q * (length(r) / max(length(q), 1e-4)) + e) / ab, 0.0, 1.0);
        k /= max(length(k), 1e-4);
    }
    return vec2(length(p - k * ab), k.y * (p0.y < 0.0 ? -1.0 : 1.0));
}
float ring(vec2 p, float phi, float al) {
    float c = cos(phi), s = sin(phi), ca = cos(al), sa = sin(al); const float F = 3.0;
    p = vec2(-sa * p.x + ca * p.y, ca * p.x + sa * p.y) / rad;
    float k = F * F - s * s; vec2 ab = vec2(1.0 / sqrt(1.0 - s * s / (F * F)), max(abs(c) * F * F / k, 0.015));
    vec2 h = ellipse(p - vec2(0.0, c * F * s / k), ab);
    float z = h.y * (c < 0.0 ? -s : s);
    float w = 0.5 * lw * (1.0 + 0.30 * z);
    return clamp(w - h.x * rad + 0.5, 0.0, 1.0) * (0.78 + 0.22 * z * step(z, 0.0) + 0.22 * (1.0 - abs(s)) + 0.22 * max(z, 0.0));
}
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * side; float a = 0.0;
    for (int i = 0; i < 12; ++i) {
        float u = clamp(t - shut * (float(i) + 0.5) / 12.0, 0.0, 1.0);
        float a1 = pow(u, 0.78), a2 = u, a3 = pow(u, 1.28); a1 *= a1 * (3.0 - 2.0 * a1); a2 *= a2 * (3.0 - 2.0 * a2); a3 *= a3 * (3.0 - 2.0 * a3);
        float m = ring(p, 2.0 * PI * a1, 0.35 + 1.2 * u);
        m = max(m, ring(p, -2.0 * PI * a2, 2.25 + 0.9 * u));
        m = max(m, ring(p, 2.0 * PI * a3, 1.25 - 1.0 * u));
        a += m;
    }
    a = clamp(a / 12.0, 0.0, 1.0);
    vec3 c = mix(vec3(1.0), mix(vec3(0.04, 0.48, 1.0), vec3(0.30, 0.90, 1.0), clamp(0.5 + 0.5 * p.y / rad, 0.0, 1.0)), blue);
    fragColor = vec4(c * a, a) * qt_Opacity;
}