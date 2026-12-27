#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float r;
    vec2 size;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    float lod = max(0.0, log2(max(r * 0.30, 1.0)));
    vec4 s = textureLod(source, qt_TexCoord0, lod); float w = 1.0;
    for (int j = 1; j <= 4; ++j) {
        float q = float(j) / 4.0, k = exp(-2.2 * q * q);
        for (int i = 0; i < 12; ++i) {
            float an = (float(i) + 0.5 * float(j)) * 0.52359878;
            vec2 p = qt_TexCoord0 + vec2(cos(an), sin(an)) * r * q / size;
            vec4 c = p.x < 0.0 || p.y < 0.0 || p.x > 1.0 || p.y > 1.0 ? vec4(0.0) : textureLod(source, p, lod);
            s += c * k; w += k;
        }
    }
    fragColor = s / w * qt_Opacity;
}
