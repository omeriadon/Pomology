// Checks the operating system files, and that every device's OS versions point at one of them.

type Json = any;

/** "iOS 27.1" is iOS 27. */
export function parseOS(text: string): { platform: string; version: number } | undefined {
	const match = /^(iOS|iPadOS|macOS|watchOS) (\d+)(\.\d+)*$/.exec(text);
	return match ? { platform: match[1], version: Number(match[2]) } : undefined;
}

export function checkSystems(entries: [string, Json][], errors: string[]) {
	const systems = entries.filter(([, f]) => f.kind === "system");
	const found = new Set<string>();
	const years = new Map<string, string>();

	for (const [path, f] of systems) {
		const fail = (message: string) => errors.push(`${path}: ${message}`);
		const id = `${f.platform.toLowerCase()}-${f.version}`;
		if (f.id !== id) fail(`the id should be "${id}"`);
		found.add(`${f.platform} ${f.version}`);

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
			else if (!found.has(`${os.platform} ${os.version}`)) errors.push(`${path} specs.${key}: there's no file in Data/Systems for ${os.platform} ${os.version}`);
			return os;
		});
		const [launch, latest] = versions;
		if (launch && latest) {
			if (launch.platform !== latest.platform) errors.push(`${path}: launchOS is ${launch.platform}, but latestOS is ${latest.platform}`);
			else if (launch.version > latest.version) errors.push(`${path}: launched with ${launch.platform} ${launch.version}, which is after its latestOS`);
		}
	}
}
