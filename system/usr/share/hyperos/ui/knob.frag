#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec4 track;
    vec4 accent;
    vec4 rail;
    float glass;
    float dark;
    float px;
    float soft;
};

float caps(vec2 p, float hx, float r) { p.x = max(abs(p.x) - max(hx - r, 0.0), 0.0); return length(p) - r; }

vec4 line(vec2 s, float w) {
    float c = (track.x + track.y) * 0.5, h = (track.y - track.x) * 0.5;
    float m = 1.0 - smoothstep(-w, w, caps(s - vec2(c, 0.0), h, track.z));
    float e = w + 1.6 * soft;
    return mix(accent, rail * (1.0 - 0.45 * soft), smoothstep(-e, e, s.x - track.w)) * m;
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * size, hs = size * 0.5;
    float r = min(hs.x, hs.y), d = caps(p, hs.x, r), aa = clamp(0.5 - d * px, 0.0, 1.0);
    if (aa <= 0.0) { fragColor = vec4(0.0); return; }
    vec2 q = vec2(p.x - clamp(p.x, -(hs.x - r), hs.x - r), p.y);
    vec2 n = length(q) > 0.001 ? normalize(q) : vec2(0.0);
    float u = clamp(1.0 + d / r, 0.0, 1.0);
    float bend = pow(u, 5.0) * r * 0.84;
    vec2 s = p / vec2(1.18, 1.18 + 0.75 * soft * pow(abs(p.x) / hs.x, 2.5));
    float w = 0.5 + 1.6 * u * u * u;
    vec4 g = line(s - n * bend, w), cr = line(s - n * bend * 1.09, w), cb = line(s - n * bend * 0.91, w);
    vec4 t = vec4(mix(g.r, cr.r, 0.8), g.g, mix(g.b, cb.b, 0.8), g.a);
    t *= 1.0 - 0.45 * smoothstep(0.55, 0.95, u);

    vec4 body = vec4(vec3(1.0), 1.0) * mix(0.50, 0.16, dark);
    vec4 col = t + body * (1.0 - t.a);
    vec2 L = normalize(vec2(-0.5, -0.85)); float lit = dot(n, L), rim = smoothstep(0.80, 0.97, u);
    float shade = smoothstep(0.55, 1.0, u) * max(-lit, 0.0) * mix(0.10, 0.28, dark);
    col = vec4(col.rgb * (1.0 - shade), col.a + shade * (1.0 - col.a));
    float hi = rim * (0.30 + 0.70 * pow(max(lit, 0.0), 1.5) + 0.55 * pow(max(-lit, 0.0), 3.0));
    float gl = exp(-pow((p.y + r * 0.62) / (r * 0.13), 2.0)) * smoothstep(hs.x - r * 0.3, hs.x - r * 1.5, abs(p.x)) * 0.55;
    hi = clamp(hi + gl, 0.0, 1.0);
    col = col * (1.0 - hi) + vec4(hi);
    float edge = smoothstep(1.3, 0.0, -d) * mix(0.16, 0.05, dark);
    col = vec4(col.rgb * (1.0 - edge), col.a + edge * (1.0 - col.a));

    float cap = 1.0 - smoothstep(0.0, 1.0, glass);
    col = mix(col, vec4(1.0), cap);
    fragColor = col * aa * qt_Opacity;
}
