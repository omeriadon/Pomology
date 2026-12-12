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

// iPads. There's no iPad data yet, so this test-only fixture is built from the iPhone 17 Pro file.
// Every value it adds is unknown, so it claims nothing about any real iPad.
const ipadPath = "Pomology/Data/Devices/test-ipad.json";
const pencil = "Pomology/Data/Parts/apple-pencil-usb-c.json";

function withIPad(change: (ipad: any, files: any) => void = () => {}) {
	const files = structuredClone(original);
	const registry = Object.values(files).find((f: any) => f.kind === "properties") as any;
	const ipad = structuredClone(files[phone]);
	Object.assign(ipad, { id: "test-ipad", category: "ipad", name: "Test iPad (fixture)", line: "pro" });
	delete ipad.predecessor;
	delete ipad.wikipedia;
	const fill = (specs: any, scope: string) => {
		for (const p of registry.properties.filter((p: any) => p.scope === scope)) {
			const applies = !p.categories || p.categories.includes("ipad");
			if (!applies) delete specs[p.key];
			else if (!p.optional && !(p.key in specs)) specs[p.key] = { value: null, note: "Test fixture." };
		}
	};
	fill(ipad.specs, "device");
	ipad.screens = [ipad.screens[0]];
	fill(ipad.screens[0].specs, "screen");
	for (const camera of ipad.cameras) fill(camera.specs, "camera");
	ipad.specs.weight = { value: null, note: "Test fixture." };
	ipad.specs.pencils = { value: ["apple-pencil-usb-c"], evidence: [{ source: "apple-specs", quote: "Test fixture." }] };
	files[ipadPath] = ipad;
	change(ipad, files);
	return validate(files).errors.join("\n");
}

const fixtureQuote = (value: any) => ({ value, evidence: [{ source: "apple-specs", quote: "Test fixture." }] });

// A placeholder keyboard part. It holds no real data.
const testKeyboard = () => ({
	kind: "part",
	id: "test-keyboard",
	type: "keyboard",
	name: "Test Keyboard (fixture)",
	summary: "Test fixture.",
	sources: { "apple-specs": { title: "Test fixture", publisher: "Apple", url: "https://www.apple.com/au/", checked: "2026-12-12" } },
	specs: { trackpad: fixtureQuote(true) },
});

test("an iPad can list a keyboard", () => {
	const errors = withIPad((i, files) => {
		files["Pomology/Data/Parts/test-keyboard.json"] = testKeyboard();
		i.specs.keyboards = fixtureQuote(["test-keyboard"]);
	});
	expect(errors).toBe("");
});

test("True Tone, colour gamut and Centre Stage apply to iPhones too", () => {
	const errors = errorsAfter((p) => {
		p.screens[0].specs.trueTone = fixtureQuote(true);
		p.screens[0].specs.wideColour = fixtureQuote("P3");
		p.specs.centreStage = fixtureQuote(true);
	});
	expect(errors).toBe("");
});

test("an iPad with every property can be valid", () => {
	expect(withIPad()).toBe("");
});

const ipadMistakes: [string, (ipad: any, files: any) => void, string][] = [
	["an iPhone-only property on an iPad", (i) => (i.specs.magSafe = fixtureQuote(true)), "only for iphone, not ipad"],
	["a missing iPad property", (i) => delete i.specs.smartConnector, '"smartConnector" is missing'],
	["a missing iPad screen property", (i) => delete i.screens[0].specs.fullyLaminated, '"fullyLaminated" is missing'],
	["an iPhone line on an iPad", (i) => (i.line = "pro-max"), "/line"],
	["an unbelievable iPad weight", (i) => (i.specs.weight = fixtureQuote(204)), "weight of 204 g"],
	["an Apple Pencil under accessories", (i) => (i.specs.accessories = fixtureQuote(["apple-pencil-usb-c"])), "under pencils"],
	["a chip listed as an Apple Pencil", (i) => (i.specs.pencils = fixtureQuote(["a19-pro"])), "is a chip, not a pencil"],
	["a chip listed as a keyboard", (i) => (i.specs.keyboards = fixtureQuote(["a19-pro"])), "is a chip, not a keyboard"],
	[
		"a keyboard under accessories",
		(i, files) => {
			files["Pomology/Data/Parts/test-keyboard.json"] = testKeyboard();
			i.specs.accessories = fixtureQuote(["test-keyboard"]);
		},
		"under keyboards",
	],
	["a missing Full External Display Support", (i) => delete i.specs.fullExternalDisplay, '"fullExternalDisplay" is missing'],
	[
		"hover with no Apple Pencil that can hover",
		(i, files) => {
			i.specs.pencilHover = fixtureQuote(true);
			files[pencil].specs.hover = { value: false, evidence: [{ source: "apple-specs", quote: "Test fixture." }] };
		},
		"none of its Apple Pencils can hover",
	],
	["a device property on an Apple Pencil", (_, files) => (files[pencil].specs.weight = fixtureQuote(20)), "belongs on a device, not a pencil"],
];

for (const [name, change, message] of ipadMistakes) {
	test(`catches ${name}`, () => expect(withIPad(change)).toContain(message));
}

test("an iPad Pro doesn't need three rear cameras", () => {
	const errors = withIPad((i) => {
		const rear = i.cameras.filter((c: any) => c.specs.cameraPosition.value === "Rear");
		i.cameras = i.cameras.filter((c: any) => !rear.slice(1).includes(c));
	});
	expect(errors).toBe("");
});

test("an iPad-only property on an iPhone is caught", () => {
	expect(errorsAfter((p) => (p.specs.smartConnector = fixtureQuote(false)))).toContain("only for ipad, not iphone");
});

test("an Apple Pencil still counts as an iPhone accessory", () => {
	expect(validate(original).errors.filter((e) => e.includes("iphone-duo"))).toEqual([]);
});
