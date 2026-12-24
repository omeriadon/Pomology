#!/usr/bin/env python3
"""Builds what the app downloads its catalogue and photos from, for the Cloudflare R2 bucket.

The app ships with no data and no photos. It reads `manifest.json` from the bucket and downloads
only what changed since it last looked:

- `manifest.json` is tiny, so a check with nothing new costs one small request.
- `index/data-<sha256>.json` lists every data file with its git blob hash. The app compares it with
  what it already has, so the difference is exactly the files to fetch.
- `pack/<sha256>.bin` is every data file in one deflated file, for a first launch or a big change.
- `index/images-<sha256>.json` maps every photo's asset name to its hash.
- `index/models-<sha256>.json` maps every 3D model's asset name to its hash.
- `objects/<git blob hash>` is one data file, full photo, or 3D model.
- `thumbs/<git blob hash>.heic` is a small copy of a large photo, for lists and grids.

Everything but the manifest is named after its own hash, so it never changes once uploaded and can
be cached forever. The output holds only files the bucket doesn't have yet, judged from the
manifest it serves now, so a push uploads only what changed.

Only what `Special/Cleared.json` lists is published: photos, 3D models, wallpapers, Environments and the
Bandbreite chart all stay out until they have an entry there. The app reads the same file.
See Docs/withheld-content.md.

Run: python3 Tools/publish_remote.py <out dir> [--previous <public bucket URL>] [--commit <sha>]
Thumbnails need `sips`, so they're made on a Mac (CI runs on one) and skipped elsewhere.
"""

import argparse
import datetime
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = "Assets/Data"
ASSETS = "Assets/Photos"
MODELS = "Assets/Models"
DARK_SUFFIX = "~dark"
CLEARED = "Special/Cleared.json"
SWIFT_CONSTANTS = "Pomology/Support/Remote/RemoteCatalogue.swift"
IMAGE_EXTENSIONS = (".heic", ".jpg", ".jpeg", ".png")
MODEL_EXTENSIONS = (".usdz",)
# Lists and grids never draw a photo wider than this many pixels, so they use a copy this size.
THUMB_PIXELS = 640
# A photo smaller than this is already quick to fetch, so it gets no copy.
THUMB_MIN_BYTES = 120_000
MANIFEST_FORMAT = 2

# What someone can choose to download, shown in the app in this order. A file belongs to the
# collection with the longest matching folder. A file that matches none stops the publish, so a new
# folder always gets a home. Titles and symbols live here, so a new collection needs no app update.
COLLECTIONS = [
	{"id": "core", "title": "Catalogue basics", "group": "Required", "symbol": "square.stack.3d.up", "required": True,
	 "data": ["properties.json", "Translations"], "photos": []},
	{"id": "glossary", "title": "Glossary", "group": "Required", "symbol": "character.book.closed", "required": True,
	 "data": ["Glossary"], "photos": []},
	{"id": "leadership", "title": "Apple Leadership", "group": "Required", "symbol": "person.3", "required": True,
	 "data": ["Leadership"], "photos": ["Leadership"]},
	{"id": "services", "title": "Services", "group": "Required", "symbol": "play.square.stack", "required": True,
	 "data": ["Services"], "photos": ["Services"]},
	{"id": "events", "title": "Apple Events", "group": "Required", "symbol": "calendar", "required": True,
	 "data": ["Events"], "photos": ["Events"]},
	{"id": "devices", "title": "Hardware", "group": "Primary", "symbol": "laptopcomputer.and.iphone",
	 "data": [
		 "Devices",
		 "Parts/Accessories", "Parts/AirTags", "Parts/Bands", "Parts/Displays", "Parts/Keyboards", "Parts/Pencils", "Parts/Remotes",
		 "Parts/Chargers",
		 "Parts/Chips", "Parts/Modems", "Parts/Thermal", "Parts/UltraWideband", "Parts/Wireless",
		 "Environments", "Repairs",
	 ],
	 "photos": [
		 "Devices/iPhone", "Devices/iPad", "Devices/Mac", "Devices/Watch", "Devices/AirPods", "Devices/iPod", "Devices/Apple TV", "Devices/HomePod", "Devices/HomeView", "Devices/Vision",
		 "Devices/Accessories", "Devices/AirTags", "Devices/Displays", "Devices/Keyboards", "Devices/Pencils", "Devices/Remotes",
		 "Devices/Chargers",
		 "Environments",
	 ]},
	{"id": "systems", "title": "Software", "group": "Primary", "symbol": "app",
	 "data": ["Systems", "Betas"], "photos": ["Systems"]},
	{"id": "legacy", "title": "Legacy", "group": "Primary", "symbol": "macintosh.classic",
	 "data": ["Parts/Legacy"], "photos": ["Devices/Legacy"]},
	{"id": "models", "title": "3D Models", "group": "More", "symbol": "spatial",
	 "data": [], "photos": [], "models": ["Devices"]},
	{"id": "wallpapers-iphone", "title": "iPhone Wallpapers", "group": "Wallpapers", "symbol": "iphone.gen3",
	 "data": ["Wallpapers/wallpapers-iphone.json"], "photos": ["Wallpapers/iPhone"]},
	{"id": "wallpapers-ipad", "title": "iPad Wallpapers", "group": "Wallpapers", "symbol": "ipad.landscape",
	 "data": ["Wallpapers/wallpapers-ipad.json"], "photos": ["Wallpapers/iPad"]},
	{"id": "wallpapers-mac", "title": "Mac Wallpapers", "group": "Wallpapers", "symbol": "macbook.gen2",
	 "data": ["Wallpapers/wallpapers-mac.json"], "photos": ["Wallpapers/Mac"]},
	{"id": "wallpapers-system", "title": "OS Wallpapers", "group": "Wallpapers", "symbol": "photo.on.rectangle",
	 "data": ["Wallpapers/wallpapers-ios.json", "Wallpapers/wallpapers-macos.json"], "photos": ["Wallpapers/Systems"]},
]


def load_cleared() -> dict:
	"""What we have the right to publish. Every entry must say why, so nothing gets in by accident."""
	with open(os.path.join(ROOT, CLEARED), encoding="utf-8") as handle:
		cleared = json.load(handle)
	entries = [*cleared["photos"], *cleared["models"], *cleared["sections"]]
	if cleared["bandChart"] is not None:
		entries.append(cleared["bandChart"])
	for entry in entries:
		if not entry.get("rights", "").strip():
			sys.exit(f"{CLEARED}: {entry} needs `rights`, saying who made it and why we can use it")
	for section in cleared["sections"]:
		if section.get("section") not in ("wallpapers", "environments"):
			sys.exit(f"{CLEARED}: unknown section {section.get('section')}")
	for kind in ("photos", "models"):
		for entry in cleared[kind]:
			if not entry.get("path") or entry["path"].endswith("/"):
				sys.exit(f"{CLEARED}: {entry} needs a `path` with no slash at the end, such as Devices/iPhone/iPhone 17 Pro")
	return cleared


CLEARED_LIST = load_cleared()


def is_cleared(kind: str, asset: str) -> bool:
	return any(asset == entry["path"] or asset.startswith(entry["path"] + "/") for entry in CLEARED_LIST[kind])


def section_cleared(name: str) -> bool:
	return any(entry["section"] == name for entry in CLEARED_LIST["sections"])


def strings_in(value) -> set[str]:
	if isinstance(value, dict):
		return set().union(*(strings_in(child) for child in value.values()), value.keys())
	if isinstance(value, list):
		return set().union(*(strings_in(child) for child in value))
	return {value} if isinstance(value, str) else set()


def encoded(value) -> bytes:
	return (json.dumps(value, ensure_ascii=False, indent="\t") + "\n").encode()


def cleared_data(contents: dict[str, bytes]) -> dict[str, bytes]:
	"""The data files with everything that isn't cleared taken out. A file nothing is taken from keeps its exact bytes."""
	kept = {}
	withheld: set[str] = set()
	published: set[str] = set()
	translations = {}
	for path, data in contents.items():
		inner = os.path.relpath(path, DATA_DIR)
		value = json.loads(data)
		if inner.startswith("Translations/"):
			translations[path] = value
			continue
		if (inner.startswith("Wallpapers/") and not section_cleared("wallpapers")) or (
			inner.startswith("Environments/") and not section_cleared("environments")
		):
			withheld |= strings_in(value)
			continue
		if value.get("chart") and CLEARED_LIST["bandChart"] is None:
			if set(value["sources"]) == {"bandbreite"}:
				withheld |= strings_in(value)
				continue
			withheld |= strings_in(value.pop("chart"))
			value["sources"].pop("bandbreite", None)
			data = encoded(value)
		kept[path] = data
		published |= strings_in(value)
	# The translations repeat the English, so text that's only in withheld files comes out of them too.
	gone = withheld - published
	for path, value in translations.items():
		strings = {english: text for english, text in value["strings"].items() if english not in gone}
		kept[path] = contents[path] if len(strings) == len(value["strings"]) else encoded({**value, "strings": strings})
	return kept


def collection_for(path: str, kind: str) -> str:
	"""The collection that holds a file, by its path inside `Assets/Data`, `Assets/Photos`, or `Assets/Models`."""
	best = None
	length = -1
	for collection in COLLECTIONS:
		for prefix in collection.get(kind, []):
			if (path == prefix or path.startswith(prefix + "/")) and len(prefix) > length:
				best = collection["id"]
				length = len(prefix)
	if best is None:
		sys.exit(f"{kind} file {path} isn't in any collection. Add its folder to COLLECTIONS in Tools/publish_remote.py")
	return best


def git_blob_hash(data: bytes) -> str:
	"""The hash git gives a file, so CI and the app agree without a list of their own."""
	return hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()


def sha256(data: bytes) -> str:
	return hashlib.sha256(data).hexdigest()


def read(path: str) -> bytes:
	with open(os.path.join(ROOT, path), "rb") as handle:
		return handle.read()


def schema_version() -> int:
	"""The app's own number, so the two can't drift apart."""
	text = read(SWIFT_CONSTANTS).decode()
	match = re.search(r"static let schema = (\d+)", text)
	if not match:
		sys.exit(f"Couldn't find `static let schema = N` in {SWIFT_CONSTANTS}")
	return int(match.group(1))


def data_files() -> tuple[list[dict], dict[str, bytes]]:
	"""Every data file to publish, and its contents by path."""
	contents = {}
	for folder, _, names in os.walk(os.path.join(ROOT, DATA_DIR)):
		for name in names:
			if not name.endswith(".json"):
				continue
			path = os.path.relpath(os.path.join(folder, name), ROOT)
			contents[path] = read(path)
	contents = cleared_data(contents)
	files = [
		{"path": path, "hash": git_blob_hash(data), "size": len(data), "collection": collection_for(os.path.relpath(path, DATA_DIR), "data")}
		for path, data in contents.items()
	]
	files.sort(key=lambda entry: entry["path"])
	names = [os.path.basename(entry["path"]) for entry in files]
	duplicates = {name for name in names if names.count(name) > 1}
	if duplicates:
		sys.exit(f"Data file names must be unique, as the app keys files by name: {sorted(duplicates)}")
	return files, contents


def build_pack(files: list[dict], contents: dict[str, bytes]) -> bytes:
	"""One header line of JSON, then every file's bytes back to back, deflated without a wrapper."""
	offset = 0
	entries = []
	blobs = []
	for entry in files:
		data = contents[entry["path"]]
		entries.append({"path": entry["path"], "hash": entry["hash"], "offset": offset, "length": len(data)})
		blobs.append(data)
		offset += len(data)
	header = json.dumps({"files": entries}, separators=(",", ":")).encode()
	payload = header + b"\n" + b"".join(blobs)
	compressor = zlib.compressobj(9, zlib.DEFLATED, -15)
	return compressor.compress(payload) + compressor.flush()


def file_entry(path: str) -> dict:
	data = read(path)
	return {"hash": git_blob_hash(data), "size": len(data), "ext": os.path.splitext(path)[1].lstrip(".").lower(), "path": path}


def images() -> list[dict]:
	"""Every photo in `Assets`, named by its path there without the extension. A dark version comes as `dark`."""
	found = {}
	darks = {}
	base = os.path.join(ROOT, ASSETS)
	for folder, _, names in os.walk(base):
		for name in names:
			stem, extension = os.path.splitext(name)
			if extension.lower() not in IMAGE_EXTENSIONS:
				continue
			path = os.path.relpath(os.path.join(folder, name), ROOT)
			asset = os.path.relpath(os.path.join(folder, stem), base)
			if not is_cleared("photos", asset.removesuffix(DARK_SUFFIX)):
				continue
			if asset.endswith(DARK_SUFFIX):
				darks[asset[: -len(DARK_SUFFIX)]] = path
				continue
			if asset in found:
				sys.exit(f"Two photos share the asset name {asset}: {found[asset]} and {path}")
			found[asset] = path
	missing = sorted(set(darks) - set(found))
	if missing:
		sys.exit(f"Dark versions without a photo: {missing}")
	result = []
	for asset, path in sorted(found.items()):
		entry = {"asset": asset, "collection": collection_for(asset, "photos"), **file_entry(path)}
		if asset in darks:
			entry["dark"] = file_entry(darks[asset])
		result.append(entry)
	return result


def models() -> list[dict]:
	"""Every 3D model in `Assets/Models`, named by its path there without the extension."""
	base = os.path.join(ROOT, MODELS)
	if not os.path.isdir(base):
		return []
	found = {}
	for folder, _, names in os.walk(base):
		for name in names:
			stem, extension = os.path.splitext(name)
			if extension.lower() not in MODEL_EXTENSIONS:
				continue
			path = os.path.relpath(os.path.join(folder, name), ROOT)
			asset = os.path.relpath(os.path.join(folder, stem), base)
			if not is_cleared("models", asset):
				continue
			if asset in found:
				sys.exit(f"Two 3D models share the asset name {asset}: {found[asset]} and {path}")
			found[asset] = path
	return [
		{"asset": asset, "collection": collection_for(asset, "models"), **file_entry(path)}
		for asset, path in sorted(found.items())
	]


def has_sips() -> bool:
	return shutil.which("sips") is not None


def pixel_size(path: str) -> int:
	output = subprocess.run(
		["sips", "-g", "pixelWidth", "-g", "pixelHeight", os.path.join(ROOT, path)],
		capture_output=True,
		text=True,
		check=True,
	).stdout
	numbers = [int(value) for value in re.findall(r"pixel(?:Width|Height): (\d+)", output)]
	return max(numbers) if numbers else 0


def make_thumb(file: dict, out_dir: str, previous: dict) -> str | None:
	"""Reuses the last run's answer for a photo it has seen, so only new photos cost time."""
	blob = file["hash"]
	if blob in previous:
		return previous[blob]
	if file["size"] < THUMB_MIN_BYTES or not has_sips():
		return None
	if pixel_size(file["path"]) <= THUMB_PIXELS:
		return None
	target = os.path.join(out_dir, "thumbs", f"{blob}.heic")
	subprocess.run(
		["sips", "-Z", str(THUMB_PIXELS), "-s", "format", "heic", "-s", "formatOptions", "70", os.path.join(ROOT, file["path"]), "--out", target],
		capture_output=True,
		check=True,
	)
	return blob


def fetch_json(base: str, path: str) -> dict | None:
	request = urllib.request.Request(
		f"{base.rstrip('/')}/{path}",
		headers={"User-Agent": "Pomology-Publish/1.0"},
	)
	try:
		with urllib.request.urlopen(request, timeout=30) as response:
			return json.load(response)
	except urllib.error.HTTPError as error:
		if error.code == 404:
			return None
		raise


def previous_state(base: str | None) -> tuple[set, dict]:
	"""What the bucket already holds: object hashes, and each photo's thumbnail (None when it needs none)."""
	if not base:
		return set(), {}
	manifest = fetch_json(base, "manifest.json")
	if not manifest or manifest.get("format") != MANIFEST_FORMAT:
		return set(), {}
	objects = set()
	thumbs = {}
	data_index = fetch_json(base, manifest["data"]["index"]) or {"files": []}
	objects.update(file["hash"] for file in data_index["files"])
	images_index = fetch_json(base, manifest["images"]["index"]) or {"images": []}
	for image in images_index["images"]:
		for file in [image, image.get("dark")]:
			if file:
				objects.add(file["hash"])
				thumbs[file["hash"]] = file.get("thumb")
	if "models" in manifest:
		models_index = fetch_json(base, manifest["models"]["index"]) or {"models": []}
		objects.update(model["hash"] for model in models_index["models"])
	return objects, thumbs


def collection_summaries(files: list[dict], photos: list[dict], model_files: list[dict]) -> list[dict]:
	"""Each collection with how much it holds, so the app can show sizes before anything downloads."""
	summaries = []
	for collection in COLLECTIONS:
		ids = collection["id"]
		data = [entry for entry in files if entry["collection"] == ids]
		images = [image for image in photos if image["collection"] == ids]
		col_models = [model for model in model_files if model["collection"] == ids]
		if not data and not images and not col_models:
			# Everything in it is withheld, so there's nothing to offer.
			continue
		summaries.append({
			"id": ids,
			"title": collection["title"],
			"group": collection["group"],
			"symbol": collection["symbol"],
			"required": collection.get("required", False),
			"data": {"files": len(data), "bytes": sum(entry["size"] for entry in data)},
			"photos": {
				"count": len(images),
				"bytes": sum(image["size"] + image.get("dark", {}).get("size", 0) for image in images),
			},
			"models": {
				"count": len(col_models),
				"bytes": sum(model["size"] for model in col_models),
			},
		})
	return summaries


def write(out_dir: str, path: str, data: bytes) -> None:
	target = os.path.join(out_dir, path)
	os.makedirs(os.path.dirname(target), exist_ok=True)
	with open(target, "wb") as handle:
		handle.write(data)


def main() -> None:
	parser = argparse.ArgumentParser()
	parser.add_argument("out")
	parser.add_argument("--previous", help="the bucket's public URL, so only what it lacks is written")
	parser.add_argument("--commit", help="the commit the data comes from (default: HEAD)")
	args = parser.parse_args()

	commit = args.commit or subprocess.run(["git", "-C", ROOT, "rev-parse", "HEAD"], capture_output=True, text=True, check=True).stdout.strip()
	out_dir = os.path.abspath(args.out)
	if os.path.exists(out_dir):
		shutil.rmtree(out_dir)
	os.makedirs(os.path.join(out_dir, "thumbs"))
	os.makedirs(os.path.join(out_dir, "objects"))

	uploaded, previous_thumbs = previous_state(args.previous)
	new_objects = 0
	new_bytes = 0

	def add_object(entry: dict, data: bytes | None = None) -> None:
		nonlocal new_objects, new_bytes
		if entry["hash"] in uploaded:
			return
		uploaded.add(entry["hash"])
		target = os.path.join(out_dir, "objects", entry["hash"])
		if data is None:
			shutil.copyfile(os.path.join(ROOT, entry["path"]), target)
		else:
			with open(target, "wb") as handle:
				handle.write(data)
		new_objects += 1
		new_bytes += entry["size"]

	files, contents = data_files()
	for entry in files:
		add_object(entry, contents[entry["path"]])
	data_index = json.dumps({"commit": commit, "files": files}, separators=(",", ":"), sort_keys=True).encode()
	data_index_name = f"index/data-{sha256(data_index)}.json"
	write(out_dir, data_index_name, data_index)

	pack = build_pack(files, contents)
	pack_name = f"pack/{sha256(pack)}.bin"
	write(out_dir, pack_name, pack)

	photos = images()
	made = 0
	for image in photos:
		for file in [image, image.get("dark")]:
			if not file:
				continue
			add_object(file)
			thumb = make_thumb(file, out_dir, previous_thumbs)
			if thumb:
				file["thumb"] = thumb
				if thumb not in previous_thumbs.values():
					made += 1
			# The app needs only the hash, size and type. The repo path would only grow the index.
			del file["path"]
	images_index = json.dumps({"commit": commit, "images": photos}, separators=(",", ":"), sort_keys=True).encode()
	images_index_name = f"index/images-{sha256(images_index)}.json"
	write(out_dir, images_index_name, images_index)

	model_files = models()
	for model in model_files:
		add_object(model)
		del model["path"]
	models_index = json.dumps({"commit": commit, "models": model_files}, separators=(",", ":"), sort_keys=True).encode()
	models_index_name = f"index/models-{sha256(models_index)}.json"
	write(out_dir, models_index_name, models_index)

	manifest = {
		"format": MANIFEST_FORMAT,
		"schema": schema_version(),
		"commit": commit,
		"generated": datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
		"data": {
			"index": data_index_name,
			"files": len(files),
			"bytes": sum(entry["size"] for entry in files),
			"pack": pack_name,
			"packBytes": len(pack),
		},
		"images": {
			"index": images_index_name,
			"count": len(photos),
			"bytes": sum(image["size"] + image.get("dark", {}).get("size", 0) for image in photos),
		},
		"models": {
			"index": models_index_name,
			"count": len(model_files),
			"bytes": sum(model["size"] for model in model_files),
		},
		"collections": collection_summaries(files, photos, model_files),
	}
	write(out_dir, "manifest.json", json.dumps(manifest, indent="\t").encode() + b"\n")

	print(f"{len(files)} data files ({manifest['data']['bytes']:,} bytes), pack {len(pack):,} bytes")
	print(f"{len(photos)} photos ({manifest['images']['bytes']:,} bytes), {made} new thumbnails")
	print(f"{len(model_files)} 3D models ({manifest['models']['bytes']:,} bytes)")
	print(f"{new_objects} new objects to upload ({new_bytes:,} bytes)")
	print(f"index sizes: data {len(data_index):,}, images {len(images_index):,}, models {len(models_index):,}")


if __name__ == "__main__":
	main()
