"""Checks that every quote in the catalogue really appears on the page it cites.

Usage: python3 Tools/check_quotes.py [id ...]     (no ids checks everything)
Pages are downloaded once, slowly, and kept in .cache/pages, which isn't committed.
"""
import hashlib
import html
import json
import re
import subprocess
import sys
import time
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / ".cache" / "pages"
HYPHENS = dict.fromkeys(map(ord, "‐‑‒–—−"), "-")
QUOTES = {ord("‘"): "'", ord("’"): "'", ord("“"): '"', ord("”"): '"'}


def simplify(text):
	"""Ignores differences nobody can see, such as hyphen types, spacing and footnote marks."""
	return re.sub(r"\s+", "", text.translate(HYPHENS).translate(QUOTES)).lower()


def page_text(url):
	"""The page's text with and without footnote numbers, or None if it can't be read."""
	path = CACHE / hashlib.sha256(url.encode()).hexdigest()
	if not path.exists():
		CACHE.mkdir(parents=True, exist_ok=True)
		result = subprocess.run(["curl", "-sfL", "-m", "40", "-A", "Mozilla/5.0", "-o", str(path), "--", url])
		time.sleep(4 if urlparse(url).hostname == "support.apple.com" else 1)
		if result.returncode:
			path.unlink(missing_ok=True)
			return None
	data = path.read_bytes()
	if data.startswith(b"%PDF"):
		return None
	source = re.sub(r"(?s)<(script|style)\b.*?</\1>", " ", data.decode("utf-8", "ignore"))
	without_notes = re.sub(r"(?s)<sup\b.*?</sup>", " ", source)
	return "\n".join(simplify(html.unescape(re.sub(r"<[^>]+>", " ", s))) for s in (source, without_notes))


def evidence_in(value, path=""):
	if isinstance(value, dict):
		for e in value.get("evidence") or []:
			yield path, e
		for key, child in value.items():
			if key != "evidence":
				yield from evidence_in(child, f"{path}.{key}" if path else key)
	elif isinstance(value, list):
		for index, child in enumerate(value):
			label = child.get("id", index) if isinstance(child, dict) else index
			yield from evidence_in(child, f"{path}.{label}")


def main():
	wanted, missing, unread, checked = set(sys.argv[1:]), 0, set(), 0
	for file in sorted((ROOT / "Assets" / "Data").rglob("*.json")):
		record = json.loads(file.read_text(encoding="utf-8"))
		if record.get("kind") == "properties":
			continue
		if wanted and record.get("id") not in wanted:
			continue
		for where, e in evidence_in(record):
			url = record["sources"][e["source"]]["url"]
			text = page_text(url)
			if text is None:
				unread.add((record["id"], url))
				continue
			checked += 1
			quote = re.sub(r"^\(blank\)\s*", "", e["quote"])
			if simplify(quote) not in text:
				print(f"NOT FOUND  {record['id']} {where}: \"{e['quote']}\" ({e['source']})")
				missing += 1
	for name, url in sorted(unread):
		print(f"couldn't read, check by hand: {name} {url}")
	print(f"{checked} quotes checked, {missing} not found")
	sys.exit(1 if missing else 0)


if __name__ == "__main__":
	main()
