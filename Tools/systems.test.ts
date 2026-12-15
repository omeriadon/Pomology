import { expect, test } from "bun:test";
import { parseOS } from "./systems";
import { loadCatalogue, validate } from "./validate";

const phone = "Pomology/Data/Devices/iPhone/iphone-17-pro.json";
const system = (id: string) => `Pomology/Data/Systems/${id}.json`;
const original = await loadCatalogue();

function errorsAfter(change: (files: any) => void) {
	const files = structuredClone(original);
	change(files);
	return validate(files).errors.join("\n");
}

test("a point release counts as its major version", () => {
	expect(parseOS("iOS 27.1")).toEqual({ platform: "iOS", version: 27 });
	expect(parseOS("iOS twenty")).toBeUndefined();
});

test("macOS 10 counts by its second number", () => {
	expect(parseOS("macOS 10.14.6")).toEqual({ platform: "macOS", version: 10, minor: 14 });
	expect(parseOS("macOS 10")).toBeUndefined();
});

test("an iPad can launch with iOS and update to iPadOS", () => {
	const ipad = "Pomology/Data/Devices/iPad/ipad-mini-4.json";
	expect(errorsAfter((f) => (f[ipad].specs.launchOS.value = "iOS 9"))).not.toContain(ipad);
	expect(errorsAfter((f) => (f[ipad].specs.launchOS.value = "iOS 13"))).toContain("but latestOS is iPadOS");
});

const mistakes: [string, (files: any) => void, string][] = [
	["a launch OS with no file", (f) => (f[phone].specs.launchOS.value = "iOS 25"), "no file in Data/Systems for iOS 25"],
	["a latest OS with no file", (f) => (f[phone].specs.latestOS.value = "iOS 28"), "no file in Data/Systems for iOS 28"],
	["an OS that can't be read", (f) => (f[phone].specs.launchOS.value = "iOS Tahoe"), "isn't an OS version"],
	["a launch after the latest OS", (f) => (f[phone].specs.latestOS.value = "iOS 18"), "which is after its latestOS"],
	["launch and latest on different platforms", (f) => (f[phone].specs.latestOS.value = "iPadOS 27"), "but latestOS is iPadOS"],
	[
		"two OSs for a platform in one year",
		(f) => (f[system("ios-18")].introduced.value = "2025-06-10"),
		'already has "ios-18" introduced in 2025',
	],
	["a minor version outside macOS 10", (f) => (f[system("ios-18")].minor = 1), 'only macOS 10 has a "minor" version'],
	["an id that doesn't match", (f) => (f[system("ios-18")].version = 19), 'the id should be "ios-19"'],
	["an unknown introduction date", (f) => (f[system("ios-18")].introduced = { value: null, note: "Test." }), "introduced"],
	["a release before the introduction", (f) => (f[system("ios-18")].released.value = "2024-01-01"), "released before it was introduced"],
	["a date without evidence", (f) => delete f[system("ios-18")].introduced.evidence, "evidence"],
	["a source that isn't listed", (f) => (f[system("ios-18")].released.evidence[0].source = "nope"), 'no source called "nope"'],
	["an icon that isn't Apple's", (f) => (f[system("ios-18")].icon.value = "https://example.com/a.png"), "pattern"],
	["a missing icon without a note", (f) => (f[system("ios-18")].icon = { value: null }), "note"],
];

for (const [name, change, message] of mistakes) {
	test(`catches ${name}`, () => expect(errorsAfter(change)).toContain(message));
}
