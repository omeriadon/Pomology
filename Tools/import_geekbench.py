"""Imports Geekbench 6 CPU benchmark scores into Pomology's iPhone, iPad and Mac files.

Geekbench's browser sits behind a Cloudflare challenge, so save these two JSON files
from a browser into .cache/geekbench/ first:
	- https://browser.geekbench.com/ios-benchmarks.json  -> .cache/geekbench/ios.json
	- https://browser.geekbench.com/mac-benchmarks.json  -> .cache/geekbench/mac.json

Usage: python3 Tools/import_geekbench.py [--dry-run]
"""
import argparse
import datetime
import hashlib
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE_GB = ROOT / ".cache" / "geekbench"
CACHE_PAGES = ROOT / ".cache" / "pages"
DEVICES = ROOT / "Pomology" / "Data" / "Devices"

IOS_URL = "https://browser.geekbench.com/ios-benchmarks.json"
MAC_URL = "https://browser.geekbench.com/mac-benchmarks.json"

# Explicit mappings for iPads whose Geekbench name differs or has multiple CPU variants.
# Format: device_id -> (primary_gb_id, [(label, extra_gb_id), ...])
IPAD_OVERRIDES = {
	"ipad-a16": (115, []),
	"ipad-air-11-inch-m3": (113, []),
	"ipad-air-13-inch-m3": (114, []),
	"ipad-mini-5": (59, []),
	"ipad-mini-a17-pro": (112, []),
	"ipad-mini-a20-pro": (124, [("6-core CPU (512GB)", 125)]),
	"ipad-pro-11-inch": (57, []),
	"ipad-pro-11-inch-3rd-generation": (76, []),
	"ipad-pro-11-inch-4th-generation": (90, []),
	"ipad-pro-11-inch-m4": (96, [("10-core CPU (1TB and 2TB)", 99)]),
	"ipad-pro-12-9-inch-3rd-generation": (58, []),
	"ipad-pro-12-9-inch-5th-generation": (77, []),
	"ipad-pro-12-9-inch-6th-generation": (91, []),
	"ipad-pro-13-inch-m4": (100, [("10-core CPU (1TB and 2TB)", 101)]),
}

# Explicit mappings for Macs (by Geekbench entry id) so each model, size and CPU config matches cleanly.
# Format: device_id -> (primary_gb_id, primary_label_or_None, [(label, extra_gb_id), ...])
MAC_OVERRIDES = {
	"imac-24-inch-m4-four-ports": (515, None, []),
	"imac-24-inch-m6-four-ports": (563, None, []),
	"mac-mini-m4": (516, None, []),
	"mac-mini-m6": (549, None, []),
	"mac-studio-m4-max": (530, "14-core CPU", [("16-core CPU", 531)]),
	"mac-studio-m5-max": (550, None, []),
	"macbook-air-13-inch-2020": (464, "1.1GHz dual-core Intel Core i3", [("1.1GHz quad-core Intel Core i5", 462), ("1.2GHz quad-core Intel Core i7", 463)]),
	"macbook-air-13-inch-m1": (496, None, []),
	"macbook-air-13-inch-m2": (485, None, []),
	"macbook-air-13-inch-m4": (532, None, []),
	"macbook-air-13-inch-m5": (545, None, []),
	"macbook-neo": (536, None, []),
	"macbook-pro-13-inch-2018-four-ports": (432, "2.3GHz quad-core Intel Core i5", [("2.7GHz quad-core Intel Core i7", 433)]),
	"macbook-pro-13-inch-2019-four-ports": (451, "2.4GHz quad-core Intel Core i5", [("2.8GHz quad-core Intel Core i7", 452)]),
	"macbook-pro-13-inch-2019-two-ports": (448, "1.4GHz quad-core Intel Core i5", [("1.7GHz quad-core Intel Core i7", 449)]),
	"macbook-pro-13-inch-2020-four-ports": (466, "2.0GHz quad-core Intel Core i5", [("2.3GHz quad-core Intel Core i7", 467)]),
	"macbook-pro-13-inch-2020-two-ports": (465, None, []),
	"macbook-pro-13-inch-m1": (473, None, []),
	"macbook-pro-13-inch-m2": (484, None, []),
	"macbook-pro-14-inch-m1-pro": (479, "8-core CPU", [("10-core CPU", 480)]),
	"macbook-pro-14-inch-m1-max": (481, None, []),
	"macbook-pro-14-inch-m2-pro": (493, "10-core CPU", [("12-core CPU", 492)]),
	"macbook-pro-14-inch-m3": (506, None, []),
	"macbook-pro-14-inch-m3-pro": (507, "11-core CPU", [("12-core CPU", 508)]),
	"macbook-pro-14-inch-m3-max": (510, "14-core CPU", [("16-core CPU", 509)]),
	"macbook-pro-14-inch-m4": (519, None, []),
	"macbook-pro-14-inch-m4-max": (522, "14-core CPU", [("16-core CPU", 523)]),
	"macbook-pro-14-inch-m5": (535, None, []),
	"macbook-pro-14-inch-m5-max": (540, None, []),
	"macbook-pro-14-inch-m6": (554, None, []),
	"macbook-pro-14-inch-proled-xdr-m5-pro": (560, "15-core CPU", [("18-core CPU", 561)]),
	"macbook-pro-14-inch-proled-xdr-m5-max": (557, None, []),
	"macbook-pro-16-inch-m1-pro": (477, None, []),
	"macbook-pro-16-inch-m1-max": (478, None, []),
	"macbook-pro-16-inch-m2-pro": (490, None, []),
	"macbook-pro-16-inch-m2-max": (491, None, []),
	"macbook-pro-16-inch-m3-pro": (511, None, []),
	"macbook-pro-16-inch-m3-max": (513, "14-core CPU", [("16-core CPU", 512)]),
	"macbook-pro-16-inch-m4-pro": (524, None, []),
	"macbook-pro-16-inch-m4-max": (525, "14-core CPU", [("16-core CPU", 526)]),
	"macbook-pro-16-inch-m5-pro": (541, None, []),
	"macbook-pro-16-inch-m5-max": (538, None, []),
	"macbook-pro-16-inch-proled-xdr-m5-pro": (559, None, []),
	"macbook-pro-16-inch-proled-xdr-m5-max": (555, None, []),
	"macbook-pro-14-inch-m4-pro": (520, "12-core CPU", [("14-core CPU", 521)]),
	"macbook-pro-14-inch-m5-pro": (543, "15-core CPU", [("18-core CPU", 542)]),
	"macbook-pro-15-inch-2018": (429, "2.2GHz six-core Intel Core i7", [("2.6GHz six-core Intel Core i7", 430), ("2.9GHz six-core Intel Core i9", 431)]),
	"macbook-pro-15-inch-2019": (445, "2.6GHz six-core Intel Core i7", [("2.3GHz eight-core Intel Core i9", 446), ("2.4GHz eight-core Intel Core i9", 447)]),
	"macbook-pro-16-inch-2019": (456, "2.6GHz six-core Intel Core i7", [("2.3GHz eight-core Intel Core i9", 455), ("2.4GHz eight-core Intel Core i9", 454)]),
}


def sync_quote_cache(src: Path, url: str) -> None:
	"""Copies a downloaded Geekbench JSON file into .cache/pages so check_quotes.py can verify quotes offline."""
	CACHE_PAGES.mkdir(parents=True, exist_ok=True)
	dest = CACHE_PAGES / hashlib.sha256(url.encode()).hexdigest()
	shutil.copyfile(src, dest)


def make_quote(entry: dict) -> str:
	"""Builds an exact substring from the Geekbench JSON entry for evidence verification."""
	return (
		f'"name": "{entry["name"]}", '
		f'"description": "{entry["description"]}", '
		f'"samples": {entry["samples"]}, '
		f'"score": {entry["score"]}, '
		f'"multicore_score": {entry["multicore_score"]}'
	)


def format_note(primary_label: str | None, extras: list[tuple[str, dict]], field: str) -> str | None:
	if not extras:
		return None
	parts = []
	if primary_label:
		parts.append(f"For {primary_label}.")
	for label, entry in extras:
		parts.append(f"{label}: {entry[field]}.")
	return " ".join(parts)


def insert_after(d: dict, after_key: str, new_items: list[tuple[str, dict]]) -> dict:
	"""Inserts or replaces keys in a dict, placing new keys right after after_key if present."""
	new_keys = {k for k, _ in new_items}
	out = {}
	inserted = False
	for k, v in d.items():
		if k in new_keys:
			continue
		out[k] = v
		if k == after_key:
			for nk, nv in new_items:
				out[nk] = nv
			inserted = True
	if not inserted:
		for nk, nv in new_items:
			out[nk] = nv
	return out


def build_specs(primary: dict | None, primary_label: str | None, extras: list[tuple[str, dict]], chart_name: str) -> tuple[dict, dict, bool]:
	if primary is None:
		note = f"Not listed on the Geekbench 6 {chart_name} benchmark chart."
		return {"value": None, "note": note}, {"value": None, "note": note}, False

	evidence = [{"source": "geekbench", "quote": make_quote(primary)}]
	for _, extra in extras:
		evidence.append({"source": "geekbench", "quote": make_quote(extra)})

	sc: dict = {"value": primary["score"]}
	mc: dict = {"value": primary["multicore_score"]}

	sc_note = format_note(primary_label, extras, "score")
	mc_note = format_note(primary_label, extras, "multicore_score")
	if sc_note:
		sc["note"] = sc_note
	if mc_note:
		mc["note"] = mc_note

	sc["evidence"] = evidence
	mc["evidence"] = evidence
	return sc, mc, True


def main() -> None:
	parser = argparse.ArgumentParser()
	parser.add_argument("--dry-run", action="store_true")
	args = parser.parse_args()

	ios_path = CACHE_GB / "ios.json"
	mac_path = CACHE_GB / "mac.json"
	if not ios_path.exists() or not mac_path.exists():
		raise SystemExit(f"Expected {ios_path} and {mac_path}. Save them from Geekbench 6 first.")

	if not args.dry_run:
		sync_quote_cache(ios_path, IOS_URL)
		sync_quote_cache(mac_path, MAC_URL)

	ios_entries = json.loads(ios_path.read_text(encoding="utf-8"))["devices"]
	mac_entries = json.loads(mac_path.read_text(encoding="utf-8"))["devices"]

	ios_by_id = {e["id"]: e for e in ios_entries}
	ios_by_name = {}
	for e in ios_entries:
		ios_by_name.setdefault(e["name"].lower(), []).append(e)
	mac_by_id = {e["id"]: e for e in mac_entries}

	today = datetime.date.today().isoformat()
	matched = 0
	unmatched = []

	for folder, chart_name, url, title in [
		("iPhone", "iOS", IOS_URL, "iOS Benchmarks — Geekbench 6"),
		("iPad", "iOS", IOS_URL, "iOS Benchmarks — Geekbench 6"),
		("Mac", "Mac", MAC_URL, "Mac Benchmarks — Geekbench 6"),
	]:
		for path in sorted((DEVICES / folder).glob("*.json")):
			record = json.loads(path.read_text(encoding="utf-8"))
			dev_id = record["id"]

			primary = None
			primary_label = None
			extras: list[tuple[str, dict]] = []

			if folder == "Mac":
				if dev_id in MAC_OVERRIDES:
					pid, primary_label, extra_specs = MAC_OVERRIDES[dev_id]
					primary = mac_by_id[pid]
					extras = [(lbl, mac_by_id[eid]) for lbl, eid in extra_specs]
			elif folder == "iPad" and dev_id in IPAD_OVERRIDES:
				pid, extra_specs = IPAD_OVERRIDES[dev_id]
				primary = ios_by_id[pid]
				if extra_specs:
					primary_label = "base CPU configuration"
				extras = [(lbl, ios_by_id[eid]) for lbl, eid in extra_specs]
			else:
				hits = ios_by_name.get(record["name"].lower(), [])
				if len(hits) == 1:
					primary = hits[0]
				elif len(hits) > 1:
					raise SystemExit(f"Ambiguous Geekbench match for {dev_id} ({record['name']}): {[h['id'] for h in hits]}")

			sc, mc, used_source = build_specs(primary, primary_label, extras, chart_name)
			if used_source:
				matched += 1
				record["sources"]["geekbench"] = {
					"title": title,
					"publisher": "Geekbench",
					"url": url,
					"checked": today,
				}
			else:
				unmatched.append(dev_id)
				record["sources"].pop("geekbench", None)

			record["specs"] = insert_after(
				record["specs"],
				"appleIntelligence",
				[("geekbenchSingleCore", sc), ("geekbenchMultiCore", mc)],
			)

			if not args.dry_run:
				path.write_text(json.dumps(record, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")

	print(f"Imported Geekbench 6 CPU scores: {matched} matched, {len(unmatched)} unknown ({', '.join(unmatched)})")


if __name__ == "__main__":
	main()
