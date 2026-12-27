#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float radius;     // px
    float bevel;
    float strength;
    float blurPx;
    float specular;   // 0..1.5
    float depth;      // 0..1.5
    float bodyAlpha;
    vec2 origin;
    vec2 screen;
    vec4 tint;
};
layout(binding = 1) uniform sampler2D source;

float sdRoundBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
vec4 over(vec4 P, vec3 rgb, float a) { a = clamp(a, 0.0, 1.0); return vec4(rgb * a, a) + P * (1.0 - a); }
vec4 tap(vec2 px) { return texture(source, clamp((origin + px) / screen, vec2(0.001), vec2(0.999))); }

void main() {
    vec2 P0 = qt_TexCoord0 * size;
    vec2 p = P0 - size * 0.5;
    vec2 hs = size * 0.5;
    float r = min(radius, min(hs.x, hs.y));
    float d = sdRoundBox(p, hs, r);
    float aa = 1.0 - smoothstep(-1.0, 0.6, d);
    if (aa <= 0.0) { fragColor = vec4(0.0); return; }

    vec2 e = vec2(1.0, 0.0);
    vec2 gr = vec2(sdRoundBox(p + e.xy, hs, r) - sdRoundBox(p - e.xy, hs, r),
                   sdRoundBox(p + e.yx, hs, r) - sdRoundBox(p - e.yx, hs, r));
    vec2 n = normalize(gr + 1e-5);

    float t = clamp(1.0 + d / bevel, 0.0, 1.0);
    float h = sqrt(max(1.0 - pow(1.0 - t, 2.0), 0.0));
    float slope = t > 0.0 ? clamp((1.0 - t) / max(h, 0.05), 0.0, 6.0) : 0.0;
    vec3 N = normalize(vec3(n * slope * smoothstep(0.0, 0.12, t), 1.0));

    vec3 rf = refract(vec3(0.0, 0.0, -1.0), N, 0.667);
    vec2 Q = P0 - rf.xy / max(abs(rf.z), 0.25) * strength * 0.9;

    vec3 col = vec3(0.0); float ac = 0.0, ws = 0.0;
    for (int i = 0; i < 24; i++) {
        float fi = float(i) + 0.5;
        float rr = sqrt(fi / 24.0);
        float a = fi * 2.39996323;
        float w = 1.0 - 0.55 * rr * rr;
        vec4 s = tap(Q + vec2(cos(a), sin(a)) * rr * blurPx);
        col += s.rgb * w; ac += s.a * w; ws += w;
    }
    col /= ws; ac /= ws;
    float lens = pow(t, 1.8);
    col.r = mix(col.r, tap(Q + n * 2.4 * lens).r, 0.45 * lens);
    col.b = mix(col.b, tap(Q - n * 2.4 * lens).b, 0.45 * lens);
    float l = dot(col, vec3(0.299, 0.587, 0.114));
    col = mix(vec3(l), col, 1.25);
    col = mix(tint.rgb, col, ac);
    col = mix(col, tint.rgb, tint.a);
    col += 0.05 * (1.0 - qt_TexCoord0.y) * specular;

    float Ab = max(bodyAlpha * ac, tint.a);
    vec4 P = vec4(col * Ab, Ab);

    vec2 l1 = normalize(vec2(-0.62, -0.78)), l2 = normalize(vec2(0.62, 0.78));
    float f1 = pow(max(dot(n, l1), 0.0), 1.15);
    float f2 = pow(max(dot(n, l2), 0.0), 1.5);
    float thin = smoothstep(-2.4, 0.0, d) * (1.0 - smoothstep(0.0, 0.9, d));
    float fres = pow(t, 2.4);
    P = over(P, vec3(1.0), fres * (0.10 + 0.26 * f1 + 0.12 * f2) * specular);
    P = over(P, vec3(1.0), thin * (0.30 + 0.50 * f1 + 0.30 * f2) * specular);
    float sky = smoothstep(0.62, 0.0, qt_TexCoord0.y) * (0.35 + 0.65 * h);
    P = over(P, vec3(0.86, 0.94, 1.0), sky * 0.12 * specular);
    float diag = qt_TexCoord0.x * size.x * 0.0035 - qt_TexCoord0.y * size.y * 0.0035;
    P = over(P, vec3(1.0), smoothstep(0.25, 0.0, abs(fract(diag * 0.5 + 0.12) - 0.5) - 0.18) * 0.04 * specular);
    float ring = smoothstep(-bevel * 0.5 - 2.0, -bevel * 0.5, d) * (1.0 - smoothstep(-bevel * 0.5, -bevel * 0.5 + 2.0, d));
    P = over(P, vec3(1.0), ring * 0.07 * specular);
    float inner = smoothstep(-bevel * 1.6, 0.0, d) * smoothstep(0.35, 1.0, qt_TexCoord0.y);
    P = over(P, vec3(0.0), inner * 0.14 * depth);

    fragColor = P * aa * qt_Opacity;
}
