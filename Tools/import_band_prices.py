"""Adds Apple's Australian price to each band on the Bandbreite chart, and puts the chart's text in Australian spelling.

Run it last, after extract_bands.py and harvest_bandbreite.py, which write the chart in American English with US prices:
	python3 Tools/import_band_prices.py

Prices come from the Internet Archive's monthly copies of Apple's Australian band store, kept in Tools/.cache/band-prices.
A band takes the price on the earliest copy that lists one of its model numbers. A band with no model numbers, such as a
Solo Loop, takes it from the product with exactly its name, near its release. A band with neither gets no price.
"""
import collections
import html
import json
import re
import sys
import time
import unicodedata
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor
from pathlib import Path
from urllib.error import URLError
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / "Tools/.cache/band-prices"
STORE = "https://www.apple.com/au/shop/watch/bands"
INDEX = ("https://web.archive.org/cdx/search/cdx?url=apple.com/au/shop/watch/bands"
	"&output=txt&fl=timestamp&filter=statuscode:200&collapse=timestamp:6")
MONTHS = {"Spring": 3, "Summer": 6, "Fall": 9, "Winter": 12}

SPELLING = [(re.compile(pattern), new) for pattern, new in (
	(r"\bGray\b", "Grey"), (r"\bgray\b", "grey"),
	(r"\bAluminum\b", "Aluminium"), (r"\baluminum\b", "aluminium"),
	(r"\b([Cc])olor(?=(s|ed|ful|way|ways)?\b)", r"\1olour"),
	(r"\b([Hh])onor(?=(s|ed|ing)?\b)", r"\1onour"),
	(r"\b([Mm])old(?=(ed|ing)?\b)", r"\1ould"),
	(r"\blabeled\b", "labelled"),
	(r"\b([Uu]tili|marginali|organi|randomi|speciali|symboli)z(?=(e|es|ed|ing|ation|ations)\b)", r"\1s"),
)]
# Addresses and names of files, and Apple's own name for the colour, which the app doesn't show.
UNSPELT = {"id", "image", "url", "gallery", "storeFinish", "Localized name", "modelNumbers", "australianPrice"}


def download(url: str) -> str:
	for attempt in range(4):
		try:
			with urlopen(Request(url, headers={"User-Agent": "Mozilla/5.0"}), timeout=90) as response:
				return response.read().decode("utf-8", "replace")
		except (URLError, TimeoutError, ConnectionError) as error:
			if attempt == 3:
				sys.exit(f"{url}: {error}")
			time.sleep(8 * (attempt + 1))
	raise AssertionError


def fetch(timestamp: str) -> Path:
	path = CACHE / f"{timestamp}.html"
	if not path.exists():
		path.write_text(download(f"https://web.archive.org/web/{timestamp}id_/{STORE}"), encoding="utf-8")
	return path


def dollars(text: object) -> float | None:
	match = re.search(r"A\$\s?([\d,]+(?:\.\d\d)?)", text) if isinstance(text, str) else None
	return float(match[1].replace(",", "")) if match else None


def products(path: Path) -> list[tuple[str, str, str, float]]:
	"""Every (copy, product name, model number, price) on one archived page."""
	page = path.read_text(encoding="utf-8", errors="replace")
	found = []

	def walk(value: object) -> None:
		if isinstance(value, dict):
			price = dollars(value.get("priceString"))
			if price is not None:
				number = value.get("partNumber") or value.get("basePartNumber") or ""
				if not number:
					linked = set(re.findall(r"/shop/product/([A-Z0-9]{5})", json.dumps({k: v for k, v in value.items() if k != "items"})))
					number = linked.pop() if len(linked) == 1 else ""
				found.append((path.stem, html.unescape(value.get("displayName") or value.get("name") or ""), number[:5], price))
			for child in value.values():
				walk(child)
		elif isinstance(value, list):
			for child in value:
				walk(child)

	end = 0
	decoder = json.JSONDecoder()
	for match in re.finditer(r'\{\s*"', page):
		if match.start() >= end:
			try:
				value, end = decoder.raw_decode(page, match.start())
			except ValueError:
				continue
			walk(value)
	if found:
		return found

	# Until late 2016 each style had a heading, one price, then links to its products.
	events = [(m.start(), "heading", "") for m in re.finditer(r"<h2", page)]
	events += [(m.start(), "price", m[1]) for m in re.finditer(r'<div class="(?:pd-)?price">\s*(?:<p>)?\s*([^<]*A\$[^<]*)', page)]
	events += [(m.start(), "link", m[0]) for m in re.finditer(r'/shop/product/[A-Z0-9]{5}(?:[A-Z]{1,2}/[A-Z])?/[^"?\s]*', page)]
	price = None
	for _, kind, text in sorted(events):
		if kind == "heading":
			price = None
		elif kind == "price":
			price = dollars(text)
		elif price is not None:
			parts = text.split("/")
			found.append((path.stem, parts[-1].replace("-", " "), parts[3][:5], price))
	return found


def key(name: str) -> str:
	name = unicodedata.normalize("NFKD", name.replace("\u2011", "-")).encode("ascii", "ignore").decode().lower()
	name = re.sub(r"\b\d\d-? ?mm\b|apple watch|hermes|-?\s*size \d+.*| - .*", "", name.replace("gray", "grey").replace("(product)red", "product red"))
	return " ".join(sorted(set(re.findall(r"[a-z0-9]+", name)) - {"band", "the", "edition"}))


def price(family: str, band: dict, by_number: dict, by_name: dict) -> dict | None:
	page = band.get("page") or {}
	text = " ".join([*(page.get("modelNumbers") or {}).values(), *(band["models"] or []), page.get("description") or ""])
	hits = [hit for number in set(re.findall(r"\bM[A-Z0-9]{4}\b", text)) for hit in by_number.get(number, [])]
	# Hermès' own Sport Bands only came with a watch, and share their colours' names with ones sold alone.
	if not hits and band["year"] and "bundled only" not in text:
		released = band["year"] * 12 + MONTHS.get(band["season"], 1)
		name = "Product Red" if "Product(RED)" in (band["subtitle"] or "") else band["name"]
		# A colour often returns each September, so a copy from before then has last year's.
		earliest = 1 if band["season"] in ("Fall", "Winter") else -2
		hits = [hit for hit in by_name.get(key(f"{name} {family}"), []) if earliest <= int(hit[0][:4]) * 12 + int(hit[0][4:6]) - released <= 14]
	if not hits:
		return None
	first = min(hit[0] for hit in hits)
	hits = [hit for hit in hits if hit[0] == first]
	if len({hit[2] for hit in hits}) > 1:
		# Two Hermès straps in one colour share a page, so the style's name picks between them.
		hits = [hit for hit in hits if key(family) in key(hit[1]) or set(key(family).split()) <= set(key(hit[1]).split())]
	amounts = {hit[2] for hit in hits}
	if len(amounts) != 1:
		return None
	amount = amounts.pop()
	return {"amount": int(amount) if amount == int(amount) else amount, "url": f"https://web.archive.org/web/{first}/{STORE}"}


def spelt(value):
	if isinstance(value, dict):
		return {k: v if k in UNSPELT else spelt(v) for k, v in value.items()}
	if isinstance(value, list):
		return [spelt(v) for v in value]
	if isinstance(value, str) and "http" not in value:
		for pattern, new in SPELLING:
			value = pattern.sub(new, value)
	return value


def main() -> None:
	CACHE.mkdir(parents=True, exist_ok=True)
	timestamps = download(INDEX).split()
	# The archive can pick a different day for a month, so a month already here isn't fetched again.
	months = {path.stem[:6] for path in CACHE.glob("*.html")}
	with ThreadPoolExecutor(3) as pool:
		list(pool.map(fetch, [t for t in timestamps if t[:6] not in months]))
	by_number, by_name = collections.defaultdict(list), collections.defaultdict(list)
	with ProcessPoolExecutor(4) as pool:
		for page in pool.map(products, sorted(CACHE.glob("*.html"))):
			for copy, name, number, amount in page:
				if number:
					by_number[number].append((copy, name, amount))
				by_name[key(name)].append((copy, name, amount))
	if not by_number:
		sys.exit("No prices found, so nothing was written")

	missing, count = [], 0
	for path in sorted((ROOT / "Assets/Data/Parts/Bands").rglob("*.json")):
		text = path.read_text(encoding="utf-8")
		part = json.loads(text)
		if not part.get("chart"):
			continue
		for band in part["chart"]["bands"]:
			band["australianPrice"] = price(part["name"], band, by_number, by_name)
			count += band["australianPrice"] is not None
			if not band["australianPrice"]:
				missing.append(f"{part['name']}: {band['name']} ({band['subtitle'] or band['year']})")
		part["chart"] = spelt(part["chart"])
		new = json.dumps(part, ensure_ascii=False, indent="\t") + "\n"
		if new != text:
			path.write_text(new, encoding="utf-8")
	print(f"{count} bands have an Australian price. {len(missing)} don't:")
	print("\n".join(f"  {item}" for item in missing))


if __name__ == "__main__":
	main()
