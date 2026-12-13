// Checks every catalogue file: first its shape (JSON Schema), then whether it makes sense.
// Run with: cd Tools && bun install && bun run validate
import Ajv2020 from "ajv/dist/2020";
import { Glob } from "bun";
import { basename, join } from "node:path";

const root = join(import.meta.dir, "..");

type Json = any;
export type Files = Record<string, Json>;

export async function loadCatalogue(): Promise<Files> {
	const files: Files = {};
	for await (const path of new Glob("Pomology/Data/**/*.json").scan(root)) {
		files[path] = await Bun.file(join(root, path)).json();
	}
	return files;
}

const ajv = new Ajv2020({ allErrors: true, strict: false });
for (const name of ["common", "properties", "device", "part"]) {
	ajv.addSchema(await Bun.file(join(root, `Schemas/${name}.schema.json`)).json());
}

export function validate(files: Files): { errors: string[]; warnings: string[] } {
	const errors: string[] = [];
	const warnings: string[] = [];

	// A file with the wrong shape is reported, then left out of the deeper checks below.
	const entries: [string, Json][] = [];
	for (const [path, file] of Object.entries(files)) {
		const check = ["properties", "device", "part"].includes(file.kind) && ajv.getSchema(`${file.kind}.schema.json`);
		if (!check) {
			errors.push(`${path}: unknown kind "${file.kind}"`);
		} else if (!check(file)) {
			for (const e of check.errors ?? []) errors.push(`${path}${e.instancePath}: ${e.message}`);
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
		if (f.kind === "properties") continue;
		if (byID.has(f.id)) errors.push(`${path}: id "${f.id}" is already used`);
		if (basename(path, ".json") !== f.id) errors.push(`${path}: file name must match id "${f.id}"`);
		byID.set(f.id, f);
	}

	for (const [path, f] of entries) {
		if (f.kind === "properties") continue;

		const checkEvidence = (where: string, evidence: Json[]) => {
			for (const e of evidence) {
				if (!f.sources[e.source]) errors.push(`${where}: no source called "${e.source}"`);
			}
		};

		// Parts have no category. On devices, a property without "categories" applies to every category.
		// Macs also have a form factor, which "formFactors" can narrow a property to.
		const formFactor = f.category === "mac" ? macFormFactors[f.line] : undefined;
		const doesNotApply = (property: Json) => {
			if (f.category && property.categories && !property.categories.includes(f.category)) return `only for ${property.categories.join(", ")}, not ${f.category}`;
			if (formFactor && property.formFactors && !property.formFactors.includes(formFactor)) return `only for ${property.formFactors.join(", ")} Macs, not ${formFactor}`;
		};

		const checkSpecs = (where: string, specs: Json, scope: string, needsAll: boolean) => {
			for (const [key, spec] of Object.entries<Json>(specs)) {
				const at = `${where}.${key}`;
				const property = properties.get(key);
				if (!property) {
					errors.push(`${at}: not in properties.json`);
					continue;
				}
				if (property.scope !== scope) errors.push(`${at}: belongs on a ${property.scope}, not a ${scope}`);
				const reason = doesNotApply(property);
				if (reason) errors.push(`${at}: ${reason}`);
				if (spec.value === null) continue;
				checkEvidence(at, spec.evidence);
				const problem = typeProblem(property, spec.value);
				if (problem) errors.push(`${at}: ${problem}`);
				else if (property.type === "link" || property.type === "links") {
					for (const id of [spec.value].flat()) {
						if (id === "none") continue;
						const target = byID.get(id);
						if (!target || target.kind !== "part") errors.push(`${at}: no part called "${id}"`);
						else if (!linkFits(target.type, property.linksTo)) errors.push(`${at}: "${id}" is a ${target.type}, not a ${property.linksTo}`);
						else if (key === "chip" && f.category === "mac") {
							if (spec.variant) errors.push(`${at}: Macs name the chip version in configurations, not here`);
						} else if (target.variants && !target.variants.some((v: Json) => v.id === spec.variant)) {
							errors.push(`${at}: "${id}" has several versions, so "variant" must name one of them`);
						} else if (!target.variants && spec.variant) errors.push(`${at}: "${id}" has no variants`);
					}
				}
			}
			if (!needsAll) return;
			for (const p of properties.values()) {
				if (p.scope === scope && !p.optional && !doesNotApply(p) && !(p.key in specs)) {
					errors.push(`${where}: "${p.key}" is missing. Use null with a note if it's unknown`);
				}
			}
		};

		if (f.predecessor && !byID.has(f.predecessor)) warnings.push(`${path}: predecessor "${f.predecessor}" isn't in the catalogue yet`);
		for (const [id, s] of Object.entries<Json>(f.sources)) {
			const host = new URL(s.url).hostname;
			const isApple = host === "apple.com" || host.endsWith(".apple.com");
			if (isApple !== (s.publisher === "Apple")) errors.push(`${path}: source "${id}" has the wrong publisher for ${host}`);
		}

		if (f.kind === "part") {
			const scope = ["chip", "pencil", "keyboard", "band"].includes(f.type) ? f.type : "part";
			checkSpecs(`${path} specs`, f.specs, scope, false);
			for (const v of f.variants ?? []) checkSpecs(`${path} ${v.id}`, v.specs, scope, false);
			// Not an error, so Pencils, keyboards and bands can be added before every feature is known.
			if (["pencil", "keyboard", "band"].includes(f.type)) {
				const missing = [...properties.values()].filter((p) => p.scope === f.type && !(p.key in f.specs)).map((p) => p.key);
				if (missing.length) warnings.push(`${path}: no value yet for ${missing.join(", ")}`);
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
		for (const finish of f.finishes) checkEvidence(`${path} finish ${finish.id}`, finish.evidence);
		for (const list of [f.screens, f.cameras, f.configurations ?? [], f.cases ?? [], f.finishes]) {
			if (new Set(list.map((i: Json) => i.id)).size !== list.length) errors.push(`${path}: repeated id in a list`);
		}
		checkSense(path, f, errors);
		checkIPadAccessories(path, f, byID, errors);
		checkMac(path, f, byID, errors);
		checkWatch(path, f, byID, errors);
	}
	return { errors, warnings };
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
	const pencils = linked("pencils").filter(Boolean);
	if (f.specs.pencilHover?.value === true && pencils.length && pencils.every((p: Json) => p.specs.hover?.value === false)) {
		fail("supports hover, but none of its Apple Pencils can hover");
	}
}

/** Each Mac line has one form factor. */
const macFormFactors: Record<string, string> = {
	"macbook-air": "Laptop",
	"macbook-pro": "Laptop",
	imac: "All-in-One",
	"mac-mini": "Desktop",
	"mac-studio": "Desktop",
	"mac-pro": "Desktop",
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
			const smallest = Math.min(...(value(standard) ?? []));
			for (const size of value(toOrder) ?? []) {
				if (size <= smallest || value(standard)?.includes(size)) fail(`configuration ${c.id}: ${size} in ${toOrder} must be larger than the smallest ${standard} and not one of them`);
			}
		}
	}
	const prices = f.configurations.map((c: Json) => c.specs.startingPrice?.value?.AUD);
	const launch = f.specs.launchPrice?.value?.AUD;
	if (launch && prices.every(Boolean) && launch !== Math.min(...prices)) fail(`launchPrice is A$${launch}, but the cheapest configuration starts at A$${Math.min(...prices)}`);

	if (f.specs.hdmi?.value === true && !f.specs.hdmiMax) fail('has an HDMI port, so "hdmiMax" is needed');
	if (f.specs.hdmi?.value === false && f.specs.hdmiMax) fail('has no HDMI port, so leave out "hdmiMax"');
}

/** Each Apple Watch size comes in several cases. Its device-wide weight and price are the lightest and cheapest of them, and its bands have to fit. */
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

	if (value("depthGauge") !== true && f.specs.depthGaugeRange?.value) fail("has a depth gauge range but no depth gauge");

	const linked = (key: string) => [value(key) ?? []].flat().filter((id: string) => id !== "none").map((id: string) => byID.get(id));
	if (linked("accessories").some((part: Json) => part?.type === "band")) fail("list bands under bands, not accessories");
	const size = value("caseSize");
	for (const band of linked("bands").filter(Boolean)) {
		const fits = band.specs.bandCaseSizes?.value;
		if (size && Array.isArray(fits) && !fits.includes(size)) fail(`${band.name} fits ${fits.join(", ")} mm cases, not ${size} mm`);
	}
}

const watchWeights = [15, 100];

function typeProblem(p: Json, value: Json): string | undefined {
	const isNumber = (v: Json) => typeof v === "number" && v > 0;
	const isText = (v: Json) => typeof v === "string" && v.trim().length > 0;
	const isList = (check: (v: Json) => boolean) => Array.isArray(value) && value.every(check);
	const ok: Record<string, () => boolean> = {
		number: () => isNumber(value) || (p.allowNone === true && value === 0),
		numbers: () => isList(isNumber) && (value.length > 0 || p.allowNone === true),
		boolean: () => typeof value === "boolean",
		text: () => isText(value),
		texts: () => isList(isText) && value.length > 0,
		choice: () => p.options.includes(value),
		choices: () => isList((v) => p.options.includes(v)),
		date: () => isText(value) && /^\d{4}-\d{2}-\d{2}$/.test(value) && new Date(value).toISOString().startsWith(value),
		money: () => value && typeof value === "object" && !Array.isArray(value) && Object.keys(value).length > 0 && Object.entries(value).every(([k, v]) => /^[A-Z]{3}$/.test(k) && isNumber(v)),
		resolution: () => isList(isNumber) && value.length === 2 && value[0] >= value[1],
		link: () => isText(value),
		links: () => isList(isText),
	};
	let fits = false;
	try {
		fits = ok[p.type]();
	} catch {}
	if (fits) return;
	return `${JSON.stringify(value)} isn't a valid ${p.type}${p.options ? ` (${p.options.join(", ")})` : ""}`;
}

/** Catches values that have the right type but can't be right. */
function checkSense(path: string, f: Json, errors: string[]) {
	const value = (key: string) => f.specs[key]?.value ?? undefined;
	const fail = (message: string) => errors.push(`${path}: ${message}`);

	if (value("announced") > value("released")) fail("released before it was announced");
	if (value("released") > value("discontinued")) fail("discontinued before it was released");
	// Macs start with the first Apple silicon Macs. iPhones and iPads start in 2022.
	const earliest = f.category === "mac" ? "2020-11-01" : "2022-01-01";
	if (value("released") < earliest) fail(`released before ${earliest}, which is out of scope`);
	const weights: Record<string, number[]> = { iphone: [100, 400], ipad: [250, 800], mac: [500, 20000], watch: watchWeights };
	const [lightest, heaviest] = weights[f.category];
	for (const key of ["weight", "weightCellular"]) {
		if (value(key) < lightest || value(key) > heaviest) fail(`a ${key} of ${value(key)} g isn't believable`);
	}

	const rear = f.cameras.filter((c: Json) => c.specs.cameraPosition.value === "Rear").length;
	if (rear === 0 && !["mac", "watch"].includes(f.category)) fail("no rear camera");
	if (f.category === "iphone" && ["pro", "pro-max"].includes(f.line) && rear < 3) fail("a Pro iPhone should have three rear cameras");

	for (const { id, specs } of f.screens) {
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

if (import.meta.main) {
	const files = await loadCatalogue();
	const { errors, warnings } = validate(files);
	for (const w of warnings) console.log(`note   ${w}`);
	for (const e of errors) console.error(`ERROR  ${e}`);
	const count = (kind: string) => Object.values(files).filter((f) => f.kind === kind).length;
	console.log(`${count("device")} devices, ${count("part")} parts, ${errors.length} errors`);
	process.exit(errors.length ? 1 : 0);
}
