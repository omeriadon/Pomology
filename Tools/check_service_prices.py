"""Reports service prices whose quote no longer appears on the page it came from, so stale prices get noticed.

Usage: python3 Tools/check_service_prices.py [id ...]     (no ids checks every service)
Unlike check_quotes.py, which this borrows from, it downloads every page afresh each time.
"""
import json
import sys
import tempfile
from collections import defaultdict
from pathlib import Path

import check_quotes


def main():
	wanted = set(sys.argv[1:])
	pages = defaultdict(list)
	for file in sorted((check_quotes.ROOT / "Assets" / "Data" / "Services").glob("*.json")):
		record = json.loads(file.read_text(encoding="utf-8"))
		if wanted and record["id"] not in wanted:
			continue
		for plan in record["plans"]:
			for price in plan["prices"]:
				for e in price.get("evidence", []):
					pages[record["sources"][e["source"]]["url"]].append((record["id"], plan["id"], e["quote"]))
	missing, unread = [], []
	with tempfile.TemporaryDirectory() as fresh:
		# An empty cache of its own, so every page is read again.
		check_quotes.CACHE = Path(fresh)
		check_quotes.download_all(pages)
		for url, quotes in pages.items():
			# download_all gives up on a site that keeps failing, so those pages aren't tried again here.
			saved = check_quotes.CACHE / check_quotes.hashlib.sha256(url.encode()).hexdigest()
			text = check_quotes.page_text(url) if saved.exists() else None
			if text is None:
				unread.append(url)
				continue
			missing += [(name, plan, quote, url) for name, plan, quote in quotes if check_quotes.simplify(quote) not in text]
	for name, plan, quote, url in missing:
		print(f"CHANGED  {name} {plan}: \"{quote}\" isn't on {url}")
	for url in unread:
		print(f"couldn't read, check by hand: {url}")
	print(f"{sum(map(len, pages.values()))} price quotes on {len(pages)} pages, {len(missing)} no longer there, {len(unread)} pages unread")
	sys.exit(1 if missing or unread else 0)


if __name__ == "__main__":
	main()
