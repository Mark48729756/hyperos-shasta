const HEAD = `#version 300 es
precision highp float;
`;

// ---- sky -------------------------------------------------------------------

export const skyVertex = `${HEAD}
in vec2 corner;
out vec2 ndc;
void main() {
  ndc = corner * 2.0;
  gl_Position = vec4(ndc, 0.9999, 1.0);
}`;

export const skyFragment = `${HEAD}
in vec2 ndc;
out vec4 color;
uniform vec3 top, horizon, glow;
uniform vec2 sun;       // clip space
uniform float level;    // horizon line, clip space
uniform float aspect;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

void main() {
  float h = clamp((ndc.y - level) * 0.75, 0.0, 1.0);
  vec3 c = mix(horizon, top, pow(h, 0.62));
  float d = length((ndc - sun) * vec2(aspect, 1.0));
  c += glow * (0.55 * exp(-d * d * 1.6) + 0.35 * exp(-d * 3.2));
  c += (hash(gl_FragCoord.xy) - 0.5) / 255.0;
  color = vec4(c, 1.0);
}`;

// ---- dunes -----------------------------------------------------------------

export const duneVertex = `${HEAD}
in vec2 grid;
uniform mat4 viewProjection;
uniform vec2 origin;    // the mesh follows the camera in whole cells
out vec3 world;

// The valley along x = 0 stays low, ridges cross it between the scenes.
float height(vec2 p) {
  float side = smoothstep(3.0, 17.0, abs(p.x));
  float h = 1.5 * sin(p.x * 0.19 + p.y * 0.11) + 1.1 * sin(p.x * 0.31 - p.y * 0.17 + 1.7) + 0.6 * sin(p.y * 0.23 + 4.0);
  h = h * mix(0.35, 1.0, side) + side * (2.4 + 1.8 * sin(p.y * 0.07 + sign(p.x)));
  float k = mod(p.y + 9.0, 40.0) - 20.0;
  h += (2.5 + 0.7 * sin(p.x * 0.42 + p.y * 0.05) - 0.05 * abs(p.x)) * exp(-(k + 20.0) * (k + 20.0) / 14.0);
  h += (2.5 + 0.7 * sin(p.x * 0.42 + p.y * 0.05) - 0.05 * abs(p.x)) * exp(-(k - 20.0) * (k - 20.0) / 14.0);
  return h - 2.9;
}

void main() {
  vec2 p = grid + origin;
  world = vec3(p.x, height(p), p.y);
  gl_Position = viewProjection * vec4(world, 1.0);
}`;

export const duneFragment = `${HEAD}
in vec3 world;
out vec4 color;
uniform vec3 eye, near, middle, far, haze, light;

void main() {
  vec3 n = normalize(cross(dFdx(world), dFdy(world)));
  if (n.y < 0.0) n = -n;
  float distance = length(world - eye);
  float t = smoothstep(4.0, 62.0, distance);
  float up = smoothstep(-3.4, 4.0, world.y);
  vec3 c = mix(near, middle, clamp(up * 0.85 + t * 0.55, 0.0, 1.0));
  c = mix(c, far, clamp(t * up * 1.15, 0.0, 1.0));
  c *= 0.72 + 0.42 * max(dot(n, light), 0.0);
  c += far * 0.30 * pow(1.0 - max(dot(n, normalize(eye - world)), 0.0), 3.0);

  // contour lines, the signature of the default wallpaper
  float v = world.y * 3.4 + 0.35 * sin(world.x * 0.5) + 0.25 * sin(world.z * 0.4), w = fwidth(v);
  float line = 1.0 - smoothstep(0.0, 1.3, abs(fract(v - 0.5) - 0.5) / max(w, 1e-4));
  c *= 1.0 - 0.20 * line * (1.0 - smoothstep(0.25, 0.7, w));

  c = mix(c, haze, smoothstep(34.0, 96.0, distance));
  color = vec4(c, 1.0);
}`;

// ---- the title -----------------------------------------------------------------

export const quadVertex = `${HEAD}
in vec2 corner;
uniform mat4 viewProjection, model;
out vec2 uv;
void main() {
  uv = vec2(corner.x + 0.5, 0.5 - corner.y);
  gl_Position = viewProjection * model * vec4(corner, 0.0, 1.0);
}`;

export const glassFragment = `${HEAD}
in vec2 uv;
out vec4 color;
uniform sampler2D image;      // coverage of the lettering, mip levels act as a height field
uniform sampler2D backdrop;   // the frame so far, with mip levels
uniform vec2 screen;
uniform float strength, blur, white;

float cover(vec2 p) { return textureLod(image, p, 3.0).a; }

void main() {
  float mask = texture(image, uv).a;
  if (mask < 0.004) discard;
  vec2 e = 5.0 / vec2(textureSize(image, 0));
  vec2 n = vec2(cover(uv - vec2(e.x, 0.0)) - cover(uv + vec2(e.x, 0.0)), cover(uv + vec2(0.0, e.y)) - cover(uv - vec2(0.0, e.y)));
  float rim = smoothstep(0.06, 0.75, length(n));

  vec2 s = gl_FragCoord.xy / screen, off = -n * strength * vec2(screen.y / screen.x, 1.0);
  vec3 c = vec3(textureLod(backdrop, s + off * 1.08, blur).r, textureLod(backdrop, s + off, blur).g, textureLod(backdrop, s + off * 0.92, blur).b);
  c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, 1.18);
  c = mix(c, vec3(1.0), white);
  float lit = dot(normalize(n + 1e-5), normalize(vec2(-0.45, 0.89)));
  c += rim * (0.42 * pow(max(lit, 0.0), 2.0) + 0.20 * pow(max(-lit, 0.0), 3.0) + 0.05);
  color = vec4(c, 1.0) * mask;
}`;
