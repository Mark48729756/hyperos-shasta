#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float margin;
    float radius;      // px
    float strength;
    float bevel;
    float ior;
    float dispersion;
    float blurPx;
    float specular;
    float press;
    float saturation;
    vec4 tint;
    vec3 light;
};
layout(binding = 1) uniform sampler2D source;

const float HEIGHT = 0.8;

float sdf(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
vec2 sdfN(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    vec2 s = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
    if (q.x > 0.0 && q.y > 0.0) return s * normalize(q);
    return q.x > q.y ? vec2(s.x, 0.0) : vec2(0.0, s.y);
}
vec3 tap(vec2 f, float lod) {
    vec2 uv = (f + vec2(margin)) / (size + vec2(2.0 * margin));
    return textureLod(source, clamp(uv, vec2(0.001), vec2(0.999)), lod).rgb;
}

void main() {
    vec2 P0 = qt_TexCoord0 * size;
    vec2 p = P0 - size * 0.5;
    vec2 hs = size * 0.5;
    float r = min(radius, min(hs.x, hs.y));
    float d = sdf(p, hs, r);
    float aa = clamp(0.5 - d, 0.0, 1.0);
    if (aa <= 0.0) { fragColor = vec4(0.0); return; }

    float depth = max(-d, 0.0);
    float t = clamp(depth / max(bevel, 1.0), 0.0, 1.0);
    vec2 n = sdfN(p, hs, r);

    float u = 1.0 - t, u2 = u * u, u4 = u2 * u2;
    float base = max(1.0 - u4, 1e-4);
    float h = pow(base, 0.25);
    float slope = min(u2 * u / pow(base, 0.75) * HEIGHT, 4.0);
    float len = sqrt(1.0 + slope * slope);
    vec3 N = vec3(n * slope / len, 1.0 / len);

    float eta = 1.0 / ior, cosi = N.z;
    float k = 1.0 - eta * eta * (1.0 - cosi * cosi);
    vec3 T = eta * vec3(0.0, 0.0, -1.0) + (eta * cosi - sqrt(max(k, 0.0))) * N;
    float travel = strength + h * max(bevel, 1.0) * HEIGHT;
    vec2 off = T.xy / max(-T.z, 0.05) * travel;

    float lod = log2(max(blurPx, 1.0));
    vec3 col = vec3(tap(P0 + off * (1.0 + dispersion), lod).r,
                    tap(P0 + off, lod).g,
                    tap(P0 + off * (1.0 - dispersion), lod).b);
    float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
    col = mix(vec3(lum), col, saturation);
    col = mix(col, tint.rgb / max(tint.a, 0.004), tint.a + press * 0.06);

    vec3 L = normalize(light), V = vec3(0.0, 0.0, 1.0);
    vec3 H1 = normalize(L + V), H2 = normalize(vec3(-L.x, -L.y, L.z) + V);
    float tilt = 1.0 - N.z;
    float rim = exp(-depth / max(bevel * 0.16, 2.0));
    float s1 = pow(max(dot(N, H1), 0.0), 40.0) * 0.35, s2 = pow(max(dot(N, H2), 0.0), 40.0) * 0.2;
    float fres = tilt * tilt * 0.3;
    float lit = dot(n, normalize(L.xy + vec2(1e-4)));
    float line = smoothstep(2.0, 0.0, depth) * (0.12 + 0.18 * max(lit, 0.0));
    float r1 = pow(max(lit, 0.0), 3.0), r2 = pow(max(-lit, 0.0), 3.0) * 0.5;
    float spec = ((r1 + r2) * rim * 0.9 + s1 + s2) * specular * (1.0 + press * 0.6);
    col += vec3(spec * 0.9 + fres + line);

    fragColor = vec4(col * aa, aa) * qt_Opacity;
}
