#!/usr/bin/env python3
"""Rebuilds Assets/Data/Repairs/repair-prices.json from Apple's repair pages.

Run with: python3 Tools/import_repair_prices.py
It reads the prices behind "Get an Estimate" on each page, in Australia and the US, with and without AppleCare+, and
matches Apple's product names to the catalogue. It stops without writing anything if a page can't be read, a product
matches nothing, or Apple adds a repair it doesn't know, so a gap is never published as if it were complete.
"""
import concurrent.futures
import datetime
import json
import os
import re
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Assets/Data/Repairs/repair-prices.json")
AGENT = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
API = "https://support.apple.com/ols/api/pricing/products/services/pricing-estimate"
LOCALES = {"en-au": "AUD", "en-us": "USD"}
PLANS = {"OOW": "outOfWarranty", "AC%2B": "appleCare"}
# Beats aren't in the catalogue, so their page is left out.
PAGES = {
	"iphone": "iPhone", "ipad": "iPad", "watch": "Apple Watch", "airpods": "AirPods", "homepod": "HomePod",
	"apple-tv": "Apple TV", "ipod": "iPod", "apple-vision-pro": "Apple Vision Pro", "apple-homeview": "Apple HomeView",
	"displays": "Apple Displays", "mac-laptops": "Mac Laptops", "mac-desktops": "Mac Desktops",
}
# Apple lists only AppleCare+ prices for these.
APPLECARE_ONLY = {"displays", "mac-desktops"}

# Apple's names for each repair, and the app's, in the order the app shows them.
REPAIRS = [
	("Battery", ["Battery service"]),
	("Screen", ["Screen damage"]),
	("Outer Display", ["Outer display damage"]),
	("Inner Display", ["Inner display damage"]),
	("Cover Layer", ["Cover layer damage"]),
	("Back Glass", ["Back glass damage"]),
	("Screen and Back Glass", ["Screen and back glass damage"]),
	("Outer Display and Back Glass", ["Outer display and back glass damage"]),
	("Rear Camera", ["Rear camera damage"]),
	("Enclosure", ["External enclosure damage"]),
	("Cover Glass, One Crack", ["Cover glass damage (single crack)"]),
	("Cover Glass, Several Cracks", ["Cover glass damage (multiple cracks)"]),
	("Damaged AirPod", ["Damaged AirPod (left or right)"]),
	("Damaged Case", ["Damaged case"]),
	("Lost AirPod", ["Lost AirPod (left or right)"]),
	("Lost Case", ["Lost case"]),
	("Accidental Damage", ["Accidental damage"]),
	("Other Damage", ["Other damage", "Other accidental damage"]),
	("Theft or Loss", ["Theft or loss"]),
]
TITLES = {label: title for title, labels in REPAIRS for label in labels}
ORDER = [title for title, _ in REPAIRS]


def get(url: str, referer: str | None = None) -> str:
	headers = {"User-Agent": AGENT} | ({"Referer": referer} if referer else {})
	with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=30) as response:
		return response.read().decode()


def amount(text: str) -> float | int | None:
	"""A price as a number. A dash is None: Apple only prices that repair after inspecting the device."""
	if text.strip() == "—":
		return None
	match = re.fullmatch(r"A?\$([\d,]+(?:\.\d\d)?)", text.strip())
	if not match:
		sys.exit(f"Can't read the price {text!r}")
	value = float(match.group(1).replace(",", ""))
	return int(value) if value == int(value) else value


def fetch(page: str, locale: str) -> list[tuple]:
	"""Every price on a page, as (Apple's id for the product, its name, plan, repair, currency, amount)."""
	url = f"https://support.apple.com{'' if locale == 'en-us' else '/' + locale}/{page}/repair"
	tag = re.search(r'pricingProductId: ?"([^"]+)"', get(url))
	if not tag:
		sys.exit(f"{url} has no estimates")
	found = []

	def walk(product: dict, plan: str) -> None:
		for service in product.get("services") or []:
			label = service["serviceLabel"].rstrip("*").strip()
			if label not in TITLES:
				sys.exit(f"{page}: Apple has a new repair, {label!r}. Add it to REPAIRS")
			name = " ".join(product["product_eng_title"].split())
			found.append((product["product_tag_id"], name, plan, label, LOCALES[locale], amount(service["price"])))
		for child in product.get("childrenProducts") or []:
			walk(child, plan)

	for query, plan in PLANS.items():
		if plan == "outOfWarranty" and page in APPLECARE_ONLY:
			continue
		data = json.loads(get(f"{API}?locale={locale}&pricing_type={query}&parent_tag_id={tag.group(1)}", url))
		before = len(found)
		for product in data["products"]:
			walk(product, plan)
		if len(found) == before:
			sys.exit(f"{url} has no {plan} prices")
	return found


def catalogue() -> dict[str, dict]:
	records = {}
	for folder in ("Devices", "Parts/Pencils", "Parts/Remotes", "Parts/Displays", "Parts/Keyboards"):
		for path, _, names in os.walk(os.path.join(ROOT, "Assets/Data", folder)):
			for name in names:
				if name.endswith(".json"):
					with open(os.path.join(path, name)) as handle:
						record = json.load(handle)
					records[record["id"]] = record
	return records


def slug(text: str) -> str:
	return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


def match(page: str, name: str, records: dict[str, dict]) -> tuple[list[str], str | None]:
	"""The catalogue ids a product of Apple's covers, and which version of them it is, such as Wi-Fi + Cellular."""
	if page == "watch":
		return match_watch(name)
	if page == "mac-laptops":
		return match_laptop(name), None
	if page == "mac-desktops":
		# Apple prices each line as one, so these are the ones it still services.
		return [
			id for id, record in records.items()
			if record.get("category") == "mac" and re.match(slug(name) + r"-(?!pro-20)", id) and "serviceStatus" not in record["specs"]
			or name == "Mac Pro" and re.match(r"mac-pro-(rack-)?20(19|23)", id)
		], None
	if page == "airpods":
		number = {"AirPods Max 1": ["airpods-max-lightning", "airpods-max-usb-c"], "AirPods Max 2": ["airpods-max-2"], "AirPods Pro 3": ["airpods-pro-3"],
			"AirPods 5 (Wireless)": ["airpods-5-with-wireless-charging-case"], "AirPods 5": ["airpods-5"],
			"AirPods 4 (ANC)": ["airpods-4-with-active-noise-cancellation"], "AirPods 4": ["airpods-4"],
			"AirPods 3 (MagSafe)": ["airpods-3rd-generation-magsafe"], "AirPods 3 (Lightning)": ["airpods-3rd-generation-lightning"]}
		if name in number:
			return number[name], None
		model, version = re.fullmatch(r"(.+?) \((.+)\)", name).groups()
		ids = {"AirPods Pro 2": "airpods-pro-2", "AirPods Pro 1": "airpods-pro-1st-generation", "AirPods 2": "airpods-2nd-generation", "AirPods 1": "airpods-1st-generation"}
		return [ids[model]], {"Wireless": "Wireless Case", "Lightning": "Lightning Case", "MagSafe": "MagSafe Case", "USB-C": "USB-C Case"}[version]
	if name == "Smart Keyboard (all models) for iPad":
		return [id for id in records if id.startswith("smart-keyboard-for-")], None

	version = None
	if found := re.search(r" (Wi-Fi(?: \+ (?:Cellular|Mobile|Ethernet))?)$", name):
		version = found.group(1).replace("Mobile", "Cellular")
		name = name[:found.start()]
	special = {
		"Apple Pencil": "apple-pencil-1st-generation", "iPad mini (5th generation)": "ipad-mini-5", "HomePod": "homepod-1st-generation",
	}
	id = special.get(name, slug(name))
	if id == "apple-vision-pro":
		return ["apple-vision-pro", "apple-vision-pro-m5"], version
	return [id], version


def match_watch(name: str) -> tuple[list[str], str | None]:
	text = name.replace("Hermes", "Hermès").replace("Aluminum", "Aluminium").replace("Nike+", "Nike")
	if ultra := re.search(r"Ultra(?: (\d))?$", text):
		return ["apple-watch-ultra" + (f"-{ultra.group(1)}" if ultra.group(1) else "")], "Hermès" if "Hermès" in text else "Titanium"
	size = re.search(r"(\d\d) ?mm$", text).group(1)
	if series := re.search(r"Series (\d+)", text):
		model = f"series-{series.group(1)}"
	else:
		model = "se-3rd-generation" if "SE 3" in text else "se-2nd-generation" if "2nd generation" in text else "se"
	connection = "GPS + Cellular" if "Cellular" in text else "GPS"
	material = next((m for m in ("Hermès", "Ceramic", "Titanium", "Stainless Steel") if m in text), None)
	if material is None and "Edition" in text:
		material = "Ceramic"  # Series 3's only Edition.
	# Only aluminium came without cellular. Nike models are aluminium too, and every SE is.
	return [f"apple-watch-{model}-{size}mm"], material or (connection if model.split("-")[0] == "se" else f"Aluminium, {connection}")


def match_laptop(name: str) -> list[str]:
	if name.startswith("MacBook Neo"):
		return ["macbook-neo"]
	line = "macbook-air" if "Air" in name else "macbook-pro"
	size = found.group(1) if (found := re.search(r"(\d\d)-inch", name)) else "13"
	base = f"{line}-{size}-inch"
	if "PROLED" in name:
		return [f"{base}-proled-xdr-m5-pro", f"{base}-proled-xdr-m5-max"]
	if "M5 Pro/M5 Max" in name:
		return [f"{base}-m5-pro", f"{base}-m5-max"]
	year = found.group(1) if (found := re.search(r"\b(20\d\d)\b", name)) else None
	if chip := re.search(r"\bM(\d)\b", name):
		chip = f"{base}-m{chip.group(1)}"
		# Before the M5, Apple prices a generation's Pro and Max chips with it.
		if line == "macbook-pro" and size != "13" and year:
			return [f"{chip}{kind}" for kind in ("", "-pro", "-max")]
		return [chip]
	if line == "macbook-pro" and year == "2021":
		return [f"{base}-m1-pro", f"{base}-m1-max"]
	ports = "-two-ports" if "Two" in name else "-four-ports" if "Four" in name else ""
	return [f"{base}-{year}{ports}"]


def build(rows: dict[str, list[tuple]], records: dict[str, dict]) -> list[dict]:
	items: dict[str, dict] = {}
	for page, prices in rows.items():
		names = {}
		# The same product can have a different name in each country. The Australian one comes first.
		for tag, name, *_ in prices:
			names.setdefault(tag, name)
		for tag, name in names.items():
			ids, version = match(page, name, records)
			known = [id for id in ids if id in records]
			# A generation's list includes chips that size never had, such as a 16-inch with a plain M4.
			if not known or (len(known) < len(ids) and page != "mac-laptops"):
				sys.exit(f"{page}: {name!r} matches nothing in the catalogue ({', '.join(ids)})")
			mine = [row for row in prices if row[0] == tag]
			has_other = any(plan == "outOfWarranty" and label == "Other damage" for _, _, plan, label, _, _ in mine)
			repairs: dict[str, dict] = {}
			for _, _, plan, label, currency, value in mine:
				# Apple calls the same repair Other damage without a plan, and Accidental damage with one.
				title = "Other Damage" if label == "Accidental damage" and has_other else TITLES[label]
				slot = repairs.setdefault(title, {}).setdefault(plan, {})
				if currency in slot:
					sys.exit(f"{page}: {name!r} has two {currency} prices for {title}")
				slot[currency] = value
			for id in known:
				versions = items.setdefault(id, {"page": page, "versions": {}})["versions"]
				if version in versions and versions[version] != repairs:
					sys.exit(f"{page}: {id} has two different sets of prices for {version}")
				versions[version] = repairs

	result = []
	for id, item in sorted(items.items()):
		versions = item["versions"]
		repairs = []
		for title in ORDER:
			prices = [({"title": version} if version else {}) | found[title] for version, found in versions.items() if title in found]
			if not prices:
				continue
			plain = [{key: value for key, value in price.items() if key != "title"} for price in prices]
			# One line when every version costs the same.
			if len(prices) == len(versions) and all(price == plain[0] for price in plain):
				prices = [plain[0]]
			prices.sort(key=lambda price: price.get("outOfWarranty", {}).get("USD") or 0)
			repairs.append({"title": title, "prices": prices})
		result.append({"id": id, "source": item["page"], "repairs": repairs})
	return result


def main() -> None:
	jobs = [(page, locale) for page in PAGES for locale in LOCALES]
	# Three at a time, because the site blocks rapid requests.
	with concurrent.futures.ThreadPoolExecutor(3) as pool:
		results = list(pool.map(lambda job: fetch(*job), jobs))
	rows: dict[str, list[tuple]] = {}
	for (page, _), found in zip(jobs, results):
		rows.setdefault(page, []).extend(found)

	records = catalogue()
	items = build(rows, records)
	today = datetime.date.today().isoformat()
	document = {
		"$schema": "../../../Schemas/repairPrices.schema.json",
		"kind": "repairPrices",
		"id": "repair-prices",
		"checked": today,
		"items": items,
		"sources": {
			page: {"title": f"{title} Repair & Service", "publisher": "Apple", "url": f"https://support.apple.com/en-au/{page}/repair", "checked": today}
			for page, title in PAGES.items()
		},
	}
	os.makedirs(os.path.dirname(OUT), exist_ok=True)
	with open(OUT, "w") as handle:
		handle.write(json.dumps(document, indent="\t", ensure_ascii=False) + "\n")
	count = sum(len(found) for found in rows.values())
	print(f"{count} prices for {len(items)} devices and accessories, checked {today}")


if __name__ == "__main__":
	main()
