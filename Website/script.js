const all = (selector) => [...document.querySelectorAll(selector)];
const press = (buttons, chosen) => buttons.forEach((b) => b.setAttribute("aria-pressed", b === chosen));

const devices = all(".lineup button");
const lineup = document.querySelector(".lineup");

function pick(button, scroll) {
	press(devices, button);
	document.querySelector(".picked h2").textContent = `${button.dataset.name}, ${button.dataset.year}`;
	document.querySelector(".picked p").textContent = button.dataset.new;
	if (scroll) {
		const left = button.offsetLeft - lineup.offsetLeft - (lineup.clientWidth - button.offsetWidth) / 2;
		const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
		lineup.scrollTo({ left, behavior: still ? "auto" : "smooth" });
	}
}
for (const button of devices) {
	button.setAttribute("aria-label", `${button.dataset.name}, ${button.dataset.year}`);
	button.onclick = () => pick(button, true);
}
pick(devices[1], false);

const numbers = all(".numbers button");
function identify(button) {
	press(numbers, button);
	const photo = new Image();
	photo.alt = "";
	photo.src = `images/${button.dataset.img}.webp`;
	document.querySelector(".answer img").replaceWith(photo);
	document.querySelector(".answer strong").textContent = button.dataset.name;
}
for (const button of numbers) button.onclick = () => identify(button);
identify(numbers[0]);
