#!/usr/bin/env python3
"""Builds the files the app downloads its catalogue and photos from.

The app ships with a snapshot of the data and no photos. It then reads `manifest.json`
from the repo's `data` branch, and downloads only what changed since it last looked:

- `manifest.json` is tiny, so a check with nothing new costs one small request.
- `index/data-<sha256>.json` lists every data file with its git blob hash. The app hashes what it
  already has the same way, so the difference is exactly the files to fetch.
- `pack/<sha256>.bin` is every data file in one deflated file, for when so much changed
  that one download beats many.
- `index/images-<sha256>.json` maps every photo's asset name to its file and hash.
- `thumbs/<blob hash>.heic` is a small copy of each large photo, for lists and grids.

Data files and full photos are fetched from `raw.githubusercontent.com` at the commit the manifest
names, so they never change under the app. Everything else is named after its own hash.

Run: python3 Tools/publish_remote.py <out dir> [--previous <old data branch checkout>] [--commit <sha>]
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
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = "Pomology/Data"
ASSET_PACKAGES = "PomologyAssets/Sources"
CATALOGUE = "Special/Assets.xcassets"
SWIFT_CONSTANTS = "Pomology/Support/Remote/RemoteCatalogue.swift"
IMAGE_EXTENSIONS = (".heic", ".jpg", ".jpeg", ".png")
# Lists and grids never draw a photo wider than this many pixels, so they use a copy this size.
THUMB_PIXELS = 640
# A photo smaller than this is already quick to fetch, so it gets no copy.
THUMB_MIN_BYTES = 120_000
MANIFEST_FORMAT = 1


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
	return {"path": path, "hash": git_blob_hash(data), "size": len(data)}


def package_images() -> list[dict]:
	"""Photos in `PomologyAssets`, named by their path inside their target, without the extension."""
	images = []
	base = os.path.join(ROOT, ASSET_PACKAGES)
	for target in sorted(os.listdir(base)):
		target_dir = os.path.join(base, target)
		if not os.path.isdir(target_dir):
			continue
		for folder, _, names in os.walk(target_dir):
			for name in names:
				stem, extension = os.path.splitext(name)
				if extension.lower() not in IMAGE_EXTENSIONS:
					continue
				path = os.path.relpath(os.path.join(folder, name), ROOT)
				asset = os.path.relpath(os.path.join(folder, stem), target_dir)
				images.append({"asset": asset, **file_entry(path)})
	return images


def catalogue_images() -> list[dict]:
	"""Imagesets in the main asset catalogue. A dark appearance, where there is one, comes as `dark`."""
	images = []
	base = os.path.join(ROOT, CATALOGUE)
	for folder, _, names in os.walk(base):
		if not folder.endswith(".imageset") or "Contents.json" not in names:
			continue
		with open(os.path.join(folder, "Contents.json")) as handle:
			contents = json.load(handle)
		light = None
		dark = None
		for image in contents.get("images", []):
			filename = image.get("filename")
			if not filename:
				continue
			is_dark = any(item.get("value") == "dark" for item in image.get("appearances", []))
			if is_dark:
				dark = dark or filename
			else:
				light = light or filename
		if not light:
			continue
		asset = os.path.relpath(folder, base)[: -len(".imageset")]
		entry = {"asset": asset, **file_entry(os.path.relpath(os.path.join(folder, light), ROOT))}
		if dark:
			entry["dark"] = file_entry(os.path.relpath(os.path.join(folder, dark), ROOT))
		images.append(entry)
	return images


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


def make_thumb(file: dict, out_dir: str, previous_dir: str | None, previous: dict) -> str | None:
	"""Reuses the last run's answer for a photo it has seen, so only new photos cost time."""
	blob = file["hash"]
	if blob in previous:
		known = previous[blob]
		if known is None:
			return None
		source = os.path.join(previous_dir, "thumbs", f"{known}.heic") if previous_dir else None
		if source and os.path.exists(source):
			shutil.copyfile(source, os.path.join(out_dir, "thumbs", f"{known}.heic"))
			return known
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


def previous_thumbs(previous_dir: str | None) -> dict:
	"""Blob hash to its thumbnail, or None when the last run decided it needs none."""
	if not previous_dir:
		return {}
	manifest_path = os.path.join(previous_dir, "manifest.json")
	if not os.path.exists(manifest_path):
		return {}
	with open(manifest_path) as handle:
		manifest = json.load(handle)
	index_path = os.path.join(previous_dir, manifest["images"]["index"])
	if not os.path.exists(index_path):
		return {}
	with open(index_path) as handle:
		index = json.load(handle)
	known = {}
	for image in index["images"]:
		for file in [image, image.get("dark")]:
			if file:
				known[file["hash"]] = file.get("thumb")
	return known


def write(out_dir: str, path: str, data: bytes) -> None:
	target = os.path.join(out_dir, path)
	os.makedirs(os.path.dirname(target), exist_ok=True)
	with open(target, "wb") as handle:
		handle.write(data)


def main() -> None:
	parser = argparse.ArgumentParser()
	parser.add_argument("out")
	parser.add_argument("--previous", help="a checkout of the current data branch, to reuse its thumbnails")
	parser.add_argument("--commit", help="the commit the data comes from (default: HEAD)")
	args = parser.parse_args()

	commit = args.commit or subprocess.run(["git", "-C", ROOT, "rev-parse", "HEAD"], capture_output=True, text=True, check=True).stdout.strip()
	out_dir = os.path.abspath(args.out)
	if os.path.exists(out_dir):
		shutil.rmtree(out_dir)
	os.makedirs(os.path.join(out_dir, "thumbs"))

	files = data_files()
	data_index = json.dumps({"commit": commit, "files": files}, separators=(",", ":"), sort_keys=True).encode()
	data_index_name = f"index/data-{sha256(data_index)}.json"
	write(out_dir, data_index_name, data_index)

	pack = build_pack(files)
	pack_name = f"pack/{sha256(pack)}.bin"
	write(out_dir, pack_name, pack)

	previous = previous_thumbs(args.previous)
	# A photo in `PomologyAssets` wins over an imageset of the same name, as it does in the app.
	images = package_images()
	taken = {image["asset"] for image in images}
	images += [image for image in catalogue_images() if image["asset"] not in taken]
	made = 0
	for image in images:
		for file in [image, image.get("dark")]:
			if not file:
				continue
			thumb = make_thumb(file, out_dir, args.previous, previous)
			if thumb:
				file["thumb"] = thumb
				made += 1
	images.sort(key=lambda image: image["asset"])
	images_index = json.dumps({"commit": commit, "images": images}, separators=(",", ":"), sort_keys=True).encode()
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
			"count": len(images),
			"bytes": sum(image["size"] + image.get("dark", {}).get("size", 0) for image in images),
		},
	}
	write(out_dir, "manifest.json", json.dumps(manifest, indent="\t").encode() + b"\n")
	write(out_dir, "README.md", b"Made by Tools/publish_remote.py on every push to main. Don't edit by hand.\n")

	print(f"{len(files)} data files ({manifest['data']['bytes']:,} bytes), pack {len(pack):,} bytes")
	print(f"{len(images)} photos ({manifest['images']['bytes']:,} bytes), {made} thumbnails")
	print(f"index sizes: data {len(data_index):,}, images {len(images_index):,}")


if __name__ == "__main__":
	main()
