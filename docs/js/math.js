// Column-major 4x4 matrices, just enough for the scene.

export function multiply(a, b) {
  const out = new Float32Array(16);
  for (let c = 0; c < 4; c++) {
    for (let r = 0; r < 4; r++) {
      out[c * 4 + r] = a[r] * b[c * 4] + a[4 + r] * b[c * 4 + 1] + a[8 + r] * b[c * 4 + 2] + a[12 + r] * b[c * 4 + 3];
    }
  }
  return out;
}

// shiftX and shiftY move the image in clip space without changing the perspective.
export function perspective(fovY, aspect, near, far, shiftX = 0, shiftY = 0) {
  const f = 1 / Math.tan(fovY / 2);
  const out = new Float32Array(16);
  out[0] = f / aspect;
  out[5] = f;
  out[8] = -shiftX;
  out[9] = -shiftY;
  out[10] = (far + near) / (near - far);
  out[11] = -1;
  out[14] = (2 * far * near) / (near - far);
  return out;
}

export function lookAt(eye, target) {
  const z = normalize([eye[0] - target[0], eye[1] - target[1], eye[2] - target[2]]);
  const x = normalize([z[2], 0, -z[0]]);
  const y = [z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0]];
  return new Float32Array([
    x[0], y[0], z[0], 0,
    x[1], y[1], z[1], 0,
    x[2], y[2], z[2], 0,
    -dot(x, eye), -dot(y, eye), -dot(z, eye), 1,
  ]);
}

// Position, rotation around Y then X, and size of a quad.
export function place(x, y, z, width, height, yaw = 0, pitch = 0) {
  const cy = Math.cos(yaw), sy = Math.sin(yaw), cx = Math.cos(pitch), sx = Math.sin(pitch);
  return new Float32Array([
    cy * width, 0, -sy * width, 0,
    sy * sx * height, cx * height, cy * sx * height, 0,
    sy * cx, -sx, cy * cx, 0,
    x, y, z, 1,
  ]);
}

export const mix = (a, b, t) => a + (b - a) * t;
const ease = (t) => t * t * (3 - 2 * t);

// Interpolates between keys [[position, value | array], ...].
export function track(keys, at) {
  if (at <= keys[0][0]) return keys[0][1];
  for (let i = 1; i < keys.length; i++) {
    if (at <= keys[i][0]) {
      const t = ease((at - keys[i - 1][0]) / (keys[i][0] - keys[i - 1][0]));
      const a = keys[i - 1][1], b = keys[i][1];
      return Array.isArray(a) ? a.map((v, n) => mix(v, b[n], t)) : mix(a, b, t);
    }
  }
  return keys[keys.length - 1][1];
}

function dot(a, b) {
  return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}

function normalize(v) {
  const n = Math.hypot(...v) || 1;
  return v.map((c) => c / n);
}
