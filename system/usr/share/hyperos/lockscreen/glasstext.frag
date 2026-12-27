#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float margin;
    vec2 size;
    float bevel;
    float strength;
    float blurPx;
    float white;
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D mask;

float m(vec2 p) { return texture(mask, clamp(p / size, vec2(0.0), vec2(1.0))).a; }
vec3 bg(vec2 p, float lod) { return textureLod(source, clamp((p + vec2(margin)) / (size + vec2(2.0 * margin)), vec2(0.002), vec2(0.998)), lod).rgb; }

void main() {
    vec2 P = qt_TexCoord0 * size;
    float a = m(P);
    vec2 g = vec2(0.0); float inside = 0.0;
    for (int j = 1; j <= 3; ++j) {
        float r = bevel * float(j) / 3.0;
        for (int i = 0; i < 16; ++i) {
            float an = (float(i) + 0.5 * float(j)) * 0.39269908;
            vec2 d = vec2(cos(an), sin(an));
            float s = m(P + d * r);
            g += d * (1.0 - s); inside += s;
        }
    }
    inside /= 48.0;
    float t = clamp((inside - 0.46) * 1.95, 0.0, 1.0);
    float gl = length(g);
    vec2 n = gl > 1e-3 ? g / gl : vec2(0.0);
    float u = 1.0 - t, slope = min(u * u * u * 2.2, 2.6) * smoothstep(0.0, 3.0, gl);
    vec3 N = normalize(vec3(n * slope, 1.0));

    vec2 off = -N.xy * strength * smoothstep(0.35, 0.95, a);
    float lod = log2(max(blurPx, 1.0));
    vec3 col = vec3(bg(P + off * 1.10, lod).r, bg(P + off, lod).g, bg(P + off * 0.90, lod).b);
    float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
    col = mix(vec3(lum), col, 1.30);
    col = mix(col, vec3(1.0), white);

    vec2 L = normalize(vec2(-0.55, -0.83));
    float lit = dot(n, L), rim = smoothstep(0.55, 0.0, t) * smoothstep(0.55, 1.0, a);
    col += vec3(pow(max(lit, 0.0), 2.0) * rim * 0.62 + pow(max(-lit, 0.0), 2.5) * rim * 0.34 + rim * 0.10);
    col -= vec3(0.10) * smoothstep(0.9, 0.35, t) * (1.0 - rim) * max(-lit, 0.0) * smoothstep(0.55, 1.0, a);

    float s = 0.0, w = 0.0; vec2 Q = P - vec2(0.0, bevel * 0.75);
    for (int j = 0; j < 4; ++j) {
        float r = bevel * (0.35 + 0.80 * float(j)), k = exp(-0.42 * float(j));
        for (int i = 0; i < 12; ++i) {
            float an = (float(i) + 0.37 * float(j)) * 0.52359878;
            s += k * textureLod(mask, clamp((Q + vec2(cos(an), sin(an)) * r) / size, vec2(0.0), vec2(1.0)), 2.5).a; w += k;
        }
    }
    float sh = (1.0 - a) * pow(s / w, 1.35) * 0.26;
    fragColor = vec4(clamp(col, 0.0, 1.0) * a, a + sh) * qt_Opacity;
}
