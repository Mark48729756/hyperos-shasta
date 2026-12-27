// The lock screen card shows the visitor's own time in the chosen clock face.

const clock = document.getElementById("clock");
const faces = document.getElementById("faces");

function tick() {
  const now = new Date();
  const [hours, minutes] = [now.getHours(), now.getMinutes()].map((n) => String(n).padStart(2, "0"));
  clock.textContent = clock.dataset.face === "two" ? `${hours}\n${minutes}` : `${hours}:${minutes}`;
  clock.dateTime = `${hours}:${minutes}`;
}

faces.addEventListener("click", (event) => {
  const button = event.target.closest("button");
  if (!button) return;
  for (const other of faces.children) other.setAttribute("aria-pressed", other === button);
  clock.dataset.face = button.dataset.face;
  tick();
});

tick();
setInterval(tick, 1000);
