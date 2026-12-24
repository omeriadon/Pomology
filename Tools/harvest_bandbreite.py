#!/usr/bin/env python3
"""Harvest Bandbreite item pages into the existing band catalogue.

Usage:
	python3 Tools/harvest_bandbreite.py --catalog [--refresh]
	python3 Tools/harvest_bandbreite.py URL [URL ...] --output path.json

The catalogue mode reads Bandbreite's public item index to find canonical routes,
then parses each item's page. It stores image URLs only; it does not download or
republish gallery images. Parsed pages are cached locally so interrupted runs resume.
"""
from __future__ import annotations

import argparse
import hashlib
import html
import json
import re
import sys
import time
import unicodedata
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen


BASE = "https://bands.bandbreite.watch"
USER_AGENT = "Pomology Bandbreite collector"
REACTIVE = {"ShallowReactive", "Reactive", "Ref", "ComputedRef"}
MODEL_KEYS = re.compile(r"^mpn_(\d+)(?:_(\d{4}))?$")
FAMILY_STOP_WORDS = {
	"apple", "watch", "hermes", "hermès", "nike", "band", "loop", "tour",
	"single", "double", "the", "and", "classic", "modern", "sport", "leather",
	"bracelet", "buckle", "solo", "edition", "woven", "nylon", "link",
}
NAME_ALIASES = {
	"bluepaon": "bleupaon",
	"bleuindigo": "blueindigo",
	"khaki": "kaki",
}


def clean(value: str) -> str:
	value = re.sub(r"<br\s*/?>", " ", value, flags=re.I)
	value = re.sub(r"<[^>]+>", "", value)
	return re.sub(r"\s+", " ", html.unescape(value)).strip()


def slug(value: str) -> str:
	value = unicodedata.normalize("NFKD", value).encode("ascii", "ignore").decode().lower()
	# The chart's text is in Australian spelling once import_band_prices.py has run, and the site's never is.
	return re.sub(r"[^a-z0-9]+", "", value).replace("grey", "gray").replace("colour", "color")


def fetch(url: str) -> str:
	request = Request(url, headers={"User-Agent": USER_AGENT})
	for attempt in range(3):
		try:
			with urlopen(request, timeout=45) as response:
				if response.status != 200:
					raise RuntimeError(f"HTTP {response.status}")
				return response.read().decode("utf-8")
		except HTTPError as error:
			if error.code in {429, 502, 503, 504} and attempt < 2:
				time.sleep(attempt + 1)
				continue
			raise RuntimeError(f"could not fetch {url}: {error}") from error
		except (URLError, TimeoutError, UnicodeDecodeError) as error:
			raise RuntimeError(f"could not fetch {url}: {error}") from error
	raise RuntimeError(f"could not fetch {url}: transient server errors after three attempts")


def required(pattern: str, page: str, label: str, flags: int = re.S) -> str:
	match = re.search(pattern, page, flags)
	if not match:
		raise ValueError(f"missing {label}")
	return clean(match.group(1))


def field(page: str, label: str) -> str | None:
	pattern = rf"<h4[^>]*>{re.escape(label)}</h4>.*?<p[^>]*>(.*?)</p>"
	match = re.search(pattern, page, re.S | re.I)
	return clean(match.group(1)) if match else None


def parse_page(url: str, page: str) -> dict:
	name = required(r"<h1[^>]*>(.*?)</h1>", page, "band name")
	family = required(r"<h2[^>]*>(.*?)</h2>", page, "family")
	introduced_match = re.search(r"Introduced</h4>.*?<p[^>]*>([^<]+)</p>", page, re.S)
	introduced = clean(introduced_match.group(1)) if introduced_match else None
	gallery_pairs = []
	for tag in re.findall(r"<img\b[^>]*>", page, re.I):
		source = re.search(r'''\bsrc\s*=\s*["'](https://images\.bandbreite\.watch/bands-galleries/[^"']+)["']''', tag, re.I)
		if not source:
			continue
		alt = re.search(r'''\balt\s*=\s*["']([^"']*)["']''', tag, re.I)
		gallery_pairs.append((html.unescape(source.group(1)), clean(alt.group(1)) if alt else name))
	gallery_pairs = list(dict.fromkeys(gallery_pairs))
	gallery = [image for image, _ in gallery_pairs]
	gallery_alt = [clean(alt) for _, alt in gallery_pairs]

	sizes = sorted({int(value) for value in re.findall(r'class="band__size"[^>]*>(\d{2})mm<', page)}) or None
	models = {
		size: clean(number)
		for size, number in re.findall(r"Model Number \((\d+mm)\).*?band__mpnText[^>]*>([^<]+)", page, re.S)
	}
	description_match = re.search(r"<h4[^>]*>Description</h4>.*?<p[^>]*>(.*?)</p>", page, re.S | re.I)
	allowed = {
		"Color group", "Description", "Fit", "Introduced", "Link to this page",
		"Material", "Price", "Updated. And better than ever.",
	}
	allowed.update(f"Model Number ({size})" for size in models)
	additional_details: dict[str, str] = {}
	headings = list(re.finditer(r"<h4[^>]*>(.*?)</h4>", page, re.S))
	for index, heading in enumerate(headings):
		label = clean(heading.group(1))
		if label in allowed or label in models:
			continue
		end = headings[index + 1].start() if index + 1 < len(headings) else len(page)
		section = page[heading.end():end]
		paragraphs = [clean(text) for text in re.findall(r"<p[^>]*>(.*?)</p>", section, re.S)]
		value = "\n".join(text for text in paragraphs if text)
		if value:
			additional_details[label] = value

	return {
		"url": url,
		"name": name,
		"family": family,
		"gallery": gallery,
		"galleryAlt": gallery_alt,
		"caseSizes": sizes,
		"introduced": introduced,
		"colorGroup": field(page, "Color group"),
		"fit": field(page, "Fit"),
		"material": field(page, "Material"),
		"price": field(page, "Price"),
		"description": clean(description_match.group(1)) if description_match else None,
		"discontinued": bool(re.search(r'<p[^>]*>This band has been discontinued</p>', page, re.I)),
		"modelNumbers": models,
		"additionalDetails": additional_details,
	}


def harvest(url: str) -> dict:
	if not url.startswith(f"{BASE}/"):
		raise ValueError(f"URL must be an item page on {BASE}")
	return parse_page(url, fetch(url))


def decode_nuxt_page(page: str) -> dict:
	match = re.search(r'<script[^>]*id="__NUXT_DATA__"[^>]*>(.*?)</script>', page, re.S)
	if not match:
		raise ValueError("Bandbreite homepage has no Nuxt catalogue payload")
	values = json.loads(match.group(1))
	resolved: dict[int, object] = {}

	def dereference(index: int) -> object:
		if index in resolved:
			return resolved[index]
		value = values[index]
		if isinstance(value, dict):
			result: dict[str, object] = {}
			resolved[index] = result
			result.update({key: dereference(reference) for key, reference in value.items()})
			return result
		if isinstance(value, list):
			if value and value[0] in REACTIVE and len(value) == 2:
				resolved[index] = None
				result = dereference(value[1])
				resolved[index] = result
				return result
			if value and value[0] == "Set":
				resolved[index] = []
				return []
			result_list: list[object] = []
			resolved[index] = result_list
			result_list.extend(dereference(reference) for reference in value)
			return result_list
		resolved[index] = value
		return value

	root = dereference(0)
	if not isinstance(root, dict):
		raise ValueError("Bandbreite catalogue payload has an unexpected root")
	return root


def catalogue_index() -> tuple[list[dict], dict[int, dict]]:
	root = decode_nuxt_page(fetch(f"{BASE}/"))
	try:
		pinia = root["pinia"]
		band_store = pinia["bands-store"]
		type_store = pinia["types-store"]
		bands = band_store["bands"]
		types = type_store["types"]
	except (KeyError, TypeError) as error:
		raise ValueError(f"Bandbreite catalogue structure changed near {error}") from error
	if not isinstance(bands, list) or not isinstance(types, list) or not bands or not types:
		raise ValueError("Bandbreite catalogue index is empty or malformed")
	type_by_id = {int(record["id"]): record for record in types if isinstance(record, dict) and "id" in record}
	if len(type_by_id) != len(types):
		raise ValueError("Bandbreite family routes are missing or duplicated")
	return bands, type_by_id


def model_numbers(record: dict) -> set[str]:
	values = []
	for key, value in record.items():
		if key.startswith("mpn_") and isinstance(value, str):
			values.extend(re.split(r"[/;,\s]+", value))
	for model in record.get("band_mpns", []):
		if isinstance(model, dict):
			values.append(str(model.get("mpn", "")))
	return {value.upper() for value in values if value and value.lower() not in {"multiple", "n/a", "bundled", "only", "bundled only", "—"}}


def band_matches(record: dict, family: dict, band: dict, part: dict) -> tuple[int, str]:
	"""Score a site item against a chart card. Return zero when evidence conflicts."""
	type_name = str(family.get("name", ""))
	maker = part["chart"]["maker"]
	is_hermes = bool(record.get("hermes")) or type_name.startswith("Hermès")
	is_nike = bool(record.get("nike")) or type_name.startswith("Nike")
	if maker == "hermes" and not is_hermes:
		return 0, ""
	if maker == "nike" and not is_nike:
		return 0, ""
	if maker == "apple" and (is_hermes or is_nike):
		return 0, ""

	chart_models = {
		str(value).upper()
		for value in (band.get("models") or [])
		if str(value).lower() not in {"multiple", "n/a", "bundled", "only", "bundled only", "—"}
	}
	site_models = model_numbers(record)
	model_overlap = chart_models & site_models

	chart_name = slug(re.sub(r"^the\s+", "", band["name"], flags=re.I))
	site_name = slug(re.sub(r"^the\s+", "", str(record.get("color", "")), flags=re.I))
	name_score = 0
	edition_item = False
	if part["chart"]["name"].startswith("Sport Band, Classic Buckle"):
		site_slug = slug(str(record.get("slug", "")))
		known_styles = {"sportband", "classicbuckle", "modernbuckle", "linkbracelet"}
		explicit_styles = {style for style in known_styles if style in site_slug}
		for site_type in ("Sport Band", "Classic Buckle", "Modern Buckle", "Link Bracelet"):
			style_slug = slug(site_type)
			style_agrees = not explicit_styles or style_slug in explicit_styles
			if band["name"].endswith(site_type) and slug(band["name"][:-len(site_type)]) == site_name and type_name in {site_type, "Edition (2015)"} and style_agrees:
				name_score = 45
				edition_item = type_name == "Edition (2015)"
				break
	elif site_name in {chart_name, NAME_ALIASES.get(chart_name)}:
		name_score = 50
	elif site_name.startswith(chart_name) or chart_name.startswith(site_name):
		name_score = 35
	elif model_overlap:
		name_score = 40
	if not name_score:
		return 0, ""

	year_score = 0
	if band.get("year") is not None and record.get("first_release_year") == band["year"]:
		year_score = 20
	elif not model_overlap and band.get("year") is not None and record.get("first_release_year") is not None:
		return 0, ""
	season_score = 0
	if band.get("season") and record.get("first_release_season") == band["season"]:
		season_score = 10

	if maker in {"apple", "nike"}:
		family_name = part["chart"]["name"]
		if family_name.startswith("Sport Band, Classic Buckle"):
			family_score = 20 if type_name in {"Sport Band", "Classic Buckle", "Modern Buckle", "Link Bracelet", "Edition (2015)"} else 0
		elif type_name == family_name:
			family_score = 20
		elif family_name == "Titanium Milanese Loop" and str(family.get("picture_id", "")).endswith("-49"):
			family_score = 20
		elif not model_overlap:
			return 0, ""
		else:
			family_score = 0
	else:
		family_score = 0

	chart_text = f"{part['chart']['name']} {band.get('subtitle') or ''}".casefold()
	item_text = " ".join(str(record.get(key, "")) for key in ("slug", "description", "facts", "material")).casefold()
	style_score = 0
	if band.get("subtitle") and record.get("material"):
		subtitle_slug = slug(str(band["subtitle"]))
		material_slug = slug(str(record["material"]))
		if material_slug and material_slug in subtitle_slug:
			style_score += 30 if edition_item else 20
	for style in ("attelage", "hapi", "kilim", "medor", "médor", "torsade", "bridon", "twill jump", "casaque", "gourmette", "circuit h", "clou de selle", "h diagonal", "en mer", "grand h", "jumping", "rallye"):
		if style in chart_text and style in item_text:
			style_score += 12
	if "hapi" in chart_text and "attelage" in chart_text:
		if "hapi" in str(record.get("slug", "")).casefold() and str(record.get("slug", "")).casefold().endswith("-adt"):
			style_score += 24
		else:
			return 0, ""
	elif "attelage" in chart_text and not style_score:
		short = "adt" if "double tour" in chart_text else "ast" if "single tour" in chart_text else ""
		if short and re.search(rf"(?:^|[-_]){short}(?:$|[-_])", str(record.get("slug", "")), re.I):
			style_score += 12
	if "single tour" in chart_text and re.search(r"(?:^|[-_])st(?:$|[-_])", str(record.get("slug", "")), re.I):
		style_score += 8
	if "double tour" in chart_text and re.search(r"(?:^|[-_])dt(?:$|[-_])", str(record.get("slug", "")), re.I):
		style_score += 8
	if "single tour" in chart_text and re.search(r"(?:^|[-_])(?:adt|dt)(?:$|[-_])", str(record.get("slug", "")), re.I):
		return 0, ""
	if "double tour" in chart_text and re.search(r"(?:^|[-_])(?:ast|st)(?:$|[-_])", str(record.get("slug", "")), re.I):
		return 0, ""
	family_slug = slug(part["chart"]["name"])
	if family_slug in {"milaneseloop", "titaniummilaneseloop"}:
		is_ultra_route = str(family.get("picture_id", "")).endswith("-49")
		if is_ultra_route != (family_slug == "titaniummilaneseloop"):
			return 0, ""
		style_score += 12

	if chart_models and model_overlap:
		model_score = 100
	elif chart_models and site_models:
		model_score = -30
	else:
		model_score = 0
	return model_score + name_score + year_score + season_score + family_score + style_score, type_name


def match_catalogue(parts: list[tuple[Path, dict]], site_bands: list[dict], types: dict[int, dict]):
	matched = []
	unmatched = []
	ambiguous = []
	for path, part in parts:
		chart = part["chart"]
		for band in chart["bands"]:
			candidates = []
			for record in site_bands:
				try:
					family = types[int(record["type_id"])]
				except (KeyError, TypeError, ValueError):
					continue
				score, _ = band_matches(record, family, band, part)
				if score:
					candidates.append((score, record, family))
			candidates.sort(key=lambda item: (-item[0], str(item[1].get("slug", ""))))
			where = f"{path.name}/{band['name']} ({band.get('year')})"
			if not candidates:
				unmatched.append(where)
				continue
			best = candidates[0][0]
			winners = [item for item in candidates if item[0] == best]
			if len(winners) != 1:
				ambiguous.append(f"{where}: {[item[1].get('slug') for item in winners]}")
				continue
			_, record, family = winners[0]
			route = family.get("picture_id")
			item_slug = record.get("slug")
			if not route or not item_slug:
				unmatched.append(f"{where}: missing canonical route")
				continue
			url = f"{BASE}/{route}/{item_slug}"
			matched.append((path, part, band, url, record))
	return matched, unmatched, ambiguous


def cached_harvest(url: str, root: Path, refresh: bool) -> dict:
	cache = root / ".cache" / "bandbreite-pages"
	cache.mkdir(parents=True, exist_ok=True)
	path = cache / (hashlib.sha256(url.encode()).hexdigest() + ".json")
	if path.exists() and not refresh:
		return json.loads(path.read_text(encoding="utf-8"))
	result = harvest(url)
	path.write_text(json.dumps(result, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
	return result


def harvest_catalog(root: Path, refresh: bool) -> int:
	parts = []
	for path in sorted((root / "Assets/Data/Parts").rglob("*.json")):
		part = json.loads(path.read_text(encoding="utf-8"))
		if part.get("type") == "band" and part.get("chart"):
			parts.append((path, part))
	if not parts:
		print("ERROR: no charted band families found", file=sys.stderr)
		return 1

	try:
		site_bands, types = catalogue_index()
	except (RuntimeError, ValueError) as error:
		print(f"ERROR: {error}", file=sys.stderr)
		return 1
	matched, unmatched, ambiguous = match_catalogue(parts, site_bands, types)
	print(f"Bandbreite index: {len(site_bands)} bands across {len(types)} family routes", flush=True)
	print(f"Chart cards: {sum(len(part['chart']['bands']) for _, part in parts)}; route matches: {len(matched)}", flush=True)
	for error in ambiguous[:60]:
		print(f"No unique item page: {error}", flush=True)
	for item in unmatched[:60]:
		print(f"No item page in the site index: {item}", flush=True)

	results: dict[str, dict] = {}
	failures: list[str] = []
	with ThreadPoolExecutor(max_workers=8) as pool:
		futures = {pool.submit(cached_harvest, url, root, refresh): (url, path.name, band["name"]) for path, _, band, url, _ in matched}
		for index, future in enumerate(as_completed(futures), start=1):
			url, part_name, band_name = futures[future]
			try:
				results[url] = future.result()
			except (RuntimeError, ValueError, json.JSONDecodeError) as error:
				failures.append(f"{part_name}/{band_name}: {error}")
			if index % 50 == 0 or index == len(futures):
				print(f"Fetched {index}/{len(futures)} item pages", flush=True)
	if failures:
		for error in failures[:60]:
			print(f"ERROR: {error}", file=sys.stderr)
		print(f"{len(failures)} item-page errors. Nothing was written.", file=sys.stderr)
		return 1

	for _, part in parts:
		for band in part["chart"]["bands"]:
			band["page"] = None
	for path, part, band, url, indexed in matched:
		page = results[url]
		if slug(page["name"]) != slug(str(indexed.get("color", ""))):
			print(f"ERROR: page title differs from index for {url}", file=sys.stderr)
			return 1
		band["page"] = {key: page[key] for key in (
			"url", "name", "family", "gallery", "galleryAlt", "caseSizes", "introduced", "colorGroup", "fit", "material",
			"price", "description", "discontinued", "modelNumbers", "additionalDetails",
		)}
	for path, part in parts:
		path.write_text(json.dumps(part, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
	print(f"Saved Bandbreite page data for {len(matched)} bands; {len(unmatched)} missing and {len(ambiguous)} ambiguous", flush=True)
	return 0


def main() -> int:
	parser = argparse.ArgumentParser()
	parser.add_argument("urls", nargs="*")
	parser.add_argument("--output", type=Path)
	parser.add_argument("--catalog", action="store_true")
	parser.add_argument("--refresh", action="store_true", help="refetch item pages instead of using parsed local cache")
	args = parser.parse_args()
	if args.catalog:
		return harvest_catalog(Path(__file__).resolve().parent.parent, args.refresh)
	if not args.urls or not args.output:
		parser.error("provide URL(s) and --output, or use --catalog")
	try:
		records = [harvest(url) for url in args.urls]
	except (RuntimeError, ValueError) as error:
		print(f"ERROR: {error}", file=sys.stderr)
		return 1
	args.output.parent.mkdir(parents=True, exist_ok=True)
	args.output.write_text(json.dumps(records, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
	print(f"Harvested {len(records)} Bandbreite item pages to {args.output}")
	return 0


if __name__ == "__main__":
	raise SystemExit(main())
