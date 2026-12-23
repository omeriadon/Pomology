import { expect, test } from "bun:test";
import { loadCatalogue, validate } from "./validate";

const phone = "Assets/Data/Devices/iPhone/iphone-17-pro.json";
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
	["link to the wrong kind", (p) => (p.specs.modem = { ...p.specs.wirelessChip, value: [p.specs.wirelessChip.value] }), "not a modem"],
	["missing chip version", (p) => delete p.specs.chip.variant, "several versions"],
	["source that isn't listed", (p) => (p.specs.weight.evidence[0].source = "nope"), 'no source called "nope"'],
	["part from a source that isn't listed", (p) => (p.layout[0].source = "nope"), 'no source called "nope"'],
	["part past the device's edge", (p) => (p.layout.find((l: any) => l.part === "volume-button").y = 160), "goes past the device's top or bottom"],
	["part listed twice", (p) => p.layout.push(p.layout[0]), "listed twice in the same place"],
	["part with a place but no size", (p) => delete p.layout[0].height, "must have required property 'height'"],
	["part that isn't a known kind", (p) => (p.layout[0].part = "antenna"), "must be equal to one of the allowed values"],
	["ppi that doesn't add up", (p) => (p.screens[0].specs.pixelDensity.value = 326), "ppi"],
	["Pro with two cameras", (p) => p.cameras.splice(1, 1), "three rear cameras"],
	["cutout from another category", (p) => (p.screens[0].specs.cutout.value = "Home Button"), "isn't one for iphone"],
];

test("a broken file doesn't hide mistakes in other files", () => {
	const files = structuredClone(original);
	files["Assets/Data/Parts/broken.json"] = { kind: "part" };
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

// The made-up devices aren't in any event, so their catalogue has none, and no leaders, whose pages name events.
function dropEvents(files: Record<string, any>) {
	for (const path in files) if (["event", "leadership"].includes(files[path].kind)) delete files[path];
}

// iPads. There's no iPad data yet, so this test-only fixture is built from the iPhone 17 Pro file.
// Fixtures leave most values unknown so they claim nothing about a real device, so they let every property be unknown.
// The real catalogue still checks which properties can be.
function allowUnknown(registry: any) {
	for (const p of registry.properties) p.nullable = true;
}

// Every value it adds is unknown, so it claims nothing about any real iPad.
const ipadPath = "Assets/Data/Devices/iPad/test-ipad.json";
const pencil = "Assets/Data/Parts/Pencils/apple-pencil-usb-c.json";

function withIPad(change: (ipad: any, files: any) => void = () => {}) {
	const files = structuredClone(original);
	const registry = Object.values(files).find((f: any) => f.kind === "properties") as any;
	allowUnknown(registry);
	const ipad = structuredClone(files[phone]);
	delete ipad.layout;
	Object.assign(ipad, { id: "test-ipad", category: "ipad", name: "Test iPad (fixture)", line: "pro" });
	delete ipad.predecessor;
	delete ipad.wikipedia;
	delete ipad.variantGroup;
	dropEvents(files);
	delete ipad.images;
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
	ipad.screens[0].specs.cutout = { value: "No Home Button", evidence: [{ source: "apple-specs", quote: "Test fixture." }] };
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
	images: [{ asset: "Devices/Keyboards/Magic Keyboard for iPad Air 11-inch/White" }],
});

test("an iPad can list a keyboard", () => {
	const errors = withIPad((i, files) => {
		files["Assets/Data/Parts/test-keyboard.json"] = testKeyboard();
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

test("a property that can't be unknown rejects null", () => {
	expect(errorsAfter((p) => (p.specs.height = { value: null, note: "Test fixture." }))).toContain("specs.height: can't be unknown");
});

test("a nullable property can be unknown", () => {
	const files = structuredClone(original);
	files["Assets/Data/properties.json"].properties.find((p: any) => p.key === "productWeight").nullable = true;
	files[keyboardPart].specs.productWeight = { value: null, note: "Test fixture." };
	expect(validate(files).errors.join("\n")).toBe("");
});

test("a chip can be linked without its version when a note says Apple doesn't give it", () => {
	const errors = errorsAfter((p) => {
		delete p.specs.chip.variant;
		p.specs.chip.note = "Apple doesn't say which version.";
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
			files["Assets/Data/Parts/test-keyboard.json"] = testKeyboard();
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

test("an iPad can have no cameras, but not a front camera alone", () => {
	expect(withIPad((i) => {
		i.cameras = [];
		i.specs.zoomLevels = { ...i.specs.zoomLevels, value: [] };
	})).toBe("");
	expect(withIPad((i) => {
		i.cameras = i.cameras.filter((c: any) => c.specs.cameraPosition.value !== "Rear");
	})).toContain("no rear camera");
});

test("an iPad-only property on an iPhone is caught", () => {
	expect(errorsAfter((p) => (p.specs.smartConnector = fixtureQuote(false)))).toContain("only for ipad, not iphone");
});

test("an Apple Pencil still counts as an iPhone accessory", () => {
	expect(validate(original).errors.filter((e) => e.includes("iphone-duo"))).toEqual([]);
});

// Macs. There's no Mac data yet, so these test-only fixtures are built from the iPhone 17 Pro file.
// Every value they add is unknown or marked as a fixture, so they claim nothing about any real Mac.
// The A19 Pro stands in for a Mac chip because it has two versions.
const macPath = "Assets/Data/Devices/Mac/test-mac.json";

function withMac(line: string, change: (mac: any, files: any) => void = () => {}) {
	const files = structuredClone(original);
	const registry = Object.values(files).find((f: any) => f.kind === "properties") as any;
	allowUnknown(registry);
	const desktop = ["mac-mini", "mac-studio", "mac-pro"].includes(line);
	const formFactor = desktop ? "Desktop" : line === "imac" ? "All-in-One" : "Laptop";
	const mac = structuredClone(files[phone]);
	delete mac.layout;
	Object.assign(mac, { id: "test-mac", category: "mac", name: "Test Mac (fixture)", line });
	delete mac.predecessor;
	delete mac.wikipedia;
	delete mac.variantGroup;
	dropEvents(files);
	const fill = (specs: any, scope: string) => {
		for (const p of registry.properties.filter((p: any) => p.scope === scope)) {
			const applies = (!p.categories || p.categories.includes("mac")) && (!p.formFactors || p.formFactors.includes(formFactor));
			if (!applies) delete specs[p.key];
			else if (!p.optional && !(p.key in specs)) specs[p.key] = { value: null, note: "Test fixture." };
		}
	};
	fill(mac.specs, "device");
	mac.specs.weight = { value: null, note: "Test fixture." };
	delete mac.specs.chip.variant;
	mac.specs.chip.evidence = [{ source: "apple-specs", quote: "Test fixture." }];
	mac.specs.formFactor = fixtureQuote(formFactor);
	mac.specs.launchPrice = fixtureQuote({ AUD: 1000 });
	mac.screens = desktop ? [] : [mac.screens[0]];
	for (const screen of mac.screens) fill(screen.specs, "screen");
	mac.cameras = desktop ? [] : mac.cameras.filter((c: any) => c.id === "front");
	for (const camera of mac.cameras) fill(camera.specs, "camera");
	mac.configurations = ["5-core-gpu", "6-core-gpu"].map((id, index) => {
		const configuration = { id, name: id, specs: {} as any };
		fill(configuration.specs, "configuration");
		configuration.specs.memory = fixtureQuote([16, 24]);
		configuration.specs.memoryToOrder = fixtureQuote([32]);
		configuration.specs.storageOptions = fixtureQuote([512]);
		configuration.specs.storageToOrder = fixtureQuote([]);
		configuration.specs.startingPrice = fixtureQuote({ AUD: 1000 + index * 500 });
		return configuration;
	});
	files[macPath] = mac;
	change(mac, files);
	return validate(files).errors.join("\n");
}

test("a laptop Mac with every property can be valid", () => {
	expect(withMac("macbook-pro")).toBe("");
});

test("an all-in-one Mac with every property can be valid", () => {
	expect(withMac("imac")).toBe("");
});

test("a desktop Mac with no screen or camera can be valid", () => {
	expect(withMac("mac-mini")).toBe("");
});

test("a Mac can have no USB-A ports and no Ethernet", () => {
	const errors = withMac("mac-mini", (m) => {
		m.specs.usbAPorts = fixtureQuote(0);
		m.specs.ethernet = fixtureQuote([]);
	});
	expect(errors).toBe("");
});

const macMistakes: [string, string, (mac: any, files: any) => void, string][] = [
	["an iPhone-only property on a Mac", "macbook-air", (m) => (m.specs.magSafe = fixtureQuote(true)), "only for iphone, not mac"],
	["iPhone, iPad, Apple Watch and Vision memory on a Mac", "macbook-air", (m) => (m.specs.ram = fixtureQuote(16)), "only for iphone, ipad, watch, vision, ipod, not mac"],
	["a laptop-only property on a desktop", "mac-mini", (m) => (m.specs.batteryEnergy = fixtureQuote(50)), "only for Laptop Macs, not Desktop"],
	["a missing laptop property", "macbook-air", (m) => delete m.specs.batteryEnergy, '"batteryEnergy" is missing'],
	["a missing Mac property", "mac-studio", (m) => delete m.specs.thunderboltPorts, '"thunderboltPorts" is missing'],
	["a missing configuration property", "macbook-air", (m) => delete m.configurations[0].specs.memory, '"memory" is missing'],
	["a missing power adapter on a laptop", "macbook-air", (m) => delete m.configurations[0].specs.powerAdapter, '"powerAdapter" is missing'],
	["a Mac without configurations", "macbook-air", (m) => delete m.configurations, "configurations"],
	["configurations on an iPhone", "macbook-air", (m, files) => (files[phone].configurations = m.configurations), "iphone-17-pro.json: must NOT be valid"],
	["a configuration that isn't a chip version", "macbook-air", (m) => (m.configurations[0].id = "7-core-gpu"), "isn't a version of A19 Pro"],
	["a chip version on a Mac's chip", "macbook-air", (m) => (m.specs.chip.variant = "6-core-gpu"), "name the chip version in configurations"],
	["a configuration value on the device", "macbook-air", (m) => (m.specs.memory = fixtureQuote([16])), "belongs on a configuration"],
	["an iPhone line on a Mac", "macbook-air", (m) => (m.line = "pro-max"), "/line"],
	["a form factor that doesn't match the line", "imac", (m) => (m.specs.formFactor = fixtureQuote("Laptop")), "is All-in-One, not Laptop"],
	["a screen on a desktop", "mac-mini", (m, files) => (m.screens = [structuredClone(files[phone].screens[0])]), "no built-in screen or camera"],
	["a laptop with no screen", "macbook-pro", (m) => (m.screens = []), "has one built-in screen"],
	["a laptop with no camera", "macbook-pro", (m) => (m.cameras = []), "no built-in camera"],
	["a rear camera on a Mac", "macbook-pro", (m) => (m.cameras[0].specs.cameraPosition = fixtureQuote("Rear")), "no rear camera"],
	["an unbelievable Mac weight", "macbook-air", (m) => (m.specs.weight = fixtureQuote(204)), "weight of 204 g"],
	["a Thunderbolt version with no Thunderbolt ports", "mac-mini", (m) => {
		m.specs.thunderboltPorts = fixtureQuote(0);
		m.specs.thunderboltVersion = fixtureQuote("Thunderbolt 4");
	}, "so \"thunderboltVersion\" is None"],
	["no Thunderbolt version with Thunderbolt ports", "mac-mini", (m) => {
		m.specs.thunderboltPorts = fixtureQuote(2);
		m.specs.thunderboltVersion = fixtureQuote("None");
	}, "can't be None"],
	["a configuration with no memory at all", "macbook-air", (m) => {
		m.configurations[0].specs.memory = fixtureQuote([]);
		m.configurations[0].specs.memoryToOrder = fixtureQuote([]);
	}, "can't both be empty"],
	["configure-to-order memory that's also standard", "macbook-air", (m) => (m.configurations[0].specs.memoryToOrder = fixtureQuote([24])), "in memoryToOrder must be larger"],
	["a launch price above the cheapest configuration", "macbook-air", (m) => (m.specs.launchPrice = fixtureQuote({ AUD: 1500 })), "cheapest configuration starts at A$1000"],
	["an HDMI port with no output", "mac-mini", (m) => (m.specs.hdmi = fixtureQuote(true)), '"hdmiMax" is needed'],
	["HDMI output with no port", "mac-mini", (m) => {
		m.specs.hdmi = fixtureQuote(false);
		m.specs.hdmiMax = fixtureQuote("4K at 60 Hz");
	}, 'leave out "hdmiMax"'],
];

for (const [name, line, change, message] of macMistakes) {
	test(`catches ${name}`, () => expect(withMac(line, change)).toContain(message));
}

test("a MacBook Neo can have no Thunderbolt ports", () => {
	const errors = withMac("macbook-neo", (m) => {
		m.specs.thunderboltPorts = fixtureQuote(0);
		m.specs.thunderboltVersion = fixtureQuote("None");
	});
	expect(errors).toBe("");
});

test("a chip version can be configure-to-order only", () => {
	const errors = withMac("mac-studio", (m) => {
		const specs = m.configurations[1].specs;
		specs.memory = fixtureQuote([]);
		specs.memoryToOrder = fixtureQuote([48, 64]);
		specs.storageOptions = fixtureQuote([]);
		specs.storageToOrder = fixtureQuote([1024]);
		specs.startingPrice = { value: null, note: "Test fixture." };
	});
	expect(errors).toBe("");
});

test("standard sizes can be unknown while the configure-to-order ones are known", () => {
	const errors = withMac("mac-studio", (m) => {
		const specs = m.configurations[1].specs;
		specs.storageOptions = { value: null, note: "Test fixture." };
		specs.storageToOrder = fixtureQuote([4096]);
	});
	expect(errors).toBe("");
});

test("Mac laptops can be dimmer outdoors than for HDR", () => {
	const errors = withMac("macbook-pro", (m) => {
		m.screens[0].specs.brightnessHDR = fixtureQuote(1600);
		m.screens[0].specs.brightnessOutdoor = fixtureQuote(1000);
	});
	expect(errors).toBe("");
});

test("an M1 Mac from 2020 is in scope", () => {
	const errors = withMac("macbook-air", (m) => {
		m.specs.announced = fixtureQuote("2020-11-11");
		m.specs.released = fixtureQuote("2020-11-17");
	});
	expect(errors).toBe("");
});

// Apple Watches. There's no Watch data yet, so this test-only fixture is built from the iPhone 17 Pro file.
// Every value it adds is unknown or marked as a fixture, so it claims nothing about any real Apple Watch.
const watchPath = "Assets/Data/Devices/Watch/test-watch.json";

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
	allowUnknown(registry);
	const watch = structuredClone(files[phone]);
	delete watch.layout;
	Object.assign(watch, { id: "test-watch", category: "watch", name: "Test Apple Watch (fixture)", line: "series" });
	delete watch.predecessor;
	delete watch.wikipedia;
	delete watch.variantGroup;
	dropEvents(files);
	delete watch.images;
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
	["an iPhone and iPad property on an Apple Watch", (w) => (w.specs.port = fixtureQuote("USB-C")), "only for iphone, ipad, homeview, ipod, not watch"],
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
	["a depth gauge range with no depth gauge", (w) => (w.specs.depthGaugeRange = fixtureQuote(6)), 'leave out "depthGaugeRange"'],
	["a depth gauge with no range", (w) => (w.specs.depthGauge = fixtureQuote(true)), '"depthGaugeRange" is needed'],
	["a depth gauge range on a watch whose depth gauge is unknown", (w) => (w.specs.depthGaugeRange = { value: null, note: "Unknown." }), 'leave out "depthGaugeRange"'],
	[
		"a band under accessories",
		(w, files) => {
			files["Assets/Data/Parts/test-band.json"] = testBand([46]);
			w.specs.accessories = fixtureQuote(["test-band"]);
		},
		"bands aren't tied to any watch",
	],
	["a watch that lists bands", (w) => (w.specs.bands = fixtureQuote(["sport-band"])), "bands"],
	["a device property on a band", (w, files) => (files["Assets/Data/Parts/test-band.json"] = { ...testBand([46]), specs: { weight: fixtureQuote(20) } }), "belongs on a device, not a band"],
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


// Apple Pencils and keyboards are products in their own right, with "product" facts as well as their own features.
const keyboardPath = "Assets/Data/Parts/test-keyboard.json";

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
		(keyboard as any).images = [{ finish: "White", asset: "Devices/Keyboards/Magic Keyboard for iPad Air 11-inch/White" }];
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
		files[pencil].images = [{ finish: "White", asset: "Devices/Pencils/Apple Pencil Pro/Product" }];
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
	["colours on a chip", (_, __, files) => (files["Assets/Data/Parts/Chips/a19-pro.json"].finishes = [{ id: "white", name: "White", evidence: [{ source: "x", quote: "y" }] }]), "a19-pro.json"],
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
const airpodsPath = "Assets/Data/Devices/AirPods/test-airpods.json";
const unknown = { value: null, note: "Test fixture." };

function withAirPods(line: string, change: (airpods: any, files: any) => void = () => {}) {
	const files = structuredClone(original);
	const registry = Object.values(files).find((f: any) => f.kind === "properties") as any;
	allowUnknown(registry);
	const airpods = structuredClone(files[phone]);
	delete airpods.layout;
	Object.assign(airpods, { id: "test-airpods", category: "airpods", name: "Test AirPods (fixture)", line, screens: [], cameras: [] });
	delete airpods.predecessor;
	delete airpods.wikipedia;
	delete airpods.variantGroup;
	dropEvents(files);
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
	["an iPhone property on AirPods", "pro", (a) => (a.specs.ram = fixtureQuote(8)), "only for iphone, ipad, watch, vision, ipod, not airpods"],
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


// Images. Each photo shows one finish, and there's one for every finish.
const airpodsMax = "Assets/Data/Devices/AirPods/airpods-max-usb-c.json";

test("catches an image for a finish that isn't there", () => {
	const files = structuredClone(original);
	files[airpodsMax].images[0].finish = "Green";
	expect(validate(files).errors.join("\n")).toContain('"Green" isn\'t a finish');
});

test("catches a finish with no image", () => {
	const files = structuredClone(original);
	files[airpodsMax].images.shift();
	expect(validate(files).errors.join("\n")).toContain("no image for the Midnight finish");
});

test("catches two images for one finish", () => {
	const files = structuredClone(original);
	files[airpodsMax].images[1].finish = "Midnight";
	expect(validate(files).errors.join("\n")).toContain("two images for one finish");
});

// Parts. Apple Pencils, keyboards and accessories each have a photo, and a keyboard has one for each colour.
const pencilPart = "Assets/Data/Parts/Pencils/apple-pencil-pro.json";
const keyboardPart = "Assets/Data/Parts/Keyboards/magic-keyboard-for-ipad-air-11-inch-m3.json";

function errorsAfterPart(path: string, change: (part: any) => void) {
	const files = structuredClone(original);
	change(files[path]);
	return validate(files).errors.join("\n");
}

// Legacy machines can have several photos with no finish, each with a caption.
const legacyPart = "Assets/Data/Parts/Legacy/airport-extreme-802-11ac.json";

test("a legacy machine can have several captioned photos", () => {
	expect(errorsAfterPart(legacyPart, (p) => p.images.push({ asset: "Devices/Legacy/AirPort Express 802.11n (2nd Generation)/Product", caption: "Test fixture." }))).toBe("");
});

test("catches a legacy machine with no family", () => {
	expect(errorsAfterPart(legacyPart, (p) => delete p.family)).toContain("family");
});

test("catches a caption on anything but a legacy machine", () => {
	expect(errorsAfterPart(pencilPart, (p) => (p.images[0].caption = "Test fixture."))).toContain("only a legacy machine");
});

test("catches a part with no photo", () => {
	expect(errorsAfterPart(pencilPart, (p) => delete p.images)).toContain("no photo");
});

test("catches a part photo that isn't there", () => {
	expect(errorsAfterPart(keyboardPart, (p) => (p.images[0].asset = "Devices/Keyboards/Nowhere/White"))).toContain("no imageset");
});

test("catches a colour with no part photo", () => {
	expect(errorsAfterPart(keyboardPart, (p) => p.images.shift())).toContain("no image for the White finish");
});

test("catches a finish on a part sold in one colour", () => {
	expect(errorsAfterPart(pencilPart, (p) => (p.images[0].finish = "White"))).toContain("isn't a finish");
});

test("catches two photos for one colourless part", () => {
	expect(errorsAfterPart(pencilPart, (p) => p.images.push({ asset: "Devices/Pencils/Apple Pencil Pro/Product" }))).toContain(
		"one image is enough when there are no finishes",
	);
});

// Band families, as Tools/extract_bands.py writes them.
const family = "Assets/Data/Parts/Bands/Apple/sport-band.json";

function errorsAfterChart(change: (part: any) => void) {
	const files = structuredClone(original);
	change(files[family]);
	return validate(files).errors.join("\n");
}

const chartMistakes: [string, (p: any) => void, string][] = [
	["a band image that isn't there", (p) => (p.chart.bands[0].image = "Devices/Watch/Bands/Chart/sport-band/nope"), "no imageset"],
	["a store photo that isn't there", (p) => (p.images[0].asset = "Devices/Watch/Bands/Sport Band/Nope"), "no imageset"],
	["two chart bands with one id", (p) => (p.chart.bands[1].id = p.chart.bands[0].id), "share an id"],
	["a match to a colour that isn't there", (p) => (p.chart.bands[0].storeFinish = "nope"), "isn't a finish"],
	["a chart without its source", (p) => delete p.sources.bandbreite, "no source called"],
	["a band marked as not carbon neutral", (p) => (p.chart.bands[0].carbonNeutral = false), "carbonNeutral"],
	["a chart on a part that isn't a band", (p) => (p.type = "accessory"), "must NOT"],
];

for (const [name, change, message] of chartMistakes) {
	test(`catches ${name}`, () => expect(errorsAfterChart(change)).toContain(message));
}

// Events. The fixtures are built here, so these don't depend on what any one real event lists.
function errorsWithEvents(change: (event: any, upcoming: any, files: any) => void) {
	const files: any = Object.fromEntries(Object.entries(structuredClone(original)).filter(([path]) => !path.startsWith("Assets/Data/Events/")));
	const event = {
		kind: "event",
		id: "event-2026-09-10",
		title: "Test",
		format: "keynote",
		date: { value: "2026-09-10", evidence: [{ source: "apple", quote: "10 September 2026" }] },
		summary: "A test event.",
		devices: ["iphone-18-pro"],
		systems: ["ios-27"],
		highlights: [],
		sources: { apple: { title: "Test", publisher: "Apple", url: "https://www.apple.com/au/newsroom/", checked: "2026-12-17" } },
	};
	const upcoming = { kind: "upcomingEvent", id: "upcoming-2027-09", title: "Test", date: "2027-09", products: [{ name: "iPhone", category: "iphone", replaces: "iphone-18-pro" }] };
	files["Assets/Data/Events/Past/event-2026-09-10.json"] = event;
	files["Assets/Data/Events/Upcoming/upcoming-2027-09.json"] = upcoming;
	change(event, upcoming, files);
	return validate(files).errors.join("\n");
}

const eventMistakes: [string, (event: any, upcoming: any, files: any) => void, string][] = [
	["event file name that isn't its id", (e) => (e.id = "event-2026-09-11"), "file name must match id"],
	["unknown device", (e) => e.devices.push("iphone-99"), 'no device called "iphone-99"'],
	["unknown system", (e) => e.systems.push("ios-99"), 'no operating system called "ios-99"'],
	["device in two events", (e, _, files) => (files["Assets/Data/Events/Past/event-2026-09-09.json"] = { ...e, id: "event-2026-09-09" }), "is already in"],
	["device announced before its event", (e) => (e.date.value = "2026-09-11"), "up to 4 days after"],
	["device announced long after its event", (e) => (e.date.value = "2026-09-05"), "up to 4 days after"],
	["device missing from every event", (e) => (e.date.value = "2026-09-06"), "but no event lists it"],
	["event evidence without a source", (e) => (e.date.evidence[0].source = "nope"), 'no source called "nope"'],
	["prediction replacing an unknown device", (_, u) => (u.products[0].replaces = "iphone-99"), "isn't a device in the catalogue"],
	["prediction with a day", (_, u) => (u.date = "2027-09-01"), "must match pattern"],
	["prediction with a fifth quarter", (_, u) => (u.date = "2027-Q5"), "must match pattern"],
	["prediction id that isn't its date", (_, u) => (u.date = "2027-10"), 'id must be "upcoming-2027-10"'],
];

for (const [name, change, message] of eventMistakes) {
	test(`catches ${name}`, () => expect(errorsWithEvents(change)).toContain(message));
}

test("a prediction can be a quarter, half or year", () => {
	for (const date of ["2027-Q1", "2027-H2", "2027"]) {
		const errors = errorsWithEvents((_, u, files) => {
			const id = `upcoming-${date.toLowerCase()}`;
			u.id = id;
			u.date = date;
			delete files["Assets/Data/Events/Upcoming/upcoming-2027-09.json"];
			files[`Assets/Data/Events/Upcoming/${id}.json`] = u;
		});
		expect(errors).not.toContain("upcoming-");
	}
});

test("an upcoming event needs no sources", () => {
	expect(errorsWithEvents(() => {})).not.toContain("upcoming-2027-09");
});

function errorsWithConfirmedEvent(change: (confirmed: any, files: any) => void) {
	const files = structuredClone(original);
	const confirmed = {
		kind: "confirmedEvent",
		id: "confirmed-2027-09-10",
		title: "September event",
		name: { value: "Glowtime", evidence: [{ source: "apple", quote: "Glowtime" }] },
		format: "keynote",
		date: { value: "2027-09-10", evidence: [{ source: "apple", quote: "10 September 2027" }] },
		startsAt: "2027-09-09T17:00:00Z",
		endsAt: "2027-09-09T19:00:00Z",
		location: "Apple Park, Cupertino",
		summary: "Apple's confirmed September keynote.",
		products: [{ name: "iPhone 19 Pro", category: "iphone", replaces: "iphone-18-pro" }],
		sources: { apple: { title: "Apple Event", publisher: "Apple", url: "https://www.apple.com/au/apple-events/", checked: "2027-08-25" } },
	};
	files["Assets/Data/Events/Confirmed/confirmed-2027-09-10.json"] = confirmed;
	change(confirmed, files);
	return validate(files).errors.join("\n");
}

test("a valid confirmed event passes", () => {
	expect(errorsWithConfirmedEvent(() => {})).not.toContain("confirmed-2027-09-10");
});

test("catches confirmed event id that doesn't match its date", () => {
	expect(errorsWithConfirmedEvent((c) => (c.date.value = "2027-09-11"))).toContain('id must be "confirmed-2027-09-11"');
});

test("catches confirmed event with endsAt before startsAt", () => {
	expect(errorsWithConfirmedEvent((c) => (c.endsAt = "2027-09-09T16:00:00Z"))).toContain("endsAt must be after startsAt");
});

test("catches confirmed event replacing an unknown device", () => {
	expect(errorsWithConfirmedEvent((c) => (c.products[0].replaces = "iphone-99"))).toContain("isn't a device in the catalogue");
});

test("allows live state on a confirmed event", () => {
	const errors = errorsWithConfirmedEvent((c) => {
		c.live = {
			isLive: true,
			status: "Tim Cook on stage",
			headline: "iPhone 19 Pro introduced",
			announcements: [{ time: "2027-09-09T17:15:00Z", title: "iPhone 19 Pro", detail: "New design.", symbol: "iphone" }],
		};
	});
	expect(errors).not.toContain("confirmed-2027-09-10");
});

// Beta timelines. The fixture is copied from the real iOS one, so these don't depend on what it lists later.
const betas = "Assets/Data/Betas/betas-ios-27-4.json";

function errorsAfterBetas(change: (timeline: any) => void) {
	const files = structuredClone(original);
	const timeline = files[betas];
	change(timeline);
	// A new id needs its own file name.
	delete files[betas];
	files[`Assets/Data/Betas/${timeline.id}.json`] = timeline;
	return validate(files).errors.join("\n");
}

const prediction = { stage: "developerBeta", number: 9, date: "2027-Q1", predicted: true, expected: "Emoji 18." };

const betaMistakes: [string, (t: any) => void, string][] = [
	["id that doesn't match the version", (t) => (t.minor = 5), 'id must be "betas-ios-27-5"'],
	["change limited to an unknown device", (t) => t.builds[0].changes[0].devices = ["iphone-99"], 'no device called "iphone-99"'],
	["system that isn't in the catalogue", (t) => {
		t.id = "betas-ios-99-4";
		t.major = 99;
	}, 'no operating system called "ios-99"'],
	["beta without a number", (t) => delete t.builds[0].number, "number"],
	["release with a number", (t) => (t.builds[0].stage = "release"), "must NOT be valid"],
	["build without evidence", (t) => delete t.builds[0].evidence, "evidence"],
	["change without a listed source", (t) => (t.builds[0].changes[0].source = "nope"), 'no source called "nope"'],
	["impossible date", (t) => (t.builds[0].date = "2026-02-31"), "isn't a valid date"],
	["builds out of order", (t) => t.builds.push({ ...t.builds[0], number: 2, date: "2026-12-01" }), "before the build above it"],
	["the same beta twice", (t) => t.builds.push({ ...t.builds[0] }), "listed twice"],
	["real build after a prediction", (t) => t.builds.unshift(prediction), "after every real one"],
	["prediction with a quarter and evidence", (t) => t.builds.push({ ...prediction, evidence: t.builds[0].evidence }), "must NOT be valid"],
	["prediction with a bad date", (t) => t.builds.push({ ...prediction, date: "2027-13" }), "must match pattern"],
	["real build with an expectation", (t) => (t.builds[0].expected = "Emoji 18."), "must NOT be valid"],
];

for (const [name, change, message] of betaMistakes) {
	test(`catches ${name}`, () => expect(errorsAfterBetas(change)).toContain(message));
}

test("a predicted build needs no build number or evidence", () => {
	expect(errorsAfterBetas((t) => {
		t.expected = "More Apple Intelligence features.";
		t.builds.push(prediction, { stage: "release", date: "2027", predicted: true });
	})).toBe("");
});

test("HomePod and HomeView ids leave out Software, and need no system", () => {
	for (const [platform, slug] of [["HomePod Software", "homepod"], ["HomeView Software", "homeview"]]) {
		expect(errorsAfterBetas((t) => {
			t.id = `betas-${slug}-99-4`;
			t.platform = platform;
			t.major = 99;
		})).not.toContain("betas-");
	}
});

test("a whole predicted update needs no sources or system", () => {
	expect(errorsAfterBetas((t) => {
		t.id = "betas-ios-28-0";
		t.major = 28;
		t.minor = 0;
		t.expected = "A redesign.";
		t.builds = [{ stage: "developerBeta", number: 1, date: "2027-06", predicted: true }];
		delete t.sources;
	})).toBe("");
});
