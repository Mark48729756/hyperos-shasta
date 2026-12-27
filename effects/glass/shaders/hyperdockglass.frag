/*
    SPDX-FileCopyrightText: 2026 Embededly Inc.
    SPDX-License-Identifier: GPL-2.0-or-later
*/

varying vec2 texcoord0;

#include "colormanagement.glsl"
#include "saturation.glsl"

uniform sampler2D sampler;  // window texture, unit 0
uniform sampler2D backdrop;  // captured backdrop, unit 1
uniform vec2  winSize;  // window size, px
uniform vec4  srcRect;  // captured area in window px: x, y, w, h
uniform float plateOpacity;
uniform float pxScale;  // device pixels per logical pixel
uniform vec4  plate;  // plate in window px: x, y, w, h
uniform float radius;
uniform float strength;
uniform float bevel;
uniform float ior;
uniform float dispersion;
uniform float blurPx;
uniform float specular;
uniform float satur;
uniform float tintAlpha;
uniform float density;  // 0 = clear, 1 = almost solid
uniform int   yInverted;
uniform int   quality;  // 2 = full, 1 = blur only, 0 = opaque
uniform vec3  solid;  // plate colour when quality is 0
uniform float term;  // title bar height of terminal windows, px; 0 elsewhere
uniform float chain;  // 1 = the backdrop is already blurred

const float HEIGHT = 0.8;
vec4 gPlate; float gRadius; bool gAdapt = false;
vec3 gWhite = vec3(1.0);  // white as it currently reaches the screen (darker when dimmed); highlights are derived from it

float sdf(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r; }
vec2 sdfN(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    vec2 s = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
    if (q.x > 0.0 && q.y > 0.0) return s * normalize(q);
    return q.x > q.y ? vec2(s.x, 0.0) : vec2(0.0, s.y);
}
// wobble: offsets of the 16 Bezier control points, px, two per vec4
uniform float wobOn;
uniform vec4 wob0;
uniform vec4 wob1;
uniform vec4 wob2;
uniform vec4 wob3;
uniform vec4 wob4;
uniform vec4 wob5;
uniform vec4 wob6;
uniform vec4 wob7;
vec2 gShift = vec2(0.0);
vec3 tap(vec2 f, float lod) {
    vec2 uv = clamp((f + gShift - srcRect.xy) / srcRect.zw, vec2(0.002), vec2(0.998));
    return textureLod(backdrop, vec2(uv.x, 1.0 - uv.y), lod).rgb;  // the captured frame is stored bottom-up
}

// light blur: four diagonal taps on a sharper mip level
vec3 soft(vec2 f, float lod) {
    if (chain > 0.5) return tap(f, 0.0);
    float l = max(lod - 1.0, 0.0), r = max(blurPx * 0.62, 0.5);
    return (tap(f + vec2(r, r), l) + tap(f + vec2(-r, r), l) + tap(f + vec2(r, -r), l) + tap(f - vec2(r, r), l)) * 0.25;
}

// Glass body. Returns a premultiplied colour
// Marker cells drawn by the client: plate geometry from the very same frame
vec4 cell(int i) {
    vec2 q = (vec2(floor(winSize.x / pxScale * 0.5) - 8.0 + 4.0 * float(i), winSize.y / pxScale - 3.0)) * pxScale / winSize;
    return floor(texture2D(sampler, vec2(q.x, yInverted == 1 ? q.y : 1.0 - q.y)) * 255.0 + 0.5);
}
float dec(vec4 c) { return ((c.r * 256.0 + c.g) / 4.0 - 4096.0) * pxScale; }
bool marked(vec4 c) { return abs(c.b - 173.0) < 1.5 && c.a > 253.0; }

// White labels on top: darken backdrops that are too bright
vec3 adapt(vec3 c) {
    if (!gAdapt) return c;
    // the threshold follows the current white level
    vec3 y = vec3(0.2126, 0.7152, 0.0722);
    float l = dot(c, y), p = 0.38 * dot(gWhite, y);
    return l > p ? c * (p + (l - p) * 0.24) / l : c;
}

vec4 glass(vec2 P0)
{
    vec2 hs = gPlate.zw * 0.5;
    vec2 p = P0 - (gPlate.xy + hs);
    float r = min(gRadius, min(hs.x, hs.y));
    float d = sdf(p, hs, r);
    float aa = clamp(0.5 - d, 0.0, 1.0);
    if (aa <= 0.0) return vec4(0.0);
    if (quality < 2 || r < 0.5) {  // square corners: full screen sheet, no rim
        float edge = r < 0.5 ? 0.0 : smoothstep(2.0, 0.0, -d) * 0.22;
        vec3 c = quality == 0 ? solid * gWhite : mix(soft(P0, log2(max(blurPx, 1.0))), gWhite, tintAlpha);
        if (quality > 0) c = mix(c, solid * gWhite, density);
        return vec4((adapt(c) + edge * gWhite) * aa, aa);
    }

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
    vec3 col = soft(P0 + off, lod);
    if (t < 1.0) {  // dispersion only at the rim
        col.r = soft(P0 + off * (1.0 + dispersion), lod).r;
        col.b = soft(P0 + off * (1.0 - dispersion), lod).b;
    }
    float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
    col = mix(vec3(lum), col, satur);
    col = adapt(mix(mix(col, gWhite, tintAlpha), solid * gWhite, density));

    vec3 L = normalize(vec3(-0.55, -0.70, 0.45)), V = vec3(0.0, 0.0, 1.0);
    vec3 H1 = normalize(L + V), H2 = normalize(vec3(-L.x, -L.y, L.z) + V);
    float tilt = 1.0 - N.z;
    float rim = exp(-depth / max(bevel * 0.16, 2.0));
    float s1 = pow(max(dot(N, H1), 0.0), 40.0) * 0.35, s2 = pow(max(dot(N, H2), 0.0), 40.0) * 0.2;
    float fres = tilt * tilt * 0.3;
    float lit = dot(n, normalize(L.xy + vec2(1e-4)));
    float line = smoothstep(2.0, 0.0, depth) * (0.12 + 0.18 * max(lit, 0.0));
    float r1 = pow(max(lit, 0.0), 3.0), r2 = pow(max(-lit, 0.0), 3.0) * 0.5;
    float spec = ((r1 + r2) * rim * 0.9 + s1 + s2) * specular;
    col += (spec * 0.9 + fres + line) * gWhite;
    return vec4(col * aa, aa);
}

// Clear dock icon: refracts the backdrop at the rim, no tint or reflections. b: x, y, size, px
vec4 lens(vec2 P0, vec3 b) {
    float hs = b.z * 0.5; vec2 p = P0 - b.xy - vec2(hs), q = abs(p) / hs;
    if (q.x >= 1.02 || q.y >= 1.02) return vec4(0.0);
    vec2 q3 = q * q * q; float f = pow(dot(q3, q) + 1e-6, 0.25), d = (1.0 - f) * hs;  // superellipse of degree 4, matches the icon tile
    float aa = clamp(d + 0.5, 0.0, 1.0);
    if (aa <= 0.0) return vec4(0.0);
    vec2 n = normalize(q3 * vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0) + vec2(1e-5));
    float u = 1.0 - clamp(d / (hs * 0.62), 0.0, 1.0);
    vec2 off = -n * u * u * hs * 0.27;  // towards the centre; 0.27 < 0.62 / 2 keeps the mapping monotonic, so nothing appears twice
    vec3 c = soft(P0 + off, 0.0); float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));  // same saturation as the dock glass
    return vec4(clamp(mix(vec3(lum), c, satur), 0.0, 1.0), 1.0) * aa;
}

uniform vec4 modulation;

void main(void)
{
    vec2 p01 = vec2(texcoord0.x, yInverted == 1 ? texcoord0.y : 1.0 - texcoord0.y);
    vec4 m0 = cell(0), m4 = cell(4);
    bool many = abs(m0.b - 179.0) < 1.5 && m0.a > 253.0;  // several plates, five cells each
    bool mk = (marked(m0) || many) && marked(m4);
    vec4 lh = cell(5); int lenses = mk && !many && abs(lh.b - 181.0) < 1.5 && lh.a > 253.0 ? int(lh.r) : 0;  // number of clear icons, three cells each
    vec2 lp = p01 * winSize / pxScale, o = vec2(floor(winSize.x / pxScale * 0.5) - 10.0, winSize.y / pxScale - 5.0);
    float hide = many ? 281.0 : lenses > 0 ? 25.0 + 12.0 * float(lenses) : 21.0;
    vec2 tc = texcoord0;
    if (mk && lp.x > o.x - 1.0 && lp.x < o.x + hide && lp.y > o.y - 1.0)  // hide the marker cells
        tc.x -= (hide + 3.0) * pxScale / winSize.x;
    vec4 tex = texture2D(sampler, tc);
    tex = sourceEncodingToNitsInDestinationColorspace(tex);
    tex = adjustSaturation(tex);
    tex *= modulation;
    tex = nitsToDestinationEncoding(tex);

    gWhite = clamp(nitsToDestinationEncoding(sourceEncodingToNitsInDestinationColorspace(vec4(1.0))).rgb, 0.0, 1.0);
    if (wobOn > 0.5) {  // sample the backdrop where the pixel really is
        vec2 a = 1.0 - p01;
        vec4 bx = vec4(a.x * a.x * a.x, 3.0 * a.x * a.x * p01.x, 3.0 * a.x * p01.x * p01.x, p01.x * p01.x * p01.x);
        vec4 by = vec4(a.y * a.y * a.y, 3.0 * a.y * a.y * p01.y, 3.0 * a.y * p01.y * p01.y, p01.y * p01.y * p01.y);
        gShift = by.x * (bx.x * wob0.xy + bx.y * wob0.zw + bx.z * wob1.xy + bx.w * wob1.zw) + by.y * (bx.x * wob2.xy + bx.y * wob2.zw + bx.z * wob3.xy + bx.w * wob3.zw)
               + by.z * (bx.x * wob4.xy + bx.y * wob4.zw + bx.z * wob5.xy + bx.w * wob5.zw) + by.w * (bx.x * wob6.xy + bx.y * wob6.zw + bx.z * wob7.xy + bx.w * wob7.zw);
    }
    float op = plateOpacity;
    gPlate = plate; gRadius = radius;
    if (mk) {
        gPlate = vec4(dec(m0), dec(cell(1)), dec(cell(2)), dec(cell(3)));
        gRadius = m4.r * pxScale; op = m4.g / 255.0;
    }
    if (mk && many) {  // the nearest plate wins
        vec2 P = p01 * winSize; float best = 1e9; op = 0.0; gAdapt = true;
        for (int i = 0; i < 14; i++) {
            vec4 a = cell(i * 5), e = cell(i * 5 + 4);
            if (!(abs(a.b - 179.0) < 1.5 && marked(e))) break;
            if (e.g < 1.0) continue;
            vec4 q = vec4(dec(a), dec(cell(i * 5 + 1)), dec(cell(i * 5 + 2)), dec(cell(i * 5 + 3)));
            float r = min(e.r * pxScale, min(q.z, q.w) * 0.5), d = sdf(P - q.xy - q.zw * 0.5, q.zw * 0.5, r);
            if (d < best) { best = d; gPlate = q; gRadius = e.r * pxScale; op = e.g / 255.0; }
        }
    }
    if (term > 0.5) {
        gAdapt = true;
        vec2 P = p01 * winSize;
        if (P.y < term) {  // title bar: drop its solid background, keep the buttons and the caption
            vec3 base = texture2D(sampler, vec2(1.0 - 40.0 * pxScale / winSize.x, tc.y)).rgb, own = texture2D(sampler, tc).rgb;
            float a = smoothstep(0.05, 0.30, distance(own, base)) * step(3.0 * pxScale, P.x) * step(3.0 * pxScale, P.y) * step(P.x, winSize.x - 3.0 * pxScale);
            vec2 lq = P / pxScale, bc = vec2(24.0 + 28.0 * clamp(floor((lq.x - 24.0) / 28.0 + 0.5), 0.0, 2.0), 18.0), bd = lq - bc;
            if (lq.x < 94.0) {  // cut the buttons out as exact circles to avoid a fringe
                float bl = length(bd);
                vec2 q = P - (bl > 7.0 ? bd * (1.0 - 7.0 / bl) : vec2(0.0)) * pxScale;
                tex = vec4(texture2D(sampler, vec2(q.x / winSize.x, yInverted == 1 ? q.y / winSize.y : 1.0 - q.y / winSize.y)).rgb, 1.0) * clamp((8.7 - bl) * pxScale + 0.5, 0.0, 1.0) * modulation.a;
            } else tex = vec4(gWhite, 1.0) * a * 0.92 * modulation.a;
            tex += vec4(vec3(18.0, 20.0, 28.0) / 255.0 * gWhite * 0.5, 0.5) * modulation.a * (1.0 - tex.a);  // same tint as the terminal page
        }
        vec2 hs = winSize * 0.5;
        tex *= clamp(0.5 - sdf(P - hs, hs, min(radius, min(hs.x, hs.y))), 0.0, 1.0);
    }
    vec4 g = glass(p01 * winSize) * modulation.a * op;
    if (lenses > 0 && quality == 2) {
        vec2 P = p01 * winSize;
        for (int i = 0; i < 24; i++) {
            if (i >= lenses) break;
            vec4 cs = cell(8 + i * 3);
            if (!marked(cs)) continue;
            vec3 b = vec3(dec(cell(6 + i * 3)), dec(cell(7 + i * 3)), dec(cs));
            if (b.z < 8.0) continue;
            vec4 z = lens(P, b);
            if (z.a > 0.0) { g = mix(g, vec4(z.rgb / z.a, 1.0) * modulation.a, z.a); break; }
        }
    }
    gl_FragColor = tex + g * (1.0 - tex.a);  // icons are painted on top of the glass
}
