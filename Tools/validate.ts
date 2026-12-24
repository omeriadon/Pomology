// Checks every catalogue file: first its shape (JSON Schema), then whether it makes sense.
// Run with: cd Tools && bun install && bun run validate
import Ajv2020 from "ajv/dist/2020";
import { Glob } from "bun";
import { existsSync, readFileSync } from "node:fs";
import { basename, join } from "node:path";
import { checkSystems } from "./systems";

const root = join(import.meta.dir, "..");

type Json = any;
export type Files = Record<string, Json>;

export async function loadCatalogue(): Promise<Files> {
	// Glob order follows the file system, so sort it to give the same order, and the same errors, on every machine.
	const paths = await Array.fromAsync(new Glob("Assets/Data/**/*.json").scan(root));
	const files: Files = {};
	for (const path of paths.sort()) {
		files[path] = await Bun.file(join(root, path)).json();
	}
	return files;
}

/** Devices of a kind with their own shape, such as Apple Vision Pro. Every other device used device.schema.json. */
const deviceSchemas: Record<string, string> = { vision: "vision.schema.json" };

const ajv = new Ajv2020({ allErrors: true, strict: false });
for (const name of ["common", "properties", "device", "vision", "band", "part", "system", "airtag", "display", "remote", "legacy", "event", "confirmedEvent", "upcomingEvent", "betaTimeline", "glossary", "wordOfTheDay", "wallpaperCollection", "environmentCollection", "leadership", "service", "repairPrices", "translation"]) {
	ajv.addSchema(await Bun.file(join(root, `Schemas/${name}.schema.json`)).json());
}

export function validate(files: Files): { errors: string[]; warnings: string[] } {
	const errors: string[] = [];
	const warnings: string[] = [];

	// A file with the wrong shape is reported, then left out of the deeper checks below.
	const entries: [string, Json][] = [];
	for (const [path, file] of Object.entries(files)) {
		const schema = file.kind === "device"
			? deviceSchemas[file.category] ?? "device.schema.json"
			: file.kind === "part"
				? partSchemas[file.type] ?? "part.schema.json"
				: `${file.kind}.schema.json`;
		const check = ["properties", "device", "part", "system", "event", "confirmedEvent", "upcomingEvent", "betaTimeline", "glossary", "wordOfTheDay", "wallpaperCollection", "environmentCollection", "leadership", "service", "repairPrices", "translation"].includes(file.kind) && ajv.getSchema(schema);
		if (!check) {
			errors.push(`${path}: unknown kind "${file.kind}"`);
		} else if (!check(file)) {
			for (const e of check.errors ?? []) errors.push(`${path}${e.instancePath}: ${e.message}`);
		} else if (file.kind === "translation") {
			// Only a lookup table of the other files' text, so the schema is the whole check.
			if (basename(path, ".json") !== `translation-${file.language}`) errors.push(`${path}: file name must match language "${file.language}"`);
		} else {
			entries.push([path, file]);
		}
	}

	const registry = entries.filter(([, f]) => f.kind === "properties");
	if (registry.length !== 1) return { errors: [...errors, "There must be exactly one valid property list"], warnings };
	const properties = new Map<string, Json>();
	const sections = new Set(registry[0][1].sections.map((s: Json) => s.id));
	for (const p of registry[0][1].properties) {
		if (properties.has(p.key)) errors.push(`properties: "${p.key}" is listed twice`);
		if (!sections.has(p.section)) errors.push(`properties: "${p.key}" uses unknown section "${p.section}"`);
		properties.set(p.key, p);
	}

	const byID = new Map<string, Json>();
	for (const [path, f] of entries) {
		if (f.kind === "properties" || f.kind === "wordOfTheDay") continue;
		if (byID.has(f.id)) errors.push(`${path}: id "${f.id}" is already used`);
		if (basename(path, ".json") !== f.id) errors.push(`${path}: file name must match id "${f.id}"`);
		byID.set(f.id, f);
	}

	for (const [path, f] of entries) {
		if (f.kind === "properties") continue;

		// A glossary page has no sources, so checkGlossary covers it. The word of the day list is checked by checkWordOfTheDay.
		if (f.kind === "glossary" || f.kind === "wordOfTheDay") continue;

		// Wallpaper collections have no sources, so checkWallpapers covers them.
		if (f.kind === "wallpaperCollection") continue;

		// Environments have no specs, so checkEnvironments covers them.
		if (f.kind === "environmentCollection") continue;

		// Repair prices have no specs, so checkRepairs covers them.
		if (f.kind === "repairPrices") continue;

		// Leadership rosters link directly to apple.com/leadership profiles, so checkLeadership covers them.
		if (f.kind === "leadership") continue;

		// Services have no specs, so checkServices covers them.
		if (f.kind === "service") continue;

		// Predictions have no sources or evidence, so checkEvents covers all of them.
		if (f.kind === "upcomingEvent") continue;

		// Beta timelines have no specs, so checkBetas covers them.
		if (f.kind === "betaTimeline") continue;

		const checkEvidence = (where: string, evidence: Json[]) => {
			for (const e of evidence) {
				if (!f.sources[e.source]) errors.push(`${where}: no source called "${e.source}"`);
			}
		};

		// Parts have no category. On devices, a property without "categories" applies to every category, and one without "lines" to every line.
		// Macs also have a form factor, which "formFactors" can narrow a property to.
		const formFactor = f.category === "mac" ? macFormFactors[f.line] : undefined;
		const doesNotApply = (property: Json) => {
			if (f.category && property.categories && !property.categories.includes(f.category)) return `only for ${property.categories.join(", ")}, not ${f.category}`;
			if (f.category && property.lines && !property.lines.includes(f.line)) return `only for ${property.categories[0]} ${property.lines.join(", ")}, not ${f.category} ${f.line}`;
			if (formFactor && property.formFactors && !property.formFactors.includes(formFactor)) return `only for ${property.formFactors.join(", ")} Macs, not ${formFactor}`;
		};

		// A spec list can take properties from more than one scope, such as an Apple Pencil's own features and the "product" facts every Pencil and keyboard has.
		const checkSpecs = (where: string, specs: Json, scope: string | string[], needsAll: boolean) => {
			const scopes = [scope].flat();
			for (const [key, spec] of Object.entries<Json>(specs)) {
				const at = `${where}.${key}`;
				const property = properties.get(key);
				if (!property) {
					errors.push(`${at}: not in properties.json`);
					continue;
				}
				if (!scopes.includes(property.scope)) errors.push(`${at}: belongs on a ${property.scope}, not a ${scopes[0]}`);
				const reason = doesNotApply(property);
				if (reason) errors.push(`${at}: ${reason}`);
				if (spec.us) {
					checkEvidence(`${at}.us`, spec.us.evidence);
					const usProblem = typeProblem(property, spec.us.value);
					if (usProblem) errors.push(`${at}.us: ${usProblem}`);
					if (property.type === "money" && !spec.us.value?.USD) errors.push(`${at}.us: a US price is in USD`);
				}
				if (spec.value === null) {
					if (!property.nullable) errors.push(`${at}: can't be unknown. Find the value, or mark "${key}" nullable in properties.json if Apple doesn't publish it for every device`);
					continue;
				}
				if (!!spec.computed !== !!property.computed) errors.push(`${at}: ${property.computed ? "is worked out by a tool, so mark it computed instead of giving evidence" : "isn't a computed property, so it needs evidence"}`);
				checkEvidence(at, spec.evidence ?? []);
				const problem = typeProblem(property, spec.value);
				if (spec.byStorage) checkByStorage(at, key, spec, specs, byID.get(specs.chip?.value), errors);
				if (problem) errors.push(`${at}: ${problem}`);
				else if (property.type === "link" || property.type === "links") {
					for (const id of [spec.value].flat()) {
						if (id === "none") continue;
						const target = byID.get(id);
						if (!target || target.kind !== "part") errors.push(`${at}: no part called "${id}"`);
						else if (!linkFits(target.type, property.linksTo)) errors.push(`${at}: "${id}" is a ${target.type}, not a ${property.linksTo}`);
						else if (key === "chip" && f.category === "mac") {
							if (spec.variant) errors.push(`${at}: Macs name the chip version in configurations, not here`);
						} else if (target.variants && spec.variant === undefined && spec.note) {
							// Apple names the chip but not its version, so the device links the chip alone and the note says why.
						} else if (target.variants && !target.variants.some((v: Json) => v.id === spec.variant)) {
							errors.push(`${at}: "${id}" has several versions, so "variant" must name one of them, or leave it out with a note saying Apple doesn't give the version`);
						} else if (!target.variants && spec.variant) errors.push(`${at}: "${id}" has no variants`);
					}
				}
			}
			if (!needsAll) return;
			for (const p of properties.values()) {
				if (scopes.includes(p.scope) && !p.optional && !p.optionalFor?.includes(f.category) && !doesNotApply(p) && !(p.key in specs)) {
					errors.push(`${where}: "${p.key}" is missing.${p.nullable ? " Use null with a note if it's unknown" : ""}`);
				}
			}
		};

		if (f.layout) checkLayout(path, f, formFactor === "Laptop", errors);

		if (f.predecessor && !byID.has(f.predecessor)) warnings.push(`${path}: predecessor "${f.predecessor}" isn't in the catalogue yet`);
		for (const [id, s] of Object.entries<Json>(f.sources)) {
			const host = new URL(s.url).hostname;
			const isApple = host === "apple.com" || host.endsWith(".apple.com");
			if (isApple !== (s.publisher === "Apple")) errors.push(`${path}: source "${id}" has the wrong publisher for ${host}`);
		}

		if (f.kind === "event") {
			checkEvidence(`${path} date`, f.date.evidence);
			if (f.invite) checkAssets(path, [f.invite.asset], errors);
			if (f.icon) checkAssets(path, [f.icon.asset], errors);
			if (f.name) checkEvidence(`${path} name`, f.name.evidence);
			for (const h of f.highlights) checkEvidence(`${path} highlight ${h.title}`, h.evidence);
			continue;
		}

		if (f.kind === "confirmedEvent") {
			checkEvidence(`${path} date`, f.date.evidence);
			if (f.invite) checkAssets(path, [f.invite.asset], errors);
			if (f.icon) checkAssets(path, [f.icon.asset], errors);
			if (f.name) checkEvidence(`${path} name`, f.name.evidence);
			continue;
		}

		// Operating systems have no specs, so checkSystems covers the rest of them.
		if (f.kind === "system") {
			checkIcon(path, f.icon, errors);
			for (const feature of f.features ?? []) checkEvidence(`${path} feature ${feature.title}`, feature.evidence);
			continue;
		}

		if (f.kind === "part") {
			const scopes = partScopes[f.type] ?? ["part"];
			checkSpecs(`${path} specs`, f.specs, scopes, false);
			for (const v of f.variants ?? []) checkSpecs(`${path} ${v.id}`, v.specs, scopes, false);
			for (const finish of f.finishes ?? []) checkEvidence(`${path} finish ${finish.id}`, finish.evidence);
			if (f.finishes && new Set(f.finishes.map((i: Json) => i.id)).size !== f.finishes.length) errors.push(`${path}: repeated id in a list`);
			checkImages(path, f, errors);
			checkAssets(path, (f.images ?? []).map((i: Json) => i.asset).filter(Boolean), errors);
			// Apple Pencils, keyboards and every other stand-alone accessory are products, so each one has a photo.
			if (["pencil", "keyboard", "accessory", "airtag", "display", "remote", "charger", "legacy"].includes(f.type) && !f.images?.length) {
				errors.push(`${path}: no photo. An Apple Pencil, keyboard or other accessory needs one`);
			}
			if (f.type === "band") checkChart(path, f, errors, warnings);
			// Not an error, so Pencils, keyboards and bands can be added before every feature is known.
			if (["pencil", "keyboard", "band", "airtag", "display", "remote", "charger", "legacy"].includes(f.type)) {
				const missing = [...properties.values()].filter((p) => scopes.includes(p.scope) && !p.optional && !(p.key in f.specs)).map((p) => p.key);
				// Families that only the chart knows have no store page to quote.
				const chartOnly = f.chart && Object.keys(f.sources).join() === "bandbreite";
				// A legacy machine lists only what is known about it.
				if (missing.length && !chartOnly && f.type !== "legacy") warnings.push(`${path}: no value yet for ${missing.join(", ")}`);
				if (f.type !== "band") checkProduct(path, f, errors);
			}
			for (const id of f.siblings ?? []) if (!byID.has(id)) warnings.push(`${path}: sibling "${id}" isn't in the catalogue yet`);
			continue;
		}

		checkSpecs(`${path} specs`, f.specs, "device", true);
		for (const s of f.screens) checkSpecs(`${path} screen ${s.id}`, s.specs, "screen", true);
		for (const c of f.cameras) checkSpecs(`${path} camera ${c.id}`, c.specs, "camera", true);
		for (const c of f.configurations ?? []) checkSpecs(`${path} configuration ${c.id}`, c.specs, "configuration", true);
		for (const c of f.cases ?? []) checkSpecs(`${path} case ${c.id}`, c.specs, "case", true);
		if (f.cases && f.category !== "watch") errors.push(`${path}: only Apple Watches have cases`);
		for (const c of f.chargingCases ?? []) checkSpecs(`${path} charging case ${c.id}`, c.specs, "chargingCase", true);
		for (const finish of f.finishes) checkEvidence(`${path} finish ${finish.id}`, finish.evidence);
		for (const list of [f.screens, f.cameras, f.configurations ?? [], f.cases ?? [], f.chargingCases ?? [], f.finishes]) {
			if (new Set(list.map((i: Json) => i.id)).size !== list.length) errors.push(`${path}: repeated id in a list`);
		}
		checkSense(path, f, errors);
		checkIPadAccessories(path, f, byID, errors);
		checkMac(path, f, byID, errors);
		checkWatch(path, f, byID, errors);
		checkAirPods(path, f, errors);
		checkImages(path, f, errors);
	}
	checkSystems(entries, errors);
	checkVariantGroups(entries, errors);
	checkEvents(entries, byID, errors);
	checkBetas(entries, byID, errors);
	checkGlossary(entries, errors);
	checkWordOfTheDay(entries, errors, warnings);
	checkWallpapers(entries, byID, errors);
	checkEnvironments(entries, byID, errors);
	checkLeadership(entries, byID, errors);
	checkServices(entries, errors);
	checkRepairs(entries, byID, errors);
	const unknown = unknowns(files);
	for (const p of properties.values()) {
		if (p.nullable && !unknown.has(p.key)) warnings.push(`properties: no file leaves "${p.key}" unknown, so it doesn't need to be nullable`);
	}
	return { errors, warnings };
}

/** Every unknown value in the catalogue, by property, with where it is. */
export function unknowns(files: Files): Map<string, string[]> {
	const found = new Map<string, string[]>();
	const visit = (where: string, specs: Json) => {
		for (const [key, spec] of Object.entries<Json>(specs ?? {})) {
			if (spec?.value !== null) continue;
			found.set(key, [...(found.get(key) ?? []), where]);
		}
	};
	for (const f of Object.values(files)) {
		if (f.kind !== "device" && f.kind !== "part") continue;
		visit(f.id, f.specs);
		for (const list of [f.variants, f.screens, f.cameras, f.configurations, f.cases, f.chargingCases]) {
			for (const item of list ?? []) visit(`${f.id} ${item.id}`, item.specs);
		}
	}
	return found;
}

let assetNames: Set<string> | undefined;

/** Every photo's asset name: its path in `Assets` without the extension, plus the imagesets that ship in the app. */
function assets(): Set<string> {
	if (assetNames) return assetNames;
	assetNames = new Set();
	const bundled = join(root, "Special/Bundled.xcassets");
	const namespaces = new Map<string, boolean>();
	const namespaced = (folder: string) => {
		if (!namespaces.has(folder)) {
			let provides = false;
			try {
				provides = JSON.parse(readFileSync(join(bundled, folder, "Contents.json"), "utf8")).properties?.["provides-namespace"] === true;
			} catch {}
			namespaces.set(folder, provides);
		}
		return namespaces.get(folder)!;
	};
	for (const path of new Glob("**/*.imageset/Contents.json").scanSync(bundled)) {
		const parts = path.split("/").slice(0, -1);
		const folders = parts.slice(0, -1).filter((_, i) => namespaced(parts.slice(0, i + 1).join("/")));
		assetNames.add([...folders, parts.at(-1)!.replace(/\.imageset$/, "")].join("/"));
	}
	for (const path of new Glob("**/*.{heic,jpg,jpeg,png}").scanSync(join(root, "Assets/Photos"))) {
		if (!path.includes("~dark.")) assetNames.add(path.replace(/\.[^.]+$/, ""));
	}
	return assetNames;
}

/** Whether a photo has a dark version, kept beside it as `<name>~dark.<extension>`. */
function hasDarkVersion(asset: string): boolean {
	return Array.from(new Glob(`${asset.replace(/[[\]{}*?]/g, "\\$&")}~dark.*`).scanSync(join(root, "Assets/Photos"))).length > 0;
}

function checkAssets(path: string, names: string[], errors: string[]) {
	for (const name of names) if (!assets().has(name)) errors.push(`${path}: no imageset called "${name}"`);
}

/** An OS icon's copy exists, and the file says whether it has a dark version, which the app needs to know. */
function checkIcon(path: string, icon: Json, errors: string[]) {
	if (!icon?.asset) return;
	checkAssets(path, [icon.asset], errors);
	if (!assets().has(icon.asset)) return;
	const dark = hasDarkVersion(icon.asset);
	if (dark !== (icon.darkVariant === true)) errors.push(`${path}: icon.darkVariant should be ${dark ? "true" : "left out"}`);
}

/** A band family's colours from the chart. */
function checkChart(path: string, f: Json, errors: string[], warnings: string[]) {
	const chart = f.chart;
	if (!chart) return;
	const fail = (message: string) => errors.push(`${path}: ${message}`);
	if (!f.sources[chart.source]) fail(`no source called "${chart.source}"`);
	if (chart.count !== chart.bands.length) fail(`counts ${chart.count} bands but contains ${chart.bands.length} cards`);
	const ids = chart.bands.map((b: Json) => b.id);
	if (new Set(ids).size !== ids.length) fail("two bands on the chart share an id");
	const images = chart.bands.map((b: Json) => b.image).filter(Boolean);
	if (new Set(images).size !== images.length) fail("two bands on the chart share an image");
	checkAssets(path, images, errors);
	const finishes = new Set((f.finishes ?? []).map((x: Json) => x.id));
	const matched = chart.bands.map((b: Json) => b.storeFinish).filter(Boolean);
	for (const id of matched) if (!finishes.has(id)) fail(`the chart matches "${id}", which isn't a finish`);
	if (new Set(matched).size !== matched.length) fail("two bands on the chart match one finish");
}

/** The scopes a part's specs can use. Apple Pencils, keyboards and accessories are sold on their own, so they also take the "product" facts. */
const partScopes: Record<string, string[]> = {
	chip: ["chip"],
	pencil: ["pencil", "product"],
	keyboard: ["keyboard", "product"],
	band: ["band"],
	accessory: ["accessory", "product"],
	airtag: ["airtag", "product"],
	display: ["display", "product"],
	remote: ["remote", "accessory", "product"],
	charger: ["accessory", "product"],
	legacy: ["legacy", "accessory", "product"],
};

/** The extra schema each kind of part has, beyond the part schema. */
const partSchemas: Record<string, string> = {
	airtag: "airtag.schema.json",
	display: "display.schema.json",
	remote: "remote.schema.json",
	legacy: "legacy.schema.json",
};

/** Catches Apple Pencil and keyboard values that have the right type but can't be right. */
function checkProduct(path: string, f: Json, errors: string[]) {
	const value = (key: string) => f.specs[key]?.value ?? undefined;
	const fail = (message: string) => errors.push(`${path}: ${message}`);
	if (value("productAnnounced") > value("productReleased")) fail("released before it was announced");
	if (value("productReleased") > value("productDiscontinued")) fail("discontinued before it was released");
	const ranges: Record<string, number[]> = {
		pencil: [5, 50],
		airtag: [5, 50],
		remote: [20, 200],
		display: [3000, 20000],
		accessory: [40, 1000],
		charger: [5, 1000],
		// Anything from a Newton to a tower or a printer.
		legacy: [100, 60000],
	};
	const [lightest, heaviest] = ranges[f.type] ?? [100, 1000];
	if (value("productWeight") < lightest || value("productWeight") > heaviest) fail(`a weight of ${value("productWeight")} g isn't believable`);
	if (value("trackpadHaptics") === true && value("trackpad") === false) fail("has a haptic trackpad but no trackpad");
}

/** Apple Pencils count as accessories, so iPhones that support one can list it there. */
function linkFits(type: string, linksTo: string) {
	return type === linksTo || (type === "pencil" && linksTo === "accessory");
}

/** iPads list Apple Pencils and keyboards in their own sections. Hover needs both an iPad and an Apple Pencil that support it. */
function checkIPadAccessories(path: string, f: Json, byID: Map<string, Json>, errors: string[]) {
	if (f.category !== "ipad") return;
	const fail = (message: string) => errors.push(`${path}: ${message}`);
	const linked = (key: string) => [f.specs[key]?.value ?? []].flat().filter((id: string) => id !== "none").map((id: string) => byID.get(id));
	if (linked("accessories").some((part: Json) => part?.type === "pencil")) fail("list Apple Pencils under pencils, not accessories");
	if (linked("accessories").some((part: Json) => part?.type === "keyboard")) fail("list keyboards under keyboards, not accessories");
	// Each keyboard size is its own part, so it has to be made for this iPad's screen size. Apple rounds, so a 12.9-inch screen takes a 13-inch keyboard.
	const screenSize = f.screens[0]?.specs.screenSize?.value;
	for (const keyboard of linked("keyboards")) {
		const size = keyboard?.specs?.keyboardScreenSize?.value;
		if (screenSize && size && Math.abs(size - screenSize) > 0.5) fail(`${keyboard.name} is for ${size}-inch iPads, not ${screenSize}-inch`);
	}
	const pencils = linked("pencils").filter(Boolean);
	if (f.specs.pencilHover?.value === true && pencils.length && pencils.every((p: Json) => p.specs.hover?.value === false)) {
		fail("supports hover, but none of its Apple Pencils can hover");
	}
}

/** Each Mac line has one form factor. */
const macFormFactors: Record<string, string> = {
	"macbook-air": "Laptop",
	"macbook-pro": "Laptop",
	"macbook": "Laptop",
	"macbook-neo": "Laptop",
	imac: "All-in-One",
	"mac-mini": "Desktop",
	"mac-studio": "Desktop",
	"mac-pro": "Desktop",
	"xserve": "Desktop",
};

/** Macs come in configurations, and their screens and cameras follow from their form factor. */
function checkMac(path: string, f: Json, byID: Map<string, Json>, errors: string[]) {
	if (f.category !== "mac") return;
	const fail = (message: string) => errors.push(`${path}: ${message}`);
	const formFactor = macFormFactors[f.line];
	const stated = f.specs.formFactor?.value;
	if (stated && stated !== formFactor) fail(`a ${f.line} is ${formFactor}, not ${stated}`);

	if (formFactor === "Desktop") {
		if (f.screens.length || f.cameras.length) fail("a desktop Mac has no built-in screen or camera");
	} else {
		if (f.screens.length !== 1) fail(`a ${formFactor === "Laptop" ? "laptop" : "all-in-one"} has one built-in screen`);
		if (!f.cameras.length) fail("no built-in camera");
	}
	if (f.cameras.some((c: Json) => c.specs.cameraPosition?.value === "Rear")) fail("a Mac has no rear camera");

	// Each configuration is one version of the chip, so they have to line up with the chip's variants.
	const chip = byID.get(f.specs.chip?.value);
	if (chip?.kind === "part" && chip.type === "chip") {
		const versions = (chip.variants ?? []).map((v: Json) => v.id);
		for (const c of f.configurations) {
			if (versions.length && !versions.includes(c.id)) fail(`configuration "${c.id}" isn't a version of ${chip.name} (${versions.join(", ")})`);
		}
		if (!versions.length && f.configurations.length > 1) fail(`${chip.name} has only one version, so there's only one configuration`);
	}

	for (const c of f.configurations) {
		const value = (key: string) => c.specs[key]?.value;
		for (const [standard, toOrder] of [["memory", "memoryToOrder"], ["storageOptions", "storageToOrder"]]) {
			// A chip version that's configure-to-order only has no standard sizes, so all of its sizes are to order.
			if (value(standard)?.length === 0) {
				if (value(toOrder)?.length === 0) fail(`configuration ${c.id}: "${standard}" and "${toOrder}" can't both be empty`);
				continue;
			}
			if (!value(standard)) continue; // Unknown standard sizes, so there's nothing to compare with.
			const smallest = Math.min(...value(standard));
			for (const size of value(toOrder) ?? []) {
				if (size <= smallest || value(standard)?.includes(size)) fail(`configuration ${c.id}: ${size} in ${toOrder} must be larger than the smallest ${standard} and not one of them`);
			}
		}
	}
	const standard = f.configurations.filter((c: Json) => c.specs.memory?.value?.length !== 0);
	const prices = standard.map((c: Json) => c.specs.startingPrice?.value?.AUD);
	const launch = f.specs.launchPrice?.value?.AUD;
	if (launch && prices.every(Boolean) && launch !== Math.min(...prices)) fail(`launchPrice is A$${launch}, but the cheapest configuration starts at A$${Math.min(...prices)}`);

	const [thunderboltPorts, thunderbolt] = [f.specs.thunderboltPorts?.value, f.specs.thunderboltVersion?.value];
	if (thunderboltPorts === 0 && thunderbolt && thunderbolt !== "None") fail(`has no Thunderbolt ports, so "thunderboltVersion" is None, not ${thunderbolt}`);
	if (thunderboltPorts > 0 && thunderbolt === "None") fail('has Thunderbolt ports, so "thunderboltVersion" can\'t be None');

	if (f.specs.hdmi?.value === true && !f.specs.hdmiMax) fail('has an HDMI port, so "hdmiMax" is needed');
	if (f.specs.hdmi?.value === false && f.specs.hdmiMax) fail('has no HDMI port, so leave out "hdmiMax"');
}

/** Each Apple Watch size comes in several cases. Its device-wide weight and price are the lightest and cheapest of them. */
function checkWatch(path: string, f: Json, byID: Map<string, Json>, errors: string[]) {
	if (f.category !== "watch") return;
	const fail = (message: string) => errors.push(`${path}: ${message}`);
	const value = (key: string) => f.specs[key]?.value ?? undefined;
	const caseValues = (key: string) => f.cases.map((c: Json) => c.specs[key]?.value ?? undefined);

	const kinds = f.cases.map((c: Json) => [c.specs.caseMaterial?.value, c.specs.caseCellular?.value]);
	const known = kinds.filter(([material, cellular]: Json[]) => material && typeof cellular === "boolean").map((k: Json[]) => k.join(" "));
	if (new Set(known).size !== known.length) fail("two cases have the same material and connectivity");

	const weights = caseValues("caseWeight");
	for (const [i, weight] of weights.entries()) {
		if (weight !== undefined && (weight < watchWeights[0] || weight > watchWeights[1])) fail(`case ${f.cases[i].id}: a weight of ${weight} g isn't believable`);
	}
	if (value("weight") && weights.every(Boolean) && value("weight") !== Math.min(...weights)) {
		fail(`weight is ${value("weight")} g, but the lightest case is ${Math.min(...weights)} g`);
	}
	const prices = caseValues("casePrice").map((price: Json) => price?.AUD);
	const launch = value("launchPrice")?.AUD;
	if (launch && prices.every(Boolean) && launch !== Math.min(...prices)) fail(`launchPrice is A$${launch}, but the cheapest case starts at A$${Math.min(...prices)}`);

	// A finish is a colour of one case material, so its frame has to be one of them.
	const materials = caseValues("caseMaterial");
	if (materials.every(Boolean)) {
		for (const finish of f.finishes) {
			if (!materials.includes(finish.frame)) fail(`finish ${finish.id}: "${finish.frame}" isn't the material of any case (${[...new Set(materials)].join(", ")})`);
		}
	}

	// The range belongs to the depth gauge, so it's there exactly when the watch has one.
	if (value("depthGauge") !== true && "depthGaugeRange" in f.specs) fail('has no known depth gauge, so leave out "depthGaugeRange"');
	if (value("depthGauge") === true && !("depthGaugeRange" in f.specs)) fail('has a depth gauge, so "depthGaugeRange" is needed');

	const linked = (key: string) => [value(key) ?? []].flat().filter((id: string) => id !== "none").map((id: string) => byID.get(id));
	if (linked("accessories").some((part: Json) => part?.type === "band")) fail("bands aren't tied to any watch, so leave them out of accessories");
}

const watchWeights = [15, 100];

/** AirPods with earbuds come with a charging case. AirPods Max don't. */
function checkAirPods(path: string, f: Json, errors: string[]) {
	if (f.category !== "airpods") return;
	const fail = (message: string) => errors.push(`${path}: ${message}`);
	const value = (key: string) => f.specs[key]?.value ?? undefined;
	const cases = f.chargingCases ?? [];
	if (f.line === "max" && cases.length) fail("AirPods Max have no charging case");
	if (f.line !== "max" && !cases.length) fail("AirPods with earbuds need at least one charging case");

	if (value("adaptiveAudio") === true && (value("activeNoiseCancellation") === false || value("transparencyMode") === false)) {
		fail("Adaptive Audio needs both noise cancellation and Transparency");
	}
	const released = cases.map((c: Json) => c.specs.chargingCaseReleased?.value);
	if (value("released") && released.length && released.every(Boolean)) {
		if (released.some((d: string) => d < value("released"))) fail("a charging case was sold before the AirPods were released");
		else if (!released.includes(value("released"))) fail("none of the charging cases was sold on release day");
	}
	for (const { id, specs } of cases) {
		const [single, total] = [value("listeningTime"), specs.listeningTimeWithCase?.value];
		if (single && total && total <= single) fail(`charging case ${id}: listening time with the case has to be longer than on one charge`);
		const weight = specs.chargingCaseWeight?.value;
		if (weight && (weight < 20 || weight > 100)) fail(`charging case ${id}: a weight of ${weight} g isn't believable`);
	}
}

/** A product with photos has exactly one for each of its finishes, or one with no finish when it has none. */
function checkImages(path: string, f: Json, errors: string[]) {
	if (!f.images) return;
	const fail = (message: string) => errors.push(`${path}: ${message}`);
	const finishes = (f.finishes ?? []).map((x: Json) => x.name);
	const images = f.images.map((x: Json) => x.finish ?? null);
	// Apple no longer has a photo of every colour of an iPod or an Intel MacBook from before 2018.
	const isOldMac = f.category === "mac" && f.specs?.released?.value < "2018";
	// A legacy machine also has photos that show no finish, such as its back or inside, and only its photos have captions.
	const isLegacy = f.type === "legacy";
	if (!isLegacy && f.images.some((x: Json) => x.caption)) fail("only a legacy machine's photos have captions");
	if (f.category !== "ipod" && !isOldMac) for (const name of finishes) if (!images.includes(name)) fail(`no image for the ${name} finish`);
	for (const finish of images) {
		if (finish && !finishes.includes(finish)) fail(`"${finish}" isn't a finish`);
		else if (!finish && finishes.length && !isLegacy) fail("an image with no finish, but this has finishes");
	}
	if (!finishes.length && images.length > 1 && !isLegacy) fail("one image is enough when there are no finishes");
	const shown = isLegacy ? images.filter((finish: string | null) => finish) : images;
	if (new Set(shown).size !== shown.length) fail("two images for one finish");
	const sources = f.images.map((x: Json) => x.asset ?? x.value);
	if (isLegacy && new Set(sources).size !== sources.length) fail("the same photo is listed twice");
}

/** Memory that depends on storage: every size the device lists must be in a group, and the groups must differ. */
function checkByStorage(at: string, key: string, spec: Json, specs: Json, chip: Json | undefined, errors: string[]) {
	if (key !== "ram" && key !== "memory") {
		errors.push(`${at}: only "ram" and "memory" can have "byStorage"`);
		return;
	}
	const list = (values: number[]) => [...new Set(values)].sort((a, b) => a - b).join(", ");
	const memory = list(spec.byStorage.flatMap((g: Json) => g.memory));
	const storage = list(spec.byStorage.flatMap((g: Json) => g.storage));
	const values = (name: string): number[] => specs[name]?.value ?? [];
	if (key === "ram") {
		const smallest = [...spec.byStorage].sort((a: Json, b: Json) => Math.min(...a.storage) - Math.min(...b.storage))[0];
		if (!smallest.memory.includes(spec.value)) errors.push(`${at}: the value must be the memory for the smallest storage size`);
	} else {
		const all = list([...spec.value, ...values("memoryToOrder")]);
		if (memory !== all) errors.push(`${at}: "byStorage" has memory ${memory}, but the configuration has ${all}`);
	}
	const allStorage = list(key === "ram" ? values("storage") : [...values("storageOptions"), ...values("storageToOrder")]);
	if (storage !== allStorage) errors.push(`${at}: "byStorage" has storage ${storage}, but the device has ${allStorage}`);
	if (new Set(spec.byStorage.map((g: Json) => list(g.storage))).size !== spec.byStorage.length) errors.push(`${at}: two "byStorage" groups have the same storage, so join them`);
	for (const { variant } of spec.byStorage) {
		if (variant && key === "memory") errors.push(`${at}: Macs name the chip version in configurations, not here`);
		else if (variant && !chip?.variants?.some((v: Json) => v.id === variant)) errors.push(`${at}: the chip has no version "${variant}"`);
	}
}

function typeProblem(p: Json, value: Json): string | undefined {
	const isNumber = (v: Json) => typeof v === "number" && v > 0;
	const isText = (v: Json) => typeof v === "string" && v.trim().length > 0;
	const isList = (check: (v: Json) => boolean) => Array.isArray(value) && value.every(check);
	const ok: Record<string, () => boolean> = {
		number: () => isNumber(value) || (p.allowNone === true && value === 0),
		numbers: () => isList(p.allowNone === true ? (v) => typeof v === "number" && v >= 0 : isNumber) && (value.length > 0 || p.allowNone === true),
		boolean: () => typeof value === "boolean",
		text: () => isText(value),
		texts: () => isList(isText) && value.length > 0,
		choice: () => p.options.includes(value),
		choices: () => isList((v) => p.options.includes(v)),
		date: () => isText(value) && /^\d{4}-\d{2}-\d{2}$/.test(value) && new Date(value).toISOString().startsWith(value),
		money: () => value && typeof value === "object" && !Array.isArray(value) && Object.keys(value).length > 0 && Object.entries(value).every(([k, v]) => /^[A-Z]{3}$/.test(k) && isNumber(v)),
		resolution: () => isList(isNumber) && value.length === 2 && value.every((side) => side > 0),
		link: () => isText(value),
		links: () => isList(isText),
		wirelessCharging: () => {
			if (!value || typeof value !== "object" || Array.isArray(value)) return false;
			if (value.case === "none") return Object.keys(value).length === 1;
			return ["qi", "magsafe", "qi2-magsafe"].includes(value.case) && Object.keys(value).length === 2 && isNumber(value.speed);
		},
	};
	let fits = false;
	try {
		fits = ok[p.type]();
	} catch {}
	if (fits) return;
	return `${JSON.stringify(value)} isn't a valid ${p.type}${p.options ? ` (${p.options.join(", ")})` : ""}`;
}

/** Catches values that have the right type but can't be right. */
// The cutout options differ by kind of device.
const cutoutsByCategory: Record<string, string[]> = {
	iphone: ["Square Display", "Notch", "Smaller Notch", "Dynamic Island", "Smaller Dynamic Island", "Side Dynamic Island", "Under Display"],
	ipad: ["Home Button", "No Home Button"],
	mac: ["None", "Notch", "Dynamic Island"],
};

function checkSense(path: string, f: Json, errors: string[]) {
	const value = (key: string) => f.specs[key]?.value ?? undefined;
	const fail = (message: string) => errors.push(`${path}: ${message}`);

	const landmarks = (f.whatChanged ?? []).map((c: Json) => c.breakthrough === true);
	if (landmarks.filter(Boolean).length > 2) fail("more than two breakthroughs in whatChanged");
	if (landmarks.lastIndexOf(true) >= landmarks.filter(Boolean).length) fail("breakthroughs go first in whatChanged");

	if (value("announced") > value("released")) fail("released before it was announced");
	if (value("released") > value("discontinued")) fail("discontinued before it was released");
	// A device can't be sold new once it has a discontinued date, and Apple's vintage and obsolete lists only hold products it has stopped selling.
	if (value("store") === "New" && value("discontinued")) fail('sold "New" but has a discontinued date: remove one of them, or change "store" if Apple still sells it refurbished');
	if (value("serviceStatus") && value("store") === "New") fail("on Apple's vintage or obsolete list, so it can't be sold new");
	// AirPods weigh one earbud, or the whole headphones for AirPods Max.
	const weights: Record<string, number[]> = {
		iphone: [100, 400],
		ipad: [250, 800],
		mac: [500, 20000],
		watch: watchWeights,
		airpods: f.line === "max" ? [300, 500] : [3, 10],
		homepod: [300, 3000],
		// The first Apple TV weighed 1.09 kg.
		appletv: [100, 1200],
		homeview: [200, 1500],
		vision: [500, 1200],
		ipod: [10, 250],
	};
	const [lightest, heaviest] = weights[f.category];
	for (const key of ["weight", "weightCellular"]) {
		if (value(key) < lightest || value(key) > heaviest) fail(`a ${key} of ${value(key)} g isn't believable`);
	}

	const rear = f.cameras.filter((c: Json) => c.specs.cameraPosition.value === "Rear").length;
	// The first iPad had no cameras at all, so an iPad only needs a rear camera when it has any.
	if (rear === 0 && (f.category === "iphone" || (f.category === "ipad" && f.cameras.length))) fail("no rear camera");
	// iPhone X and XS had two rear cameras. Every Pro iPhone since the iPhone 11 Pro has three.
	if (f.category === "iphone" && ["pro", "pro-max"].includes(f.line) && value("released") >= "2019-09-01" && rear < 3) fail("a Pro iPhone should have three rear cameras");

	for (const { id, specs } of f.screens) {
		const cutout = specs.cutout?.value;
		const cutouts = cutoutsByCategory[f.category];
		if (cutout && cutouts && !cutouts.includes(cutout)) fail(`screen ${id}: cutout "${cutout}" isn't one for ${f.category} (${cutouts.join(", ")})`);
		const [size, pixels, ppi] = ["screenSize", "resolution", "pixelDensity"].map((k) => specs[k]?.value);
		if (size && pixels && ppi) {
			const expected = Math.hypot(...(pixels as [number, number])) / size;
			if (Math.abs(expected - ppi) / ppi > 0.03) fail(`screen ${id}: size and resolution give ${Math.round(expected)} ppi, not ${ppi}`);
		}
		const [typical, hdr, outdoor] = ["brightnessTypical", "brightnessHDR", "brightnessOutdoor"].map((k) => specs[k]?.value);
		// iPhones get brighter outdoors than for HDR. Mac laptops don't.
		const outdoorFirst = f.category !== "mac" && hdr && outdoor && hdr > outdoor;
		if ((typical && hdr && typical > hdr) || outdoorFirst) fail(`screen ${id}: brightness values are out of order`);
	}
}

/** A past event's devices and systems are in the catalogue, and between them the events cover every device since the first one. */
function checkEvents(entries: [string, Json][], byID: Map<string, Json>, errors: string[]) {
	const listedIn = new Map<string, string>();
	let first: string | undefined;
	for (const [path, f] of entries) {
		const fail = (message: string) => errors.push(`${path}: ${message}`);
		if (f.kind === "upcomingEvent") {
			const date = String(f.date ?? "").toLowerCase();
			if (!`${f.id}-`.startsWith(`upcoming-${date}-`)) fail(`id must be "upcoming-${date}", with a suffix if needed`);
			for (const { replaces } of f.products ?? []) {
				if (replaces && byID.get(replaces)?.kind !== "device") fail(`replaces "${replaces}", which isn't a device in the catalogue`);
			}
			continue;
		}
		if (f.kind === "confirmedEvent") {
			const date = String(f.date?.value ?? "");
			if (!`${f.id}-`.startsWith(`confirmed-${date}-`)) fail(`id must be "confirmed-${date}", with a suffix if needed`);
			if (Number.isNaN(Date.parse(f.startsAt))) fail(`startsAt "${f.startsAt}" isn't a valid ISO 8601 date`);
			if (f.endsAt) {
				if (Number.isNaN(Date.parse(f.endsAt))) fail(`endsAt "${f.endsAt}" isn't a valid ISO 8601 date`);
				else if (Date.parse(f.endsAt) <= Date.parse(f.startsAt)) fail("endsAt must be after startsAt");
			}
			for (const { replaces } of f.products ?? []) {
				if (replaces && byID.get(replaces)?.kind !== "device") fail(`replaces "${replaces}", which isn't a device in the catalogue`);
			}
			continue;
		}
		if (f.kind !== "event") continue;
		if (f.watch?.youtubeUnofficial && ["youtube", "appleTV", "podcasts"].some((key) => f.watch[key])) {
			fail("youtubeUnofficial is only for events Apple published no upload of");
		}
		const date = f.date.value;
		if (!first || date < first) first = date;
		for (const id of f.systems) if (byID.get(id)?.kind !== "system") fail(`no operating system called "${id}"`);
		for (const id of f.devices) {
			const device = byID.get(id);
			if (device?.kind !== "device") {
				fail(`no device called "${id}"`);
				continue;
			}
			if (listedIn.has(id)) fail(`"${id}" is already in ${listedIn.get(id)}`);
			else listedIn.set(id, f.id);
			const announced = device.specs.announced?.value;
			if (!announced) continue;
			const days = (Date.parse(announced) - Date.parse(date)) / 86_400_000;
			if (days < 0 || days > 4) fail(`"${id}" was announced on ${announced}, not on ${date} or up to 4 days after`);
		}
	}
	if (!first) return;
	for (const [path, f] of entries) {
		if (f.kind !== "device" || listedIn.has(f.id)) continue;
		const announced = f.specs.announced?.value;
		if (announced && announced >= first) errors.push(`${path}: announced on ${announced}, but no event lists it`);
	}
}

/** The platforms the catalogue has operating systems for. A beta timeline on one of them belongs to its system. */
const systemPlatforms = ["iOS", "iPadOS", "macOS", "watchOS", "tvOS", "visionOS"];

/** Each part on a device's diagrams has a listed source, is there once, and fits on the face it's on. */
function checkLayout(path: string, f: Json, isLaptop: boolean, errors: string[]) {
	const size = (key: string) => f.specs[key]?.value ?? undefined;
	const chargingCase = f.chargingCases?.find((c: Json) => c.specs.chargingCaseHeight?.value)?.specs;
	const seen = new Set<string>();
	for (const p of f.layout) {
		const at = `${path} layout ${p.part} on the ${p.face}`;
		if (!f.sources[p.source]) errors.push(`${at}: no source called "${p.source}"`);
		const place = [p.part, p.face, p.state, p.x, p.y].join();
		if (seen.has(place)) errors.push(`${at}: listed twice in the same place`);
		seen.add(place);

		const isEdge = p.face === "left" || p.face === "right";
		let across = isEdge ? size("depth") : size("width");
		// A MacBook's sides run from its hinge to its front, and its lid is as tall as it is deep.
		let down = isLaptop ? size("depth") : size("height");
		// Apple gives the size of HomeView's display, and its stand reaches lower.
		if (f.category === "homeview") down = undefined;
		if (p.state === "closed") [across, down] = [size("widthClosed"), size("heightClosed")];
		if (p.state === "case") [across, down] = [chargingCase?.chargingCaseWidth?.value, chargingCase?.chargingCaseHeight?.value];
		// Rounding, and Apple's drawings being up to half a millimetre away from its tech specs.
		const slack = 0.5;
		// A touch area can have a width and no height.
		const fits = (middle: number | undefined, length = 0, whole: number | undefined) =>
			middle === undefined || whole === undefined || (middle - length / 2 >= -slack && middle + length / 2 <= whole + slack);
		if (!fits(p.x, p.width, across)) errors.push(`${at}: goes past the device's side`);
		if (!fits(p.y, p.height, down)) errors.push(`${at}: goes past the device's top or bottom`);
	}
}

/** A beta timeline's builds are in order, cite their sources, and belong to an operating system in the catalogue. */
function checkBetas(entries: [string, Json][], byID: Map<string, Json>, errors: string[]) {
	for (const [path, f] of entries) {
		if (f.kind !== "betaTimeline") continue;
		const fail = (message: string) => errors.push(`${path}: ${message}`);
		// "HomePod Software" is `homepod` in ids.
		const expected = `betas-${f.platform.split(" ")[0].toLowerCase()}-${f.major}-${f.minor}`;
		if (f.id !== expected) fail(`id must be "${expected}"`);
		const sources = f.sources ?? {};
		for (const [id, s] of Object.entries<Json>(sources)) {
			const host = new URL(s.url).hostname;
			const isApple = host === "apple.com" || host.endsWith(".apple.com");
			if (isApple !== (s.publisher === "Apple")) fail(`source "${id}" has the wrong publisher for ${host}`);
		}
		const real = f.builds.filter((b: Json) => !b.predicted);
		if (real.length && systemPlatforms.includes(f.platform)) {
			const system = `${f.platform.toLowerCase()}-${f.major}`;
			if (byID.get(system)?.kind !== "system") fail(`no operating system called "${system}"`);
		}
		let sawPrediction = false;
		let lastDate = "";
		const seen = new Set<string>();
		f.builds.forEach((b: Json, index: number) => {
			const at = `build ${index + 1}`;
			for (const e of b.evidence ?? []) if (!sources[e.source]) fail(`${at}: no source called "${e.source}"`);
			for (const c of b.changes ?? []) {
				if (!sources[c.source]) fail(`${at}: no source called "${c.source}"`);
				for (const id of c.devices ?? []) if (byID.get(id)?.kind !== "device") fail(`${at}: no device called "${id}"`);
			}
			if (!b.predicted && (Number.isNaN(Date.parse(b.date)) || !new Date(b.date).toISOString().startsWith(b.date))) fail(`${at}: "${b.date}" isn't a valid date`);
			const key = `${b.stage} ${b.number ?? 0} ${b.revision ?? 1} ${b.build ?? ""}`;
			if (seen.has(key)) fail(`${at}: the same build is listed twice`);
			seen.add(key);
			if (b.predicted) {
				sawPrediction = true;
				return;
			}
			if (sawPrediction) fail(`${at}: predicted builds come after every real one`);
			if (b.date < lastDate) fail(`${at}: dated ${b.date}, before the build above it`);
			lastDate = b.date;
		});
	}
}

function checkVariantGroups(entries: [string, Json][], errors: string[]) {
	const groups = new Map<string, { path: string; device: Json }[]>();
	for (const [path, f] of entries) {
		if (f.kind !== "device" || !f.variantGroup) continue;
		const list = groups.get(f.variantGroup.id) ?? [];
		list.push({ path, device: f });
		groups.set(f.variantGroup.id, list);
	}
	for (const [id, members] of groups) {
		if (members.length < 2) {
			errors.push(`${members[0].path}: variantGroup "${id}" only has one device`);
			continue;
		}
		const categories = new Set(members.map((m) => m.device.category));
		if (categories.size > 1) errors.push(`variantGroup "${id}": mixes categories (${[...categories].join(", ")})`);
		const names = new Set(members.map((m) => m.device.variantGroup.name));
		if (names.size > 1) errors.push(`variantGroup "${id}": members disagree on name (${[...names].join(" vs ")})`);
		const labels = new Set<string>();
		for (const { path, device } of members) {
			const label = device.variantGroup.label;
			if (labels.has(label)) errors.push(`${path}: variantGroup "${id}" repeats label "${label}"`);
			labels.add(label);
		}
	}
}

/** Letters and digits only, in lower case, with hyphens as spaces, so "Always-On" sorts as "always on". */
const sortKey = (term: string) => term.toLowerCase().replace(/-/g, " ").replace(/[^a-z0-9 ]/g, "");

/** Each page's terms are in order and start with the page's letter, no term repeats, and the spelling is Australian. */
/** The word of the day lists each glossary term once. A term added to the glossary but not yet listed is a warning: rerun Tools/build_word_of_the_day.py. */
function checkWordOfTheDay(entries: [string, Json][], errors: string[], warnings: string[]) {
	const lists = entries.filter(([, f]) => f.kind === "wordOfTheDay");
	if (lists.length > 1) errors.push("There must be only one word of the day list");
	const glossary = new Set(entries.filter(([, f]) => f.kind === "glossary").flatMap(([, f]) => f.terms.map((t: Json) => t.term)));
	const listed = new Set<string>();
	for (const [path, f] of lists) {
		for (const term of f.terms) {
			if (!glossary.has(term)) errors.push(`${path}: "${term}" isn't a glossary term`);
			listed.add(term);
		}
		const missing = [...glossary].filter((term) => !listed.has(term));
		if (missing.length) warnings.push(`${path}: ${missing.length} glossary term${missing.length === 1 ? " isn't" : "s aren't"} in the word of the day yet, so run Tools/build_word_of_the_day.py`);
	}
}

function checkGlossary(entries: [string, Json][], errors: string[]) {
	const seen = new Map<string, string>();
	const american = /\b(colors?|colored|optimiz\w*|organiz\w*|customiz\w*|personaliz\w*|centers?|aluminum|gray|behavior|favorite|realiz\w*|recogniz\w*|stabiliz\w*|synchroniz\w*|minimiz\w*|maximiz\w*|summariz\w*|analyz\w*|defense|catalog)\b/i;
	for (const [path, f] of entries) {
		if (f.kind !== "glossary") continue;
		if (f.id !== `glossary-${f.letter === "#" ? "numbers" : f.letter.toLowerCase()}`) errors.push(`${path}: id "${f.id}" doesn't match the letter "${f.letter}"`);
		let previous = "";
		for (const t of f.terms) {
			const key = t.term.toLowerCase();
			const first = t.term[0].toUpperCase();
			if ((f.letter === "#" ? !/[0-9]/.test(first) : first !== f.letter)) errors.push(`${path}: "${t.term}" doesn't belong under ${f.letter}`);
			if (seen.has(key)) errors.push(`${path}: "${t.term}" is also in ${seen.get(key)}`);
			seen.set(key, path);
			if (previous && sortKey(previous) > sortKey(t.term)) errors.push(`${path}: "${t.term}" is out of order, after "${previous}"`);
			previous = t.term;
			if (!/[.?)"]$/.test(t.definition)) errors.push(`${path}: the definition of "${t.term}" doesn't end with a full stop`);
			if (american.test(t.definition)) errors.push(`${path}: the definition of "${t.term}" may use American spelling: ${t.definition.match(american)![0]}`);
		}
	}
}

/** Every wallpaper has valid device/system links, existing imagesets, and no duplicate IDs or assets. */
function checkWallpapers(entries: [string, Json][], byID: Map<string, Json>, errors: string[]) {
	const seenIDs = new Map<string, string>();
	const seenAssets = new Map<string, string>();
	for (const [path, f] of entries) {
		if (f.kind !== "wallpaperCollection") continue;
		for (const w of f.wallpapers) {
			if (seenIDs.has(w.id)) errors.push(`${path}: wallpaper id "${w.id}" is already in ${seenIDs.get(w.id)}`);
			seenIDs.set(w.id, path);
			if (!w.devices?.length && !w.systems?.length) errors.push(`${path}: wallpaper "${w.id}" must link at least one device or system`);
			for (const id of w.devices ?? []) {
				if (byID.get(id)?.kind !== "device") errors.push(`${path}: wallpaper "${w.id}" references unknown device "${id}"`);
			}
			for (const id of w.systems ?? []) {
				if (byID.get(id)?.kind !== "system") errors.push(`${path}: wallpaper "${w.id}" references unknown system "${id}"`);
			}
			const assetList = [w.asset, w.darkAsset].filter(Boolean) as string[];
			checkAssets(`${path} (${w.id})`, assetList, errors);
			for (const a of assetList) {
				if (seenAssets.has(a)) errors.push(`${path}: wallpaper asset "${a}" is duplicated (also used by ${seenAssets.get(a)})`);
				seenAssets.set(a, `${path} (${w.id})`);
			}
		}
	}
}

/** Every environment arrived with a real visionOS, cites a source, and has its picture. */
function checkEnvironments(entries: [string, Json][], byID: Map<string, Json>, errors: string[]) {
	const seen = new Set<string>();
	for (const [path, f] of entries) {
		if (f.kind !== "environmentCollection") continue;
		for (const e of f.environments) {
			const where = `${path} (${e.id})`;
			if (seen.has(e.id)) errors.push(`${where}: this id is used twice`);
			seen.add(e.id);
			if (byID.get(e.system)?.platform !== "visionOS") errors.push(`${where}: "${e.system}" isn't a visionOS version`);
			for (const x of e.evidence) if (!f.sources[x.source]) errors.push(`${where}: no source called "${x.source}"`);
			checkAssets(where, [e.preview], errors);
		}
	}
}

/** Every repair price belongs to one device or part, and cites one of Apple's pages. */
function checkRepairs(entries: [string, Json][], byID: Map<string, Json>, errors: string[]) {
	const seen = new Set<string>();
	for (const [path, f] of entries) {
		if (f.kind !== "repairPrices") continue;
		for (const item of f.items) {
			const where = `${path} (${item.id})`;
			if (seen.has(item.id)) errors.push(`${where}: listed twice`);
			seen.add(item.id);
			if (!["device", "part"].includes(byID.get(item.id)?.kind)) errors.push(`${where}: no device or part has this id`);
			if (!f.sources[item.source]) errors.push(`${where}: no source called "${item.source}"`);
			for (const repair of item.repairs) {
				if (repair.prices.length > 1 && repair.prices.some((p: Json) => !p.title)) errors.push(`${where}: ${repair.title} has several prices, so each needs a title`);
			}
		}
	}
}

/** Every leader has a unique id, valid reporting lines, valid event links, an existing portrait and Australian spelling. */
function checkLeadership(entries: [string, Json][], byID: Map<string, Json>, errors: string[]) {
	const seenIDs = new Map<string, string>();
	const leaderIDs = new Set<string>();
	const american = /\b(colors?|colored|optimiz\w*|organiz\w*|customiz\w*|personaliz\w*|centers?|aluminum|gray|behavior|favorite|realiz\w*|recogniz\w*|stabiliz\w*|synchroniz\w*|minimiz\w*|maximiz\w*|summariz\w*|analyz\w*|defense|catalog|fulfillment|honor|honors|honoring)\b/i;

	for (const [path, f] of entries) {
		if (f.kind !== "leadership") continue;
		for (const leader of f.leaders) {
			if (seenIDs.has(leader.id)) errors.push(`${path}: leader id "${leader.id}" is already in ${seenIDs.get(leader.id)}`);
			seenIDs.set(leader.id, path);
			leaderIDs.add(leader.id);
		}
	}

	for (const [path, f] of entries) {
		if (f.kind !== "leadership") continue;
		for (const leader of f.leaders) {
			for (const managerID of leader.reportsTo ?? []) {
				if (managerID === leader.id) errors.push(`${path}: leader "${leader.id}" cannot report to themselves`);
				else if (!leaderIDs.has(managerID)) errors.push(`${path}: leader "${leader.id}" reports to unknown leader "${managerID}"`);
			}
			for (const eventID of leader.events ?? []) {
				if (byID.get(eventID)?.kind !== "event") errors.push(`${path}: leader "${leader.id}" references unknown event "${eventID}"`);
			}
			checkAssets(`${path} (${leader.id})`, [leader.portrait], errors);
			for (const text of [leader.summary, ...leader.bio]) {
				if (american.test(text)) errors.push(`${path}: leader "${leader.id}" may use American spelling: ${text.match(american)![0]}`);
			}
		}
	}
}

/** Every row answers for every plan, everything known is sourced, anything unknown says why, and every icon has a file. */
function checkServices(entries: [string, Json][], errors: string[]) {
	for (const [path, f] of entries) {
		if (f.kind !== "service") continue;
		const unique = (what: string, ids: string[]) => {
			for (const id of new Set(ids.filter((id, i) => ids.indexOf(id) !== i))) errors.push(`${path}: ${what} id "${id}" is used twice`);
		};
		const cited = (where: string, evidence: Json[] = []) => {
			for (const e of evidence) if (!f.sources[e.source]) errors.push(`${where}: no source called "${e.source}"`);
		};
		const hasIcon = (where: string, icon?: string) => {
			if (icon && !["heic", "png", "jpg", "jpeg"].some((ext) => existsSync(join(root, `Assets/Photos/${icon}.${ext}`)))) {
				errors.push(`${where}: no file for the icon "${icon}" in Assets/Photos`);
			}
		};
		const plans: string[] = f.plans.map((p: Json) => p.id);
		unique("plan", plans);
		unique("group", f.groups.map((g: Json) => g.id));
		unique("feature", f.groups.flatMap((g: Json) => g.features.map((x: Json) => x.id)));
		cited(path, f.evidence);
		hasIcon(path, f.icon);
		for (const plan of f.plans) {
			for (const [i, price] of plan.prices.entries()) {
				const where = `${path} plans.${plan.id}.prices.${i}`;
				cited(where, price.evidence);
				const amounts = Object.values(price.amounts);
				if (amounts.some((a) => a !== null) && !price.evidence) errors.push(`${where}: a known price needs evidence`);
				if (amounts.includes(null) && !price.note) errors.push(`${where}: an unknown price needs a note`);
			}
		}
		for (const group of f.groups) {
			for (const feature of group.features) {
				const where = `${path} ${group.id}.${feature.id}`;
				hasIcon(where, feature.icon);
				for (const [at, answer] of [[where, feature], [`${where}.us`, feature.us]] as [string, Json][]) {
					if (!answer) continue;
					cited(at, answer.evidence);
					for (const plan of plans) if (!(plan in answer.values)) errors.push(`${at}: no value for the plan "${plan}"`);
					for (const plan of Object.keys(answer.values)) if (!plans.includes(plan)) errors.push(`${at}: there's no plan called "${plan}"`);
					const values = Object.values(answer.values);
					if (values.some((v) => v !== null) && !answer.evidence) errors.push(`${at}: a known value needs evidence`);
					if (values.includes(null) && !answer.note) errors.push(`${at}: an unknown value needs a note`);
				}
			}
		}
	}
}

if (import.meta.main) {
	const files = await loadCatalogue();
	const { errors, warnings } = validate(files);
	for (const w of warnings) console.log(`note   ${w}`);
	for (const e of errors) console.error(`ERROR  ${e}`);
	// --unknown lists what's still unknown, most common first.
	if (process.argv.includes("--unknown")) {
		const found = [...unknowns(files)].sort((a, b) => b[1].length - a[1].length || a[0].localeCompare(b[0]));
		for (const [key, places] of found) console.log(`unknown  ${key} (${places.length}): ${places.join(", ")}`);
		console.log(`${found.reduce((total, [, places]) => total + places.length, 0)} unknown values in ${found.length} properties`);
	}
	const count = (kind: string) => Object.values(files).filter((f) => f.kind === kind).length;
	console.log(`${count("device")} devices, ${count("part")} parts, ${count("system")} operating systems, ${count("event")} events, ${count("confirmedEvent")} confirmed events, ${count("upcomingEvent")} upcoming events, ${count("betaTimeline")} beta timelines, ${Object.values(files).filter((f) => f.kind === "glossary").reduce((total, f) => total + f.terms.length, 0)} glossary terms, ${errors.length} errors`);
	process.exit(errors.length ? 1 : 0);
}
