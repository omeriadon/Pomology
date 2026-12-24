#!/usr/bin/env python3
"""Lists the files in the R2 bucket that the current manifest doesn't use, so they can be deleted.

Publishing never deletes anything, so a photo that's been withheld is still downloadable by anyone with its address
until this has run. Everything it lists can be uploaded again by publishing, as long as the originals are in git.

Run: python3 Tools/prune_remote.py <public bucket URL> <file listing every key, one a line>
Prints the unused keys, one a line. It deletes nothing itself: `.github/workflows/prune-data.yml` does that.
"""

import sys

from publish_remote import MANIFEST_FORMAT, fetch_json


def used_keys(base: str) -> set[str]:
	manifest = fetch_json(base, "manifest.json")
	if not manifest or manifest.get("format") != MANIFEST_FORMAT:
		sys.exit("Couldn't read the bucket's manifest, so nothing is safe to delete")
	keys = {"manifest.json", manifest["data"]["pack"]}

	def index(name: str) -> dict:
		keys.add(manifest[name]["index"])
		found = fetch_json(base, manifest[name]["index"])
		if found is None:
			sys.exit(f"The {name} index is missing, so nothing is safe to delete")
		return found

	keys.update(f"objects/{file['hash']}" for file in index("data")["files"])
	for image in index("images")["images"]:
		for file in (image, image.get("dark")):
			if file:
				keys.add(f"objects/{file['hash']}")
				if file.get("thumb"):
					keys.add(f"thumbs/{file['thumb']}.heic")
	if "models" in manifest:
		keys.update(f"objects/{model['hash']}" for model in index("models")["models"])
	return keys


def main() -> None:
	base, listing = sys.argv[1:]
	with open(listing, encoding="utf-8") as handle:
		present = {line.strip() for line in handle if line.strip()}
	used = used_keys(base)
	missing = used - present
	if missing:
		sys.exit(f"{len(missing)} files the manifest needs aren't in the listing, so it's incomplete. Nothing is safe to delete")
	# Only the kinds of file publishing makes. Anything else in the bucket was put there by hand.
	unused = sorted(key for key in present - used if key.split("/")[0] in ("objects", "thumbs", "index", "pack"))
	print("\n".join(unused))
	print(f"{len(present)} files, {len(used)} in use, {len(unused)} unused", file=sys.stderr)


if __name__ == "__main__":
	main()
