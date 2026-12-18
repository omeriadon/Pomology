import { expect, test } from "bun:test";

const cpi = await Bun.file(`${import.meta.dir}/../Pomology/Reference/cpi-au.json`).json();

const months = (values: Record<string, number>) => Object.keys(values).map((key) => {
	const [year, month] = key.split("-").map(Number);
	return year * 12 + month - 1;
});

test("the CPI file says where it came from and when it was checked", () => {
	for (const url of [cpi.source, cpi.quarterly.source, cpi.monthly.source, cpi.conversion.source]) {
		expect(url).toStartWith("https://www.abs.gov.au/");
	}
	expect(cpi.checked).toMatch(/^\d{4}-\d{2}-\d{2}$/);
	expect(cpi.conversion.factor).toBeGreaterThan(0);
});

test("quarterly values are consecutive quarters of positive numbers", () => {
	const keys = months(cpi.quarterly.values);
	keys.forEach((month, index) => {
		if (index > 0) expect(month - keys[index - 1]).toBe(3);
		expect(month % 3).toBe(2);
	});
	for (const value of Object.values<number>(cpi.quarterly.values)) expect(value).toBeGreaterThan(0);
});

test("monthly values are consecutive months of positive numbers", () => {
	const keys = months(cpi.monthly.values);
	keys.forEach((month, index) => {
		if (index > 0) expect(month - keys[index - 1]).toBe(1);
	});
	for (const value of Object.values<number>(cpi.monthly.values)) expect(value).toBeGreaterThan(0);
});
