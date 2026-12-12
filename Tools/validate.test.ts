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

// Apple Watches. There's no Watch data yet, so this test-only fixture is built from the iPhone 17 Pro file.
// Every value it adds is unknown or marked as a fixture, so it claims nothing about any real Apple Watch.
const watchPath = "Pomology/Data/Devices/test-watch.json";

function testCase(id: string, material: string, cellular: boolean, weight: number, price: number) {
	return {
		id,
		name: `${material} ${cellular ? "GPS + Cellular" : "GPS"} (fixture)`,
		specs: {
			caseMaterial: fixtureQuote(material),
			caseCellular: fixtureQuote(cellular),
			caseWeight: fixtureQuote(weight),
			caseCrystal: { value: null, note: "Test fixture." },
			caseBack: { value: null, note: "Test fixture." },
			casePrice: fixtureQuote({ AUD: price }),
		},
	};
}

// A placeholder band part. It holds no real data.
const testBand = (sizes: number[]) => ({
	kind: "part",
	id: "test-band",
	type: "band",
	name: "Test Band (fixture)",
	summary: "Test fixture.",
	sources: { "apple-specs": { title: "Test fixture", publisher: "Apple", url: "https://www.apple.com/au/", checked: "2026-12-12" } },
	specs: { bandCaseSizes: fixtureQuote(sizes) },
});

function withWatch(change: (watch: any, files: any) => void = () => {}) {
	const files = structuredClone(original);
	const registry = Object.values(files).find((f: any) => f.kind === "properties") as any;
	const watch = structuredClone(files[phone]);
	Object.assign(watch, { id: "test-watch", category: "watch", name: "Test Apple Watch (fixture)", line: "series" });
	delete watch.predecessor;
	delete watch.wikipedia;
	const fill = (specs: any, scope: string) => {
		for (const p of registry.properties.filter((p: any) => p.scope === scope)) {
			const applies = !p.categories || p.categories.includes("watch");
			if (!applies) delete specs[p.key];
			else if (!p.optional && !(p.key in specs)) specs[p.key] = { value: null, note: "Test fixture." };
		}
	};
	fill(watch.specs, "device");
	watch.screens = [watch.screens[0]];
	fill(watch.screens[0].specs, "screen");
	watch.cameras = [];
	watch.cases = [testCase("aluminium-gps", "Aluminium", false, 30, 649), testCase("titanium-cellular", "Titanium", true, 40, 1199)];
	watch.finishes = [{ id: "test-silver", name: "Test Silver (fixture)", frame: "Aluminium", back: "Test fixture.", evidence: [{ source: "apple-specs", quote: "Test fixture." }] }];
	watch.specs.weight = fixtureQuote(30);
	watch.specs.launchPrice = fixtureQuote({ AUD: 649 });
	watch.specs.caseSize = fixtureQuote(46);
	files[watchPath] = watch;
	change(watch, files);
	return validate(files).errors.join("\n");
}

test("an Apple Watch with every property can be valid", () => {
	expect(withWatch()).toBe("");
});

test("an Apple Watch can list a band that fits its case size", () => {
	const errors = withWatch((w, files) => {
		files["Pomology/Data/Parts/test-band.json"] = testBand([44, 45, 46]);
		w.specs.bands = fixtureQuote(["test-band"]);
	});
	expect(errors).toBe("");
});

test("an Apple Watch with a depth gauge can give its range", () => {
	const errors = withWatch((w) => {
		w.specs.depthGauge = fixtureQuote(true);
		w.specs.depthGaugeRange = fixtureQuote(6);
	});
	expect(errors).toBe("");
});

test("Wi-Fi 4 is a valid choice for an iPhone too", () => {
	expect(errorsAfter((p) => (p.specs.wifi.value = "Wi-Fi 4"))).toBe("");
});

const watchMistakes: [string, (watch: any, files: any) => void, string][] = [
	["an iPhone-only property on an Apple Watch", (w) => (w.specs.magSafe = fixtureQuote(true)), "only for iphone, not watch"],
	["an iPhone and iPad property on an Apple Watch", (w) => (w.specs.port = fixtureQuote("USB-C")), "only for iphone, ipad, not watch"],
	["a missing Apple Watch property", (w) => delete w.specs.waterResistance, '"waterResistance" is missing'],
	["a missing Apple Watch screen property", (w) => delete w.screens[0].specs.displayArea, '"displayArea" is missing'],
	["a missing case property", (w) => delete w.cases[0].specs.caseWeight, '"caseWeight" is missing'],
	["a case property on the device", (w) => (w.specs.caseWeight = fixtureQuote(30)), "belongs on a case, not a device"],
	["an Apple Watch with no cases", (w) => delete w.cases, "cases"],
	["an Apple Watch with a camera", (w, files) => (w.cameras = [structuredClone(files[phone].cameras[0])]), "/cameras"],
	["an Apple Watch with two screens", (w) => w.screens.push({ ...structuredClone(w.screens[0]), id: "second" }), "/screens"],
	["an iPhone line on an Apple Watch", (w) => (w.line = "pro-max"), "/line"],
	["an unbelievable Apple Watch weight", (w) => (w.specs.weight = fixtureQuote(204)), "weight of 204 g"],
	["an unbelievable case weight", (w) => (w.cases[1].specs.caseWeight = fixtureQuote(240)), "a weight of 240 g"],
	["a weight that isn't the lightest case", (w) => (w.specs.weight = fixtureQuote(40)), "the lightest case is 30 g"],
	["a launch price that isn't the cheapest case", (w) => (w.specs.launchPrice = fixtureQuote({ AUD: 1199 })), "cheapest case starts at A$649"],
	["two cases of the same kind", (w) => (w.cases[1] = testCase("aluminium-gps-again", "Aluminium", false, 30, 649)), "same material and connectivity"],
	["a finish in a material no case uses", (w) => (w.finishes[0].frame = "Stainless Steel"), "isn't the material of any case"],
	["a depth gauge range with no depth gauge", (w) => (w.specs.depthGaugeRange = fixtureQuote(6)), "no depth gauge"],
	[
		"a band that doesn't fit the case size",
		(w, files) => {
			files["Pomology/Data/Parts/test-band.json"] = testBand([40, 41, 42]);
			w.specs.bands = fixtureQuote(["test-band"]);
		},
		"fits 40, 41, 42 mm cases, not 46 mm",
	],
	[
		"a band under accessories",
		(w, files) => {
			files["Pomology/Data/Parts/test-band.json"] = testBand([46]);
			w.specs.accessories = fixtureQuote(["test-band"]);
		},
		"under bands",
	],
	["a chip listed as a band", (w) => (w.specs.bands = fixtureQuote(["a19-pro"])), "is a chip, not a band"],
	["a device property on a band", (w, files) => (files["Pomology/Data/Parts/test-band.json"] = { ...testBand([46]), specs: { weight: fixtureQuote(20) } }), "belongs on a device, not a band"],
];

for (const [name, change, message] of watchMistakes) {
	test(`catches ${name}`, () => expect(withWatch(change)).toContain(message));
}

test("an iPhone can't have cases", () => {
	expect(errorsAfter((p) => (p.cases = [testCase("aluminium-gps", "Aluminium", false, 30, 649)]))).toContain("only Apple Watches have cases");
});

test("an Apple Watch-only property on an iPhone is caught", () => {
	expect(errorsAfter((p) => (p.specs.caseSize = fixtureQuote(46)))).toContain("only for watch, not iphone");
});
