#!/usr/bin/env python3
"""Builds what the app downloads its catalogue and photos from, for the Cloudflare R2 bucket.

The app ships with no data and no photos. It reads `manifest.json` from the bucket and downloads
only what changed since it last looked:

- `manifest.json` is tiny, so a check with nothing new costs one small request.
- `index/data-<sha256>.json` lists every data file with its git blob hash. The app compares it with
  what it already has, so the difference is exactly the files to fetch.
- `pack/<sha256>.bin` is every data file in one deflated file, for a first launch or a big change.
- `index/images-<sha256>.json` maps every photo's asset name to its hash.
- `objects/<git blob hash>` is one data file or full photo.
- `thumbs/<git blob hash>.heic` is a small copy of a large photo, for lists and grids.

Everything but the manifest is named after its own hash, so it never changes once uploaded and can
be cached forever. The output holds only files the bucket doesn't have yet, judged from the
manifest it serves now, so a push uploads only what changed.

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
DARK_SUFFIX = "~dark"
SWIFT_CONSTANTS = "Pomology/Support/Remote/RemoteCatalogue.swift"
IMAGE_EXTENSIONS = (".heic", ".jpg", ".jpeg", ".png")
# Lists and grids never draw a photo wider than this many pixels, so they use a copy this size.
THUMB_PIXELS = 640
# A photo smaller than this is already quick to fetch, so it gets no copy.
THUMB_MIN_BYTES = 120_000
MANIFEST_FORMAT = 2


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


def data_files() -> list[dict]:
	files = []
	for folder, _, names in os.walk(os.path.join(ROOT, DATA_DIR)):
		for name in names:
			if not name.endswith(".json"):
				continue
			path = os.path.relpath(os.path.join(folder, name), ROOT)
			data = read(path)
			files.append({"path": path, "hash": git_blob_hash(data), "size": len(data)})
	files.sort(key=lambda entry: entry["path"])
	names = [os.path.basename(entry["path"]) for entry in files]
	duplicates = {name for name in names if names.count(name) > 1}
	if duplicates:
		sys.exit(f"Data file names must be unique, as the app keys files by name: {sorted(duplicates)}")
	return files


def build_pack(files: list[dict]) -> bytes:
	"""One header line of JSON, then every file's bytes back to back, deflated without a wrapper."""
	offset = 0
	entries = []
	blobs = []
	for entry in files:
		data = read(entry["path"])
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
		entry = {"asset": asset, **file_entry(path)}
		if asset in darks:
			entry["dark"] = file_entry(darks[asset])
		result.append(entry)
	return result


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
	try:
		with urllib.request.urlopen(f"{base.rstrip('/')}/{path}", timeout=30) as response:
			return json.load(response)
	except urllib.error.HTTPError as error:
		if error.code in (403, 404):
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
	return objects, thumbs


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

	def add_object(entry: dict) -> None:
		nonlocal new_objects, new_bytes
		if entry["hash"] in uploaded:
			return
		uploaded.add(entry["hash"])
		shutil.copyfile(os.path.join(ROOT, entry["path"]), os.path.join(out_dir, "objects", entry["hash"]))
		new_objects += 1
		new_bytes += entry["size"]

	files = data_files()
	for entry in files:
		add_object(entry)
	data_index = json.dumps({"commit": commit, "files": files}, separators=(",", ":"), sort_keys=True).encode()
	data_index_name = f"index/data-{sha256(data_index)}.json"
	write(out_dir, data_index_name, data_index)

	pack = build_pack(files)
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
	}
	write(out_dir, "manifest.json", json.dumps(manifest, indent="\t").encode() + b"\n")

	print(f"{len(files)} data files ({manifest['data']['bytes']:,} bytes), pack {len(pack):,} bytes")
	print(f"{len(photos)} photos ({manifest['images']['bytes']:,} bytes), {made} new thumbnails")
	print(f"{new_objects} new objects to upload ({new_bytes:,} bytes)")
	print(f"index sizes: data {len(data_index):,}, images {len(images_index):,}")


if __name__ == "__main__":
	main()
