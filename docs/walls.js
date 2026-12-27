// The wallpaper card: a click on a thumbnail shows that wallpaper across the card.

const card = document.querySelector(".walls");

card.addEventListener("click", (event) => {
  const button = event.target.closest("button");
  if (!button) return;
  for (const other of button.parentElement.children) other.setAttribute("aria-pressed", other === button);
  for (const wall of card.querySelectorAll("i")) wall.classList.toggle("on", wall.dataset.wall === button.dataset.wall);
});
