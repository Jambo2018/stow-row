const demo = document.querySelector(".demo");
const toggle = demo.querySelector("button");

toggle.addEventListener("click", () => {
  const collapsed = demo.classList.toggle("collapsed");
  toggle.setAttribute("aria-pressed", String(collapsed));
  toggle.textContent = collapsed ? toggle.dataset.close : toggle.dataset.open;
});
