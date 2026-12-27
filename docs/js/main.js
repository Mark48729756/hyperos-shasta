import { Scene } from "./scene.js";

const calm = matchMedia("(prefers-reduced-motion: reduce)");
const pointer = [0, 0], aim = [0, 0];
let scene = null, current = 0, last = 0, slow = 0, queued = false;

function frame(now) {
  queued = false;
  if (!scene) return;
  const dt = Math.min((now - last) / 1000, 0.1), length = document.documentElement.scrollHeight - innerHeight;
  last = now;
  const goal = calm.matches || length <= 0 ? 0 : Math.min(1, Math.max(0, scrollY / length));
  current += (goal - current) * (1 - Math.exp(-dt * 6));
  for (const i of [0, 1]) pointer[i] += (aim[i] - pointer[i]) * (1 - Math.exp(-dt * 4));
  scene.render(current, calm.matches ? 0 : now / 1000, pointer);

  // lower the resolution when the device cannot keep up
  slow = dt > 0.03 ? slow + 1 : Math.max(0, slow - 2);
  if (slow > 24 && scene.quality > 0.7) {
    scene.quality *= 0.8;
    slow = 0;
  }
  if (!calm.matches && !document.hidden) request();
}

function request() {
  if (queued) return;
  queued = true;
  requestAnimationFrame(frame);
}

async function start() {
  try {
    await document.fonts.load('800 300px "Inter"', "HyperOS");
    scene = new Scene(document.getElementById("stage"));
  } catch (error) {
    console.warn(error);
    document.body.classList.add("flat");
    return;
  }
  document.body.classList.add("live");
  scene.canvas.addEventListener("webglcontextlost", () => {
    scene = null;
    document.body.classList.replace("live", "flat");
  });
  for (const event of ["scroll", "resize"]) addEventListener(event, request, { passive: true });
  document.addEventListener("visibilitychange", request);
  addEventListener("pointermove", (e) => {
    if (e.pointerType !== "mouse") return;
    aim[0] = (e.clientX / innerWidth) * 2 - 1;
    aim[1] = 1 - (e.clientY / innerHeight) * 2;
  }, { passive: true });
  request();
}

start();
