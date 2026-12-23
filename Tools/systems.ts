// Checks the operating system files, and that every device's OS versions point at one of them.

type Json = any;

type OS = { platform: string; version: number; minor?: number };

/** "iOS 27.1" and "iPhone OS 3" are iOS 27 and iOS 3. Before macOS 11, the second number was the major one, so "macOS 10.14.6" is macOS 10.14. */
export function parseOS(text: string): OS | undefined {
	const match = /^(iOS|iPhone OS|iPadOS|macOS|watchOS|tvOS|visionOS) (\d+)((?:\.\d+)*)$/.exec(text);
	if (!match) return undefined;
	// iPhone OS 1 to 3 are iOS 1 to 3, so they use the same system file.
	const os: OS = { platform: match[1] === "iPhone OS" ? "iOS" : match[1], version: Number(match[2]) };
	if (os.platform === "macOS" && os.version === 10) {
		const minor = match[3].split(".")[1];
		if (minor === undefined) return undefined;
		os.minor = Number(minor);
	}
	return os;
}

/** How two versions of one line compare: macOS 10.15 comes before macOS 11. */
const rank = (os: OS) => os.version * 100 + (os.minor ?? 0);

/** The number a file is known by, such as 18 or 10.14. */
const number = (os: OS) => (os.minor === undefined ? `${os.version}` : `${os.version}.${os.minor}`);

/** iPads ran iOS until iPadOS 13 took over its numbering. */
const sameLine = (launch: OS, latest: OS) =>
	launch.platform === latest.platform || (launch.platform === "iOS" && latest.platform === "iPadOS" && launch.version < 13);

export function checkSystems(entries: [string, Json][], errors: string[]) {
	const systems = entries.filter(([, f]) => f.kind === "system");
	const found = new Set<string>();
	const years = new Map<string, string>();

	for (const [path, f] of systems) {
		const fail = (message: string) => errors.push(`${path}: ${message}`);
		const os: OS = { platform: f.platform, version: f.version, minor: f.minor };
		const id = `${f.platform.toLowerCase()}-${number(os).replace(".", "-")}`;
		if (f.id !== id) fail(`the id should be "${id}"`);
		if ((f.platform === "macOS" && f.version === 10) !== (f.minor !== undefined)) fail('only macOS 10 has a "minor" version');
		found.add(`${f.platform} ${number(os)}`);

		for (const key of ["name", "introduced", "released"]) {
			for (const e of f[key]?.evidence ?? []) {
				if (!f.sources[e.source]) errors.push(`${path} ${key}: no source called "${e.source}"`);
			}
		}

		const [introduced, released] = [f.introduced.value, f.released.value];
		for (const date of [introduced, released]) {
			if (date && (Number.isNaN(Date.parse(date)) || !new Date(date).toISOString().startsWith(date))) fail(`${date} isn't a real date`);
		}
		if (released && released < introduced) fail("released before it was introduced");

		// Equivalents are the OSs introduced in the same year, so a platform can only have one a year.
		const key = `${f.platform} ${introduced.slice(0, 4)}`;
		if (years.has(key)) fail(`${f.platform} already has "${years.get(key)}" introduced in ${introduced.slice(0, 4)}`);
		years.set(key, f.id);
	}

	for (const [path, f] of entries) {
		if (f.kind !== "device") continue;
		const versions = ["launchOS", "latestOS"].map((key) => {
			const value = f.specs[key]?.value;
			if (typeof value !== "string") return undefined;
			const os = parseOS(value);
			if (!os) errors.push(`${path} specs.${key}: "${value}" isn't an OS version, such as "iOS 27"`);
			else if (!found.has(`${os.platform} ${number(os)}`)) errors.push(`${path} specs.${key}: there's no file in Data/Systems for ${os.platform} ${number(os)}`);
			return os;
		});
		const [launch, latest] = versions;
		if (launch && latest) {
			if (!sameLine(launch, latest)) errors.push(`${path}: launchOS is ${launch.platform}, but latestOS is ${latest.platform}`);
			else if (rank(launch) > rank(latest)) errors.push(`${path}: launched with ${launch.platform} ${launch.version}, which is after its latestOS`);
		}
	}
}
