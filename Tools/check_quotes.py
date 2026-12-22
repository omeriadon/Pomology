"""Checks that every quote in the catalogue really appears on the page it cites.

Usage: python3 Tools/check_quotes.py [id ...]     (no ids checks everything)
       python3 Tools/check_quotes.py --read <url>  (prints a page's text, for finding quotes)
Pages are downloaded once, slowly, and kept in .cache/pages, which isn't committed.
Different sites are read at the same time, but each site only gets one request at a time, even from several copies of this script.
"""
import fcntl
import hashlib
import html
import json
import os
import re
import subprocess
import sys
import time
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / ".cache" / "pages"
HYPHENS = dict.fromkeys(map(ord, "‐‑‒–—−"), "-")
QUOTES = {ord("‘"): "'", ord("’"): "'", ord("“"): '"', ord("”"): '"'}


def simplify(text):
	"""Ignores differences nobody can see, such as hyphen types, spacing and footnote marks."""
	return re.sub(r"\s+", "", text.translate(HYPHENS).translate(QUOTES)).lower()


def download(url):
	"""The page's bytes, from the cache or the site, or None if it can't be read. Only one copy of this script reads a site at a time."""
	path = CACHE / hashlib.sha256(url.encode()).hexdigest()
	if path.exists():
		return path.read_bytes()
	CACHE.mkdir(parents=True, exist_ok=True)
	host = urlparse(url).hostname or "unknown"
	with open(CACHE / f"{host}.lock", "w") as lock:
		fcntl.flock(lock, fcntl.LOCK_EX)
		if not path.exists():
			partial = path.with_suffix(f".{os.getpid()}")
			result = subprocess.run(["curl", "-sfL", "-m", "40", "-A", "Mozilla/5.0", "-o", str(partial), "--", url])
			time.sleep(4 if host == "support.apple.com" else 1)
			if result.returncode:
				partial.unlink(missing_ok=True)
				return None
			partial.rename(path)
	return path.read_bytes()


def readable(data):
	source = re.sub(r"(?s)<(script|style)\b.*?</\1>", " ", data.decode("utf-8", "ignore"))
	return re.sub(r"\s*\n\s*", "\n", re.sub(r"[ \t\r\xa0]+", " ", html.unescape(re.sub(r"<[^>]+>", "\n", source)))).strip()


def page_text(url):
	"""The page's text with and without footnote numbers, or None if it can't be read."""
	data = download(url)
	if data is None or data.startswith(b"%PDF"):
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


def download_all(urls):
	"""Reads every page once. A site that fails five times in a row is left alone, and its other pages are reported as unread."""
	sites = defaultdict(list)
	for url in sorted(urls):
		if not (CACHE / hashlib.sha256(url.encode()).hexdigest()).exists():
			sites[urlparse(url).hostname].append(url)

	def read_site(pages):
		failures = 0
		for url in pages:
			failures = 0 if download(url) is not None else failures + 1
			if failures == 5:
				return

	with ThreadPoolExecutor(24) as pool:
		list(pool.map(read_site, sites.values()))


def check_page(job):
	"""The quotes that aren't on one page, or None if the page couldn't be read."""
	url, quotes = job
	if not (CACHE / hashlib.sha256(url.encode()).hexdigest()).exists():
		return None
	text = page_text(url)
	if text is None:
		return None
	return [q for q in quotes if simplify(re.sub(r"^\(blank\)\s*", "", q[2])) not in text]


def main():
	if sys.argv[1:2] == ["--read"]:
		data = download(sys.argv[2])
		if data is None or data.startswith(b"%PDF"):
			sys.exit("couldn't read that page")
		print(readable(data))
		return
	wanted, missing, unread, checked = set(sys.argv[1:]), [], set(), 0
	pages = defaultdict(list)
	for file in sorted((ROOT / "Assets" / "Data").rglob("*.json")):
		record = json.loads(file.read_text(encoding="utf-8"))
		if record.get("kind") == "properties":
			continue
		if wanted and record.get("id") not in wanted:
			continue
		for where, e in evidence_in(record):
			pages[record["sources"][e["source"]]["url"]].append((record["id"], where, e["quote"], e["source"]))
	download_all(pages)
	with ProcessPoolExecutor(4) as pool:
		for (url, quotes), result in zip(pages.items(), pool.map(check_page, pages.items(), chunksize=8)):
			if result is None:
				unread.update((quote[0], url) for quote in quotes)
				continue
			checked += len(quotes)
			missing += result
	for name, where, quote, source in sorted(missing):
		print(f"NOT FOUND  {name} {where}: \"{quote}\" ({source})")
	for name, url in sorted(unread):
		print(f"couldn't read, check by hand: {name} {url}")
	print(f"{checked} quotes checked, {len(missing)} not found")
	sys.exit(1 if missing else 0)


if __name__ == "__main__":
	main()
