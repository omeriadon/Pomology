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

// Apple Pencils and keyboards are products in their own right, with "product" facts as well as their own features.
const keyboardPath = "Pomology/Data/Parts/test-keyboard.json";

function withKeyboard(change: (keyboard: any, ipad: any, files: any) => void) {
	return withIPad((ipad, files) => {
		const keyboard = testKeyboard();
		Object.assign(keyboard.specs, {
			keyboardScreenSize: fixtureQuote(11),
			trackpadHaptics: fixtureQuote(false),
			productReleased: fixtureQuote("2026-01-02"),
			productPrice: fixtureQuote({ AUD: 1 }),
			productWeight: fixtureQuote(500),
			productModelNumbers: fixtureQuote(["A0000"]),
		});
		(keyboard as any).finishes = [{ id: "white", name: "White", evidence: [{ source: "apple-specs", quote: "Test fixture." }] }];
		files[keyboardPath] = keyboard;
		ipad.screens[0].specs.screenSize = fixtureQuote(11);
		ipad.screens[0].specs.pixelDensity = { value: null, note: "Test fixture." };
		ipad.specs.keyboards = fixtureQuote(["test-keyboard"]);
		change(keyboard, ipad, files);
	});
}

test("a keyboard with product facts and colours can be valid", () => {
	expect(withKeyboard(() => {})).toBe("");
});

test("an Apple Pencil can have product facts and colours", () => {
	const errors = withIPad((_, files) => {
		Object.assign(files[pencil].specs, {
			productReleased: fixtureQuote("2026-01-02"),
			productWeight: fixtureQuote(20),
			pencilDiameter: fixtureQuote(8),
		});
		files[pencil].finishes = [{ id: "white", name: "White", evidence: [{ source: "apple-specs", quote: "Test fixture." }] }];
	});
	expect(errors).toBe("");
});

const productMistakes: [string, (keyboard: any, ipad: any, files: any) => void, string][] = [
	["a keyboard made for another iPad size", (k) => (k.specs.keyboardScreenSize = fixtureQuote(13)), "is for 13-inch iPads, not 11-inch"],
	["a haptic trackpad without a trackpad", (k) => Object.assign(k.specs, { trackpad: fixtureQuote(false), trackpadHaptics: fixtureQuote(true) }), "no trackpad"],
	["a keyboard released before it was announced", (k) => (k.specs.productAnnounced = fixtureQuote("2026-02-01")), "released before it was announced"],
	["an unbelievable keyboard weight", (k) => (k.specs.productWeight = fixtureQuote(20)), "weight of 20 g"],
	["an unbelievable Apple Pencil weight", (_, __, files) => (files[pencil].specs.productWeight = fixtureQuote(500)), "weight of 500 g"],
	["a device property on a keyboard", (k) => (k.specs.released = fixtureQuote("2026-01-02")), "belongs on a device, not a keyboard"],
	["a keyboard property on an Apple Pencil", (_, __, files) => (files[pencil].specs.keyTravel = fixtureQuote(1)), "belongs on a keyboard, not a pencil"],
	["a colour with an unlisted source", (k) => (k.finishes[0].evidence[0].source = "nope"), 'no source called "nope"'],
	["colours on a chip", (_, __, files) => (files["Pomology/Data/Parts/a19-pro.json"].finishes = [{ id: "white", name: "White", evidence: [{ source: "x", quote: "y" }] }]), "a19-pro.json"],
];

for (const [name, change, message] of productMistakes) {
	test(`catches ${name}`, () => expect(withKeyboard(change)).toContain(message));
}

test("a keyboard with nothing known yet is only noted, not an error", () => {
	const files = structuredClone(original);
	files[keyboardPath] = { ...testKeyboard(), specs: {} };
	const { errors, warnings } = validate(files);
	expect(errors).toEqual([]);
	expect(warnings.join("\n")).toContain("test-keyboard.json: no value yet for");
});

// AirPods. There's no AirPods data yet, so this test-only fixture is built from the iPhone 17 Pro file.
// Every value it adds is unknown, so it claims nothing about any real AirPods.
const airpodsPath = "Pomology/Data/Devices/test-airpods.json";
const unknown = { value: null, note: "Test fixture." };

function withAirPods(line: string, change: (airpods: any, files: any) => void = () => {}) {
	const files = structuredClone(original);
	const registry = Object.values(files).find((f: any) => f.kind === "properties") as any;
	const airpods = structuredClone(files[phone]);
	Object.assign(airpods, { id: "test-airpods", category: "airpods", name: "Test AirPods (fixture)", line, screens: [], cameras: [] });
	delete airpods.predecessor;
	delete airpods.wikipedia;
	for (const finish of airpods.finishes) {
		delete finish.frame;
		delete finish.back;
	}
	const fill = (specs: any, scope: string, category?: string) => {
		for (const key of Object.keys(specs)) delete specs[key];
		for (const p of registry.properties.filter((p: any) => p.scope === scope)) {
			const applies = !category || ((!p.categories || p.categories.includes(category)) && (!p.lines || p.lines.includes(line)));
			if (applies && !p.optional) specs[p.key] = { ...unknown };
		}
	};
	fill(airpods.specs, "device", "airpods");
	if (line !== "max") {
		airpods.chargingCases = [{ id: "usb-c", name: "USB-C Charging Case", specs: {} }];
		fill(airpods.chargingCases[0].specs, "chargingCase");
	}
	files[airpodsPath] = airpods;
	change(airpods, files);
	return validate(files).errors.join("\n");
}

test("AirPods with every property can be valid", () => {
	expect(withAirPods("pro")).toBe("");
	expect(withAirPods("standard")).toBe("");
	expect(withAirPods("max")).toBe("");
});

test("AirPods can link a charging case's Ultra Wideband chip and have known values", () => {
	const errors = withAirPods("pro", (a) => {
		Object.assign(a.specs, {
			released: fixtureQuote("2026-01-02"),
			weight: fixtureQuote(5),
			listeningTime: fixtureQuote(6),
			activeNoiseCancellation: fixtureQuote(true),
			transparencyMode: fixtureQuote(true),
			adaptiveAudio: fixtureQuote(true),
			earTipSizes: fixtureQuote(["XS", "S", "M", "L"]),
		});
		Object.assign(a.chargingCases[0].specs, {
			chargingCaseUltraWideband: fixtureQuote("ultra-wideband-2"),
			chargingCaseReleased: fixtureQuote("2026-01-02"),
			listeningTimeWithCase: fixtureQuote(30),
			chargingCaseWeight: fixtureQuote(45),
		});
	});
	expect(errors).toBe("");
});

const airpodsMistakes: [string, string, (a: any, files: any) => void, string][] = [
	["AirPods with no charging case", "pro", (a) => delete a.chargingCases, "need at least one charging case"],
	["AirPods Max with a charging case", "max", (a) => (a.chargingCases = [{ id: "case", name: "Case", specs: {} }]), "AirPods Max have no charging case"],
	["a screen on AirPods", "pro", (a, files) => (a.screens = structuredClone(files[phone].screens)), "/screens"],
	["an iPhone line on AirPods", "pro", (a) => (a.line = "pro-max"), "/line"],
	["an iPhone property on AirPods", "pro", (a) => (a.specs.ram = fixtureQuote(8)), "only for iphone, ipad, not airpods"],
	["ear tips on open AirPods", "standard", (a) => (a.specs.earTipSizes = fixtureQuote(["M"])), "only for airpods pro, not airpods standard"],
	["a charging port on AirPods with a case", "pro", (a) => (a.specs.chargingPort = fixtureQuote("USB-C")), "only for airpods max"],
	["a missing charging case property", "pro", (a) => delete a.chargingCases[0].specs.chargingCaseMagSafe, '"chargingCaseMagSafe" is missing'],
	["a missing AirPods property", "max", (a) => delete a.specs.chargingPort, '"chargingPort" is missing'],
	["a charging case property on the AirPods", "pro", (a) => (a.specs.chargingCaseQi = fixtureQuote(true)), "belongs on a chargingCase, not a device"],
	["an unbelievable earbud weight", "pro", (a) => (a.specs.weight = fixtureQuote(50)), "weight of 50 g"],
	["an unbelievable AirPods Max weight", "max", (a) => (a.specs.weight = fixtureQuote(5)), "weight of 5 g"],
	["an unbelievable charging case weight", "pro", (a) => (a.chargingCases[0].specs.chargingCaseWeight = fixtureQuote(5)), "weight of 5 g"],
	[
		"Adaptive Audio without noise cancellation",
		"pro",
		(a) => Object.assign(a.specs, { adaptiveAudio: fixtureQuote(true), activeNoiseCancellation: fixtureQuote(false) }),
		"needs both noise cancellation and Transparency",
	],
	[
		"a case total shorter than one charge",
		"pro",
		(a) => {
			a.specs.listeningTime = fixtureQuote(6);
			a.chargingCases[0].specs.listeningTimeWithCase = fixtureQuote(6);
		},
		"has to be longer than on one charge",
	],
	[
		"a charging case sold before release",
		"pro",
		(a) => {
			a.specs.released = fixtureQuote("2026-01-02");
			a.chargingCases[0].specs.chargingCaseReleased = fixtureQuote("2025-01-02");
		},
		"sold before the AirPods were released",
	],
	[
		"no charging case on release day",
		"pro",
		(a) => {
			a.specs.released = fixtureQuote("2026-01-02");
			a.chargingCases[0].specs.chargingCaseReleased = fixtureQuote("2026-09-02");
		},
		"none of the charging cases was sold on release day",
	],
	["a charging case linking a modem", "pro", (a) => (a.chargingCases[0].specs.chargingCaseUltraWideband = fixtureQuote("snapdragon-x80")), "not a ultraWideband"],
	["AirPods released before 2022", "pro", (a) => (a.specs.released = fixtureQuote("2021-10-26")), "out of scope"],
];

for (const [name, line, change, message] of airpodsMistakes) {
	test(`catches ${name}`, () => expect(withAirPods(line, change)).toContain(message));
}

test("an iPhone finish still needs a frame and back", () => {
	expect(errorsAfter((p) => delete p.finishes[0].frame)).toContain("frame");
});

test("a charging case on an iPhone is caught", () => {
	expect(errorsAfter((p) => (p.chargingCases = [{ id: "case", name: "Case", specs: {} }]))).toContain("iphone-17-pro.json");
});
