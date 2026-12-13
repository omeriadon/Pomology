"""Prints one device's column from Apple's compare page, including blank rows.

Usage: python3 Tools/compare_column.py "iPhone 14"
The start of the name picks the page: iPad, Mac (MacBook, iMac, Mac mini), Apple Watch, AirPods or iPhone.
Each page is downloaded once and kept in .cache/, which isn't committed.
"""
import re
import sys
import urllib.request
from html.parser import HTMLParser
from pathlib import Path

CACHE_DIR = Path(__file__).resolve().parent.parent / ".cache"
PLAIN = {0x2010: "-", 0x2011: "-", 0x2012: "-", 0x2013: "-", 0xA0: " "}
VOID = {"br", "img", "meta", "link", "input", "hr", "source", "wbr"}


class Node:
	def __init__(self, tag, attrs):
		self.tag, self.attrs, self.children = tag, dict(attrs), []

	@property
	def elements(self):
		return [c for c in self.children if isinstance(c, Node)]

	def text(self):
		if self.tag in ("sup", "script", "style"):
			return ""
		joined = "".join(c if isinstance(c, str) else " " + c.text() for c in self.children)
		return re.sub(r"\s+", " ", joined).strip()

	def find(self, test):
		for child in self.elements:
			if test(child):
				yield child
			else:
				yield from child.find(test)


class Tree(HTMLParser):
	def __init__(self):
		super().__init__()
		self.root = Node("root", [])
		self.stack = [self.root]

	def handle_starttag(self, tag, attrs):
		node = Node(tag, attrs)
		self.stack[-1].children.append(node)
		if tag not in VOID:
			self.stack.append(node)

	def handle_startendtag(self, tag, attrs):
		self.stack[-1].children.append(Node(tag, attrs))

	def handle_endtag(self, tag):
		for i in range(len(self.stack) - 1, 0, -1):
			if self.stack[i].tag == tag:
				del self.stack[i:]
				break

	def handle_data(self, data):
		self.stack[-1].children.append(data)


def cell_text(cell):
	parts = [c.text() for c in cell.elements if c.attrs.get("data-type") == "featureItems"]
	return "; ".join(p for p in parts if p) if parts else cell.text()


def main():
	if len(sys.argv) != 2:
		sys.exit(__doc__)
	prefixes = {"iPad": "ipad", "Mac": "mac", "iMac": "mac", "Apple Watch": "watch", "AirPods": "airpods"}
	category = next((page for prefix, page in prefixes.items() if sys.argv[1].startswith(prefix)), "iphone")
	url = f"https://www.apple.com/au/{category}/compare/"
	cache = CACHE_DIR / f"{category}-compare.html"
	if not cache.exists():
		CACHE_DIR.mkdir(exist_ok=True)
		with urllib.request.urlopen(url, timeout=30) as response:
			cache.write_bytes(response.read())
	tree = Tree()
	tree.feed(cache.read_text(encoding="utf-8"))
	table = next(tree.root.find(lambda n: n.attrs.get("id") == "backport-data"), None)
	if table is None:
		sys.exit("Apple changed the page, so this script needs updating.")
	rows = list(table.find(lambda n: "backport-row" in (n.attrs.get("class") or "").split()))
	names = [c.text() for c in rows[0].elements][2:]
	# The iPad and Mac pages each have one price or buy row with an extra cell. Those rows are left out.
	uneven = [r for r in rows if len(r.elements) != len(names) + 2]
	if len(uneven) > 2:
		sys.exit("The rows don't line up any more, so this script can't be trusted.")
	# Apple writes some names with non-breaking hyphens and spaces, which nobody can type.
	plain = [n.translate(PLAIN) for n in names]
	wanted = sys.argv[1].translate(PLAIN)
	if wanted not in plain:
		sys.exit("Not found. Choose from: " + ", ".join(plain))
	column = plain.index(wanted) + 2
	section = ""
	for number, row in enumerate(rows):
		cells = row.elements
		section = cells[0].text() or section
		if row in uneven:
			print(f"{number:>3} [{section}] (left out: this row's cells don't line up)")
			continue
		value = cell_text(cells[column])
		# For blank cells, show what the row is about using another phone's text.
		other = next((t for t in map(cell_text, cells[2:]) if t), "")
		if not other:
			continue
		label = " / ".join(x for x in (section, cells[1].text()) if x)
		print(f"{number:>3} [{label}] " + (value if value else f"(blank; others say: {other[:110]})"))


if __name__ == "__main__":
	main()
