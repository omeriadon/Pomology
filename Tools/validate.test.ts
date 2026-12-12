import { expect, test } from "bun:test";
import { loadCatalogue, validate } from "./validate";

const phone = "Pomology/Data/Devices/iphone-17-pro.json";
const original = await loadCatalogue();

function errorsAfter(change: (phone: any) => void) {
	const files = structuredClone(original);
	change(files[phone]);
	return validate(files).errors.join("\n");
}

test("the catalogue is valid", () => {
	expect(validate(original).errors).toEqual([]);
});

const mistakes: [string, (p: any) => void, string][] = [
	["missing value", (p) => delete p.specs.weight, '"weight" is missing'],
	["unknown without a note", (p) => (p.specs.ram = { value: null }), "note"],
	["value without evidence", (p) => delete p.specs.weight.evidence, "evidence"],
	["wrong type", (p) => (p.specs.weight.value = "204"), "isn't a valid number"],
	["impossible date", (p) => (p.specs.released.value = "2025-02-31"), "isn't a valid date"],
	["invented property", (p) => (p.specs.hinge = p.specs.weight), "not in properties.json"],
	["screen value on the device", (p) => (p.specs.refreshRate = p.screens[0].specs.refreshRate), "belongs on a screen"],
	["broken link", (p) => (p.specs.chip.value = "a99"), 'no part called "a99"'],
	["link to the wrong kind", (p) => (p.specs.modem = p.specs.wirelessChip), "not a modem"],
	["missing chip version", (p) => delete p.specs.chip.variant, "several versions"],
	["source that isn't listed", (p) => (p.specs.weight.evidence[0].source = "nope"), 'no source called "nope"'],
	["ppi that doesn't add up", (p) => (p.screens[0].specs.pixelDensity.value = 326), "ppi"],
	["Pro with two cameras", (p) => p.cameras.splice(1, 1), "three rear cameras"],
];

test("a broken file doesn't hide mistakes in other files", () => {
	const files = structuredClone(original);
	files["Pomology/Data/Parts/broken.json"] = { kind: "part" };
	files[phone].specs.weight.value = "204";
	const errors = validate(files).errors.join("\n");
	expect(errors).toContain("broken.json");
	expect(errors).toContain("isn't a valid number");
});

for (const [name, change, message] of mistakes) {
	test(`catches ${name}`, () => expect(errorsAfter(change)).toContain(message));
}

test("one outside source is enough", () => {
	const errors = errorsAfter((p) => {
		p.sources.blog = { title: "Blog", publisher: "Blog", url: "https://example.com", checked: "2026-12-12" };
		p.specs.ram = { value: 12, evidence: [{ source: "blog", quote: "12GB" }] };
	});
	expect(errors).toBe("");
});
