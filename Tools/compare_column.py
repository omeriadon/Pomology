"""Prints one iPhone's or iPad's column from Apple's compare page, including blank rows.

Usage: python3 Tools/compare_column.py "iPhone 14"
Names that start with "iPad" use the iPad compare page.
Each page is downloaded once and kept in .cache/, which isn't committed.
"""
import re
import sys
import urllib.request
from html.parser import HTMLParser
from pathlib import Path

CACHE_DIR = Path(__file__).resolve().parent.parent / ".cache"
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
	category = "ipad" if sys.argv[1].startswith("iPad") else "iphone"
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
	if any(len(r.elements) != len(names) + 2 for r in rows):
		sys.exit("The rows don't line up any more, so this script can't be trusted.")
	if sys.argv[1] not in names:
		sys.exit("Not found. Choose from: " + ", ".join(names))
	column = names.index(sys.argv[1]) + 2
	section = ""
	for number, row in enumerate(rows):
		cells = row.elements
		section = cells[0].text() or section
		value = cell_text(cells[column])
		# For blank cells, show what the row is about using another phone's text.
		other = next((t for t in map(cell_text, cells[2:]) if t), "")
		if not other:
			continue
		label = " / ".join(x for x in (section, cells[1].text()) if x)
		print(f"{number:>3} [{label}] " + (value if value else f"(blank; others say: {other[:110]})"))


if __name__ == "__main__":
	main()
