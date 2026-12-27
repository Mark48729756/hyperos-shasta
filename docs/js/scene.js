import { lookAt, mix, multiply, perspective, place, track } from "./math.js";
import * as shaders from "./shaders.js";

const GRID_X = 170, GRID_Z = 190, CELL_X = 0.62, CELL_Z = 0.62;
const TITLE = [0, 3.05, -14];

const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
const [TOP, HORIZON, GLOW, FAR, MIDDLE, NEAR] = ["#25084f", "#c23a5e", "#ff8a3c", "#ffb040", "#ee5b2c", "#5c1358"].map(rgb);
const HAZE = HORIZON.map((v, i) => mix(v, FAR[i], 0.22));

// The camera flight over the length of the page, 0 to 1.
const EYE = [[0, [0, 1.7, 7]], [0.32, [-9.5, 2.0, -3.5]], [0.52, [-1.5, 2.3, -5.2]], [0.72, [9.5, 2.8, -4]], [1, [0, 6.6, 8]]];
const TARGET = [[0, [0, 2.7, -14]], [0.32, [-2.6, 2.9, -14]], [0.52, [0.6, 2.9, -14]], [0.72, [2.6, 2.9, -14]], [1, [0, 2.2, -14]]];

export class Scene {
  constructor(canvas) {
    const gl = canvas.getContext("webgl2", { antialias: true, alpha: false, powerPreference: "high-performance" });
    if (!gl) throw new Error("WebGL 2 is not available");
    this.canvas = canvas;
    this.gl = gl;
    this.anisotropy = gl.getExtension("EXT_texture_filter_anisotropic");
    this.textures = {};
    this.quality = Math.min(window.devicePixelRatio || 1, 1.75);

    this.sky = this.program(shaders.skyVertex, shaders.skyFragment);
    this.dunes = this.program(shaders.duneVertex, shaders.duneFragment);
    this.glass = this.program(shaders.quadVertex, shaders.glassFragment);
    this.buildMeshes();
    this.backdrop = gl.createTexture();
    this.text("title", "HyperOS", '800 300px "Inter"', -10);
    this.resize();
  }

  // ---- resources -----------------------------------------------------------

  program(vertex, fragment) {
    const gl = this.gl, id = gl.createProgram();
    for (const [type, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) {
      const shader = gl.createShader(type);
      gl.shaderSource(shader, source);
      gl.compileShader(shader);
      if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(shader));
      gl.attachShader(id, shader);
    }
    gl.bindAttribLocation(id, 0, "corner");
    gl.bindAttribLocation(id, 1, "grid");
    gl.linkProgram(id);
    if (!gl.getProgramParameter(id, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(id));
    const uniforms = {};
    for (let i = 0; i < gl.getProgramParameter(id, gl.ACTIVE_UNIFORMS); i++) {
      const { name, type } = gl.getActiveUniform(id, i), at = gl.getUniformLocation(id, name);
      uniforms[name] = {
        [gl.FLOAT]: (v) => gl.uniform1f(at, v), [gl.FLOAT_VEC2]: (v) => gl.uniform2fv(at, v), [gl.FLOAT_VEC3]: (v) => gl.uniform3fv(at, v),
        [gl.FLOAT_VEC4]: (v) => gl.uniform4fv(at, v), [gl.FLOAT_MAT4]: (v) => gl.uniformMatrix4fv(at, false, v), [gl.SAMPLER_2D]: (v) => gl.uniform1i(at, v),
      }[type];
    }
    return { id, set: (values) => { for (const name in values) uniforms[name]?.(values[name]); } };
  }

  buildMeshes() {
    const gl = this.gl;
    this.quadMesh = gl.createVertexArray();
    gl.bindVertexArray(this.quadMesh);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-0.5, -0.5, 0.5, -0.5, -0.5, 0.5, 0.5, 0.5]), gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);

    const points = new Float32Array(GRID_X * GRID_Z * 2), index = new Uint32Array((GRID_X - 1) * (GRID_Z - 1) * 6);
    let p = 0, n = 0;
    for (let z = 0; z < GRID_Z; z++) {
      for (let x = 0; x < GRID_X; x++) {
        // cells grow with the distance: detail is only needed close to the camera
        points[p++] = (x - (GRID_X - 1) / 2) * CELL_X * (0.45 + (0.9 * z) / GRID_Z);
        points[p++] = 8 - z * CELL_Z * (0.35 + (0.75 * z) / GRID_Z);
      }
    }
    for (let z = 0; z < GRID_Z - 1; z++) {
      for (let x = 0; x < GRID_X - 1; x++) {
        const a = z * GRID_X + x, b = a + GRID_X;
        index.set([a, a + 1, b, b, a + 1, b + 1], n);
        n += 6;
      }
    }
    this.duneMesh = gl.createVertexArray();
    this.duneCount = n;
    gl.bindVertexArray(this.duneMesh);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER, points, gl.STATIC_DRAW);
    gl.enableVertexAttribArray(1);
    gl.vertexAttribPointer(1, 2, gl.FLOAT, false, 0, 0);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, index, gl.STATIC_DRAW);
    gl.bindVertexArray(null);
  }

  upload(name, source) {
    const gl = this.gl;
    const texture = this.textures[name] ?? (this.textures[name] = { id: gl.createTexture() });
    texture.aspect = source.width / source.height;
    gl.bindTexture(gl.TEXTURE_2D, texture.id);
    gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, source);
    gl.generateMipmap(gl.TEXTURE_2D);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    if (this.anisotropy) gl.texParameterf(gl.TEXTURE_2D, this.anisotropy.TEXTURE_MAX_ANISOTROPY_EXT, 8);
  }

  text(name, string, font, spacing = 0) {
    const canvas = document.createElement("canvas"), context = canvas.getContext("2d");
    context.font = font;
    if ("letterSpacing" in context) context.letterSpacing = `${spacing}px`;
    canvas.width = Math.ceil(context.measureText(string).width) + 80;
    canvas.height = 420;
    context.font = font;
    if ("letterSpacing" in context) context.letterSpacing = `${spacing}px`;
    context.fillStyle = "#fff";
    context.textAlign = "center";
    context.textBaseline = "alphabetic";
    context.fillText(string, canvas.width / 2, 300);
    this.upload(name, canvas);
  }

  resize() {
    const gl = this.gl, width = Math.round(this.canvas.clientWidth * this.quality), height = Math.round(this.canvas.clientHeight * this.quality);
    if (!width || (this.canvas.width === width && this.canvas.height === height)) return;
    this.canvas.width = width;
    this.canvas.height = height;
    gl.bindTexture(gl.TEXTURE_2D, this.backdrop);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB8, width, height, 0, gl.RGB, gl.UNSIGNED_BYTE, null);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  }

  // ---- drawing helpers -------------------------------------------------------

  bind(unit, id) {
    this.gl.activeTexture(this.gl.TEXTURE0 + unit);
    this.gl.bindTexture(this.gl.TEXTURE_2D, id);
  }

  // Everything drawn so far becomes the backdrop of the next glass surfaces.
  capture() {
    const gl = this.gl;
    this.bind(1, this.backdrop);
    gl.copyTexSubImage2D(gl.TEXTURE_2D, 0, 0, 0, 0, 0, this.canvas.width, this.canvas.height);
    gl.generateMipmap(gl.TEXTURE_2D);
  }

  glassLetters(name, model) {
    const gl = this.gl;
    gl.useProgram(this.glass.id);
    this.bind(0, this.textures[name].id);
    this.bind(1, this.backdrop);
    this.glass.set({ viewProjection: this.view, model, image: 0, backdrop: 1, screen: [this.canvas.width, this.canvas.height], strength: 0.055, white: 0.34, blur: 1.6 });
    gl.bindVertexArray(this.quadMesh);
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  }

  // ---- frame -------------------------------------------------------------------

  render(at, time, pointer) {
    this.resize();
    const gl = this.gl, { width, height } = this.canvas, aspect = width / height, tall = aspect < 0.95;
    const eye = track(EYE, at).slice(), target = track(TARGET, at);
    if (tall) {
      // narrow screens: a gentler arc from further away keeps the word in view
      eye[0] *= 0.55;
      eye[2] = mix(eye[2], 7, 0.55);
    }
    eye[0] += pointer[0] * 0.6;
    eye[1] += pointer[1] * 0.3;
    const fov = tall ? 0.9 : 0.72, shift = [0, tall ? 0.2 : 0.1];
    this.view = multiply(perspective(fov, aspect, 0.2, 260, ...shift), lookAt(eye, target));

    const pitch = Math.atan2(target[1] - eye[1], Math.hypot(target[0] - eye[0], target[2] - eye[2]));
    const yaw = Math.atan2(target[0] - eye[0], eye[2] - target[2]);
    const level = -Math.tan(pitch) / Math.tan(fov / 2) + shift[1];

    gl.viewport(0, 0, width, height);
    gl.disable(gl.BLEND);
    gl.disable(gl.DEPTH_TEST);
    gl.depthMask(true);
    gl.clear(gl.DEPTH_BUFFER_BIT);
    gl.useProgram(this.sky.id);
    this.sky.set({ top: TOP, horizon: HORIZON, glow: GLOW, level, aspect, sun: [(0.28 - yaw * 1.4) / Math.max(aspect, 0.8), level + 0.18] });
    gl.bindVertexArray(this.quadMesh);
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);

    gl.enable(gl.DEPTH_TEST);
    gl.useProgram(this.dunes.id);
    this.dunes.set({
      viewProjection: this.view, origin: [Math.round(eye[0] / 4) * 4, Math.round(eye[2] / 4) * 4], eye, near: NEAR, middle: MIDDLE, far: FAR,
      haze: HAZE, light: [0.38, 0.72, 0.58],
    });
    gl.bindVertexArray(this.duneMesh);
    gl.drawElements(gl.TRIANGLES, this.duneCount, gl.UNSIGNED_INT, 0);

    // the title refracts everything drawn before it and still hides behind the dunes in front
    const reach = 2 * (7 - TITLE[2]) * Math.tan(fov / 2) * aspect, letters = this.textures.title;
    const size = Math.min(5.4, (0.98 * reach) / letters.aspect), [x, y, z] = TITLE;
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    gl.depthMask(false);
    this.capture();
    this.glassLetters("title", place(x, y + Math.sin(time * 0.4) * 0.05, z, size * letters.aspect, size));
  }
}
