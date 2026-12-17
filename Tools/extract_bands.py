# /// script
# requires-python = ">=3.11"
# dependencies = ["pymupdf==1.28.0", "pillow==12.3.0"]
# ///
"""Reads the Bandbreite chart PDF into band parts and imagesets.

Usage: uv run Tools/extract_bands.py <chart.pdf>

Everything on the page has to be used, or ignored for a stated reason. Anything this script
doesn't recognise is an error, and nothing is written. The PDF is never committed.
"""
import hashlib
import io
import json
import os
import re
import shutil
import sys
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path

import pymupdf
from PIL import Image, ImageChops, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
PARTS = ROOT / "Pomology" / "Data" / "Parts"
BANDS = ROOT / "PomologyAssets" / "Sources" / "WatchBandsAssets" / "Assets.xcassets" / "Devices" / "Watch" / "Bands"
CHART = BANDS / "Chart"
ASSET_PREFIX = "Devices/Watch/Bands/Chart"
CHECKED = "2026-12-14"  # The day the chart was read.

# Apple's part numbers, and Hermès' own references.
MODEL = r"H[0-9A-Z]{10}|[A-Z0-9]{5}t?"
SEASONS = ["Spring", "Summer", "Fall", "Winter"]
FOOTNOTE = "*Bands/colors were introduced exclusively in Hermès retail store and/or on Hermès store online."
TITLE = "Bandbreite — Every Apple Watch Band"

# Badges, told apart by the exact drawing commands of their shapes, so their size doesn't matter.
# A shape that isn't listed stops the script.
SYMBOLS = {
	"048f7a86a3": "carbon-neutral",
	"8596b40099": "carbon-neutral",
	"665c69fc11": "apple-watch-edition-series-2",
	"d0a36bdc09": "apple-watch-edition-series-3",
	"086412eff6": "apple-watch-edition-series-5",
	"4efc15676d": "watch-outline-with-extra-strap-and-clock",
	"77851986e7": "watch-outline-with-clock",
	"92796dee55": "watch-outline",
	"eccea3203b": "watch-outline-with-extra-strap",
	"6856a9294e": "star",
	"716faa15ff": "squiggle",
	"b12c5aab17": "circled-plus",
	"ad71f6fa5e": "nike-swoosh",
	"3973294b58": "nikelab",
	"6d7c003b33": "nikelab",
	"8ce1617c93": "nikelab",
	"9b554d6130": "nikelab",
	"b7d046ca94": "nikelab",
	"f1530baa80": "nikelab",
	"59b76d823d": "nikelab",
	"ee349b0d87": "nikelab",
	"d376ecba81": "award",
	"d3f8b92cc4": "product-red",
	"e01dc486db": "product-red",
	"e7df4b2f17": "pride-circle",
	"f896b74088": "pride-circle",
	"f8c3b20c57": "hermes-logo",
}
PLACEHOLDERS = {"8fc4ed2987"}
WORDMARKS = {
	"f28c4d4ba6": ("Apple Watch", "apple"),
	"024d66f710": ("Apple Watch Edition", "apple"),
	"5f6be77cb9": ("Apple Watch | Nike", "nike"),
	"7738d62543": ("Apple Watch | Hermès", "hermes"),
}


class Failures:
	def __init__(self):
		self.messages = []

	def __call__(self, message, first=False):
		self.messages.insert(0 if first else len(self.messages), message)

	def stop(self):
		if not self.messages:
			return
		for message in self.messages[:60]:
			print(f"ERROR  {message}", file=sys.stderr)
		sys.exit(f"{len(self.messages)} errors. Nothing was written.")


fail = Failures()


def centre(rect):
	return pymupdf.Point((rect.x0 + rect.x1) / 2, (rect.y0 + rect.y1) / 2)


def clean(text):
	return re.sub(r"\s+", " ", text.replace("­", "")).strip()


def paragraph(lines):
	"""Joins typeset lines, putting back words the typesetter split."""
	text = ""
	for line in (clean(line) for line in lines):
		if text.endswith("-") and line[:1].islower():
			text = text[:-1] + line
		else:
			text = f"{text} {line}".strip()
	return text


def slug(text):
	text = unicodedata.normalize("NFKD", text.replace("(RED)", " red").replace("‑", "-"))
	return re.sub(r"[^a-z0-9]+", "-", text.encode("ascii", "ignore").decode().lower()).strip("-")


def visible_drawings(page):
	"""Every path with the part of it that shows. The page hides some artwork behind clipping paths."""
	clips, shown = [], []
	for drawing in page.get_drawings(extended=True):
		level = drawing["level"]
		while clips and clips[-1][0] >= level:
			clips.pop()
		if drawing["type"] == "clip":
			clips.append((level, pymupdf.Rect(drawing["scissor"])))
		elif drawing["type"] != "group":
			visible = pymupdf.Rect(drawing["rect"])
			for _, clip in clips:
				if not clip.intersects(visible + (-0.01, -0.01, 0.01, 0.01)):
					visible = None
					break
				visible &= clip
			# An outline clipped on all four sides only leaves its empty middle.
			r = drawing["rect"]
			if visible is not None and drawing["type"] == "s" and visible.x0 > r.x0 + 1 and visible.y0 > r.y0 + 1 and visible.x1 < r.x1 - 1 and visible.y1 < r.y1 - 1:
				visible = None
			shown.append((drawing, visible))
	return shown


def cluster(items, gap):
	"""Groups shapes that touch, or nearly do."""
	boxes = [[pymupdf.Rect(v), [(d, v)]] for d, v in items]
	merged = True
	while merged:
		merged = False
		for i in range(len(boxes)):
			for j in range(len(boxes) - 1, i, -1):
				a, b = boxes[i][0], boxes[j][0]
				if a.x0 - gap <= b.x1 and b.x0 - gap <= a.x1 and a.y0 - gap <= b.y1 and b.y0 - gap <= a.y1:
					boxes[i][0] = a | b
					boxes[i][1] += boxes.pop(j)[1]
					merged = True
	return boxes


def colour_of(drawing):
	return tuple(round(c, 2) for c in (drawing.get("fill") or drawing.get("color") or ()))


def signature(drawings):
	box = pymupdf.Rect(drawings[0][1])
	for _, visible in drawings[1:]:
		box |= visible
	shapes = sorted(f"{d['type']}:{''.join(item[0] for item in d['items'])}" for d, _ in drawings)
	# The size too: some artwork is a plain rectangle cut to shape by a clipping path.
	return hashlib.sha1(f"{';'.join(shapes)};{round(box.width)}x{round(box.height)}".encode()).hexdigest()[:10]


def hex_colour(colour):
	return "#" + "".join(f"{round(c * 255):02X}" for c in colour)


def read_spans(page):
	spans = []
	for block in page.get_text("dict")["blocks"]:
		if block["type"]:
			continue
		for line in block["lines"]:
			for span in line["spans"]:
				if clean(span["text"]):
					spans.append({"text": span["text"], "rect": pymupdf.Rect(span["bbox"]), "size": round(span["size"], 1), "font": span["font"], "colour": span["color"], "used": None})
	return spans


def use(span, reason):
	if span["used"]:
		fail(f"text {span['text']!r} at {span['rect']} is used twice: {span['used']} and {reason}")
	span["used"] = reason


def rows_of(spans):
	"""Spans joined into the lines a reader sees, left to right."""
	bands = []
	for span in sorted(spans, key=lambda s: s["rect"].y1):
		if bands and span["rect"].y1 - bands[-1][-1]["rect"].y1 < 2:
			bands[-1].append(span)
		else:
			bands.append([span])
	lines = []
	for band in bands:
		start = len(lines)
		for span in sorted(band, key=lambda s: s["rect"].x0):
			if len(lines) > start and -1 < span["rect"].x0 - lines[-1][-1]["rect"].x1 < 5:
				lines[-1].append(span)
			else:
				lines.append([span])
	return lines


def line_text(line):
	return clean("".join(s["text"] for s in line))


def orientation(transform):
	"""The lossless flip or quarter turn that shows an image the way the page does."""
	a, b, c, d = transform[:4]
	T = Image.Transpose
	if abs(b) < 1e-3 and abs(c) < 1e-3:
		return {(True, True): None, (False, True): T.FLIP_LEFT_RIGHT, (True, False): T.FLIP_TOP_BOTTOM, (False, False): T.ROTATE_180}[(a > 0, d > 0)]
	if abs(a) < 1e-3 and abs(d) < 1e-3:
		return {(True, False): T.ROTATE_270, (False, True): T.ROTATE_90, (True, True): T.TRANSPOSE, (False, False): T.TRANSVERSE}[(b > 0, c > 0)]
	raise ValueError(f"image is skewed: {transform}")


def extract_image(document, info):
	"""The embedded image at its own resolution. Untouched JPEG bytes when nothing has to change."""
	raw = document.extract_image(info["xref"])
	turn = orientation(info["transform"])
	if raw["ext"] == "jpeg" and not raw["smask"] and turn is None and raw["colorspace"] == 3:
		return raw["image"], "jpg", Image.open(io.BytesIO(raw["image"])).convert("RGBA")
	pixmap = pymupdf.Pixmap(document, info["xref"])
	if pixmap.colorspace and pixmap.colorspace.n != 3:
		pixmap = pymupdf.Pixmap(pymupdf.csRGB, pixmap)
	if raw["smask"]:
		pixmap = pymupdf.Pixmap(pixmap, pymupdf.Pixmap(document, raw["smask"]))
	image = Image.open(io.BytesIO(pixmap.tobytes("png")))
	image = image.convert("RGBA" if raw["smask"] else "RGB")
	if turn is not None:
		image = image.transpose(turn)
	data = io.BytesIO()
	image.save(data, "PNG")
	return data.getvalue(), "png", image.convert("RGBA")


def check_render(page, card, info, image, covered, zoom=2):
	"""Compares what was extracted with the page itself, so a wrong flip, mask or colour can't slip through.

	The same renderer draws the extracted image in the same place, so anything but a true copy shows.
	"""
	area = card + (2, 2, -2, -2)
	stream = io.BytesIO()
	image.save(stream, "PNG")
	proof = pymupdf.open()
	blank = proof.new_page(width=page.rect.width, height=page.rect.height)
	blank.insert_image(pymupdf.Rect(info["bbox"]), stream=stream.getvalue(), keep_proportion=False)
	sides = []
	for source in (page, blank):
		pixmap = source.get_pixmap(matrix=pymupdf.Matrix(zoom, zoom), clip=area)
		side = Image.frombytes("RGB", (pixmap.width, pixmap.height), pixmap.samples)
		draw = ImageDraw.Draw(side)
		for rect in covered:
			r = (rect + (-1, -1, 1, 1) - (area.x0, area.y0, area.x0, area.y0)) * zoom
			draw.rectangle((r.x0, r.y0, r.x1, r.y1), fill=(0, 0, 0))
		sides.append(side)
	real, copy = sides
	inner = (1, 1, real.width - 1, real.height - 1)
	worst = 255
	# The renderer can round the two placements to neighbouring pixels, so one pixel of play is allowed.
	for dx, dy in [(0, 0)] + [(x, y) for x in (-1, 0, 1) for y in (-1, 0, 1) if x or y]:
		difference = ImageChops.difference(real.crop(inner), ImageChops.offset(copy, dx, dy).crop(inner))
		# The worst 2 pt block, so a small difference in one place isn't averaged away.
		worst = min(worst, difference.convert("L").reduce(4).getextrema()[1])
		if worst <= 12:
			break
	return worst


def main():
	if len(sys.argv) != 2:
		sys.exit(__doc__)
	document = pymupdf.open(sys.argv[1])
	if document.page_count != 1:
		sys.exit(f"Expected the one-page chart, but this has {document.page_count} pages.")
	page = document[0]
	spans = read_spans(page)
	drawings = visible_drawings(page)
	ignored = Counter()

	# Cards are the only 141 pt stroked squares.
	cards, others = [], []
	for drawing, visible in drawings:
		rect = drawing["rect"]
		if drawing["type"] == "s" and abs(rect.width - 141) < 1 and abs(rect.height - 141) < 1:
			cards.append(pymupdf.Rect(rect))
		elif visible is None:
			ignored["drawing clipped out of view"] += 1
			if drawing["type"] == "s":
				# Its label is painted just before it, and is clipped away too.
				for trace in page.get_texttrace():
					box = pymupdf.Rect(trace["bbox"])
					if abs(trace["seqno"] - drawing["seqno"]) == 1 and rect.contains(box):
						for span in spans:
							if not span["used"] and abs(span["rect"].x0 - box.x0) < 1 and abs(span["rect"].x1 - box.x1) < 1 and box.contains(centre(span["rect"])):
								span["used"] = "label of a clipped-out outline"
								ignored["label of a clipped-out outline"] += 1
		else:
			others.append((drawing, visible))
	cards.sort(key=lambda c: (round(c.y0), c.x0))
	if not cards:
		sys.exit("No band cards found. Is this the Bandbreite chart?")

	# A card's photo can be painted over an earlier badge, which then isn't on the chart at all.
	painted = page.get_bboxlog()
	covers = []
	for info in page.get_image_info(xrefs=True):
		box = pymupdf.Rect(info["bbox"])
		if box.width > 60 and box.height > 60 and not info["has-mask"]:
			order = next(i for i, (kind, r) in enumerate(painted) if kind == "fill-image" and max(abs(a - b) for a, b in zip(r, box)) < 0.01)
			covers.append((order, box))

	def under_photo(order, rect):
		return any(order < later and box.contains(centre(rect)) for later, box in covers)

	hidden = [(d, v) for d, v in others if under_photo(d["seqno"], v)]
	others = [(d, v) for d, v in others if not under_photo(d["seqno"], v)]
	ignored["drawing painted under a photo"] += len(hidden)
	for trace in page.get_texttrace():
		rect = pymupdf.Rect(trace["bbox"])
		if under_photo(trace["seqno"], rect):
			for span in spans:
				if not span["used"] and span["rect"].contains(centre(rect)) and rect.contains(centre(span["rect"])):
					span["used"] = "painted under a photo"
					ignored["text painted under a photo"] += 1

	def card_at(rect):
		point = centre(rect)
		return next((i for i, card in enumerate(cards) if card.contains(point)), None)

	in_card, outside = defaultdict(list), []
	for drawing, visible in others:
		index = card_at(visible)
		if index is None:
			outside.append((drawing, visible))
		else:
			in_card[index].append((drawing, visible))

	# Page text.
	footer_top = min((s["rect"].y0 for s in spans if clean(s["text"]).startswith("*Bands/colors")), default=None)
	if footer_top is None:
		sys.exit("The footnote about Hermès is missing, so the asterisks can't be read.")
	chart_date = None
	footnote_seen = False
	for line in rows_of([s for s in spans if s["rect"].y0 >= footer_top - 1]):
		text = line_text(line)
		if text == FOOTNOTE:
			footnote_seen, reason = True, "the Hermès footnote"
		else:
			reason = "footer: the publisher's app advertisement, legal notices and thanks"
		if found := re.search(r"September 9, 2024", text):
			chart_date = "2024-09-09"
		for span in line:
			use(span, reason)
			ignored[reason] += 1
	if not footnote_seen:
		fail("the footnote's wording has changed")
	if not chart_date:
		fail("the chart's date isn't the expected September 9, 2024")

	sections = []
	big = rows_of([s for s in spans if s["size"] >= 30])
	for line in big:
		text = line_text(line)
		for span in line:
			use(span, "page title or section heading")
		if text != TITLE:
			sections.append((line[0]["rect"].y0, text))
	sections.sort()

	# Spans on, above and below each card.
	above, below, inside = defaultdict(list), defaultdict(list), defaultdict(list)
	for span in spans:
		if span["used"]:
			continue
		rect = span["rect"]
		x = centre(rect).x
		for index, card in enumerate(cards):
			if not card.x0 - 4 <= x <= card.x1 + 4:
				continue
			if card.contains(centre(rect)):
				inside[index].append(span)
			elif span["size"] == 6.0 and -2 < card.y0 - rect.y1 < 6:
				above[index].append(span)
			elif span["size"] == 8.0 and -1 < rect.y0 - card.y1 < 32:
				below[index].append(span)
			else:
				continue
			use(span, f"card {index}")
			break

	# Family headers: a bold name and "(N)", then the description and size pills.
	free = [s for s in spans if not s["used"]]
	heads = []
	for line in rows_of([s for s in free if s["size"] == 8.0 and ("Bold" in s["font"] or "Regular" in s["font"] or clean(s["text"]) == "and")]):
		text = line_text(line)
		if match := re.fullmatch(r"(.+?) \((\d+)\)", text):
			for span in line:
				use(span, f"family name {text}")
			heads.append({"name": match[1], "count": int(match[2]), "x": line[0]["rect"].x0, "y": line[0]["rect"].y0, "description": [], "pills": [], "notes": [], "cards": []})
	heads.sort(key=lambda h: (round(h["y"] / 5), h["x"]))

	rows = []
	for head in heads:
		if not rows or head["y"] - rows[-1][0]["y"] > 8:
			rows.append([])
		rows[-1].append(head)
	for index, card in enumerate(cards):
		row = next((r for r in reversed(rows) if r[0]["y"] < card.y0), None)
		left = [h for h in row or [] if h["x"] <= card.x0 + 3]
		if not left:
			fail(f"card at {card} has no family header")
			continue
		max(left, key=lambda h: h["x"])["cards"].append(index)

	def head_over(rect):
		"""The header a description line or size pill belongs to."""
		above_it = [h for h in heads if 0 < rect.y0 - h["y"] < 75 and h["x"] - 3 <= rect.x0 < h["x"] + 90]
		return max(above_it, key=lambda h: (h["y"], h["x"]), default=None)

	stories = []
	for span in [s for s in spans if not s["used"]]:
		if span["size"] == 8.0 and "Medium" in span["font"] and (head := head_over(span["rect"])):
			head["description"].append(span)
			use(span, f"description of {head['name']}")
		elif span["size"] == 6.0 and "Medium" in span["font"]:
			stories.append(span)
	paragraphs = []
	for span in sorted(stories, key=lambda s: (round(s["rect"].x0), s["rect"].y0)):
		last = paragraphs[-1] if paragraphs else None
		if last and abs(last[-1]["rect"].x0 - span["rect"].x0) < 2 and 0 < span["rect"].y0 - last[-1]["rect"].y0 < 11:
			last.append(span)
		else:
			paragraphs.append([span])
	for lines in paragraphs:
		rect = lines[0]["rect"]
		nearest = min(range(len(cards)), key=lambda i: abs(cards[i].x0 - rect.x0) + abs(cards[i].y0 - rect.y0))
		head = next((h for h in heads if nearest in h["cards"]), None)
		if head:
			head["notes"].append(paragraph(s["text"] for s in lines))
			for span in lines:
				use(span, f"note about {head['name']}")

	# Size pills: an outlined capsule with a size in it, under a header or on a card.
	def pill_size(pill_rect):
		found = [s for s in spans if s["used"] != "label of a clipped-out outline" and pill_rect.contains(centre(s["rect"])) and re.fullmatch(r"\d\dMM", clean(s["text"]))]
		if len(found) != 1:
			fail(f"size pill at {pill_rect} holds {len(found)} sizes")
			return None, None
		return int(clean(found[0]["text"])[:2]), found[0]

	def is_pill(drawing):
		return drawing["type"] == "s" and colour_of(drawing) == (0, 0, 0) and 5 < drawing["rect"].height < 11 and 15 < drawing["rect"].width < 35

	# Wordmarks and header pills. Everything else outside the cards is page furniture.
	wordmarks = defaultdict(list)
	for drawing, visible in outside:
		if is_pill(drawing):
			head = head_over(visible)
			size, span = pill_size(visible)
			if head and size:
				head["pills"].append(size)
				use(span, f"case size of {head['name']}")
			else:
				fail(f"size pill at {visible} belongs to no family")
		elif visible.y0 >= footer_top - 1:
			ignored["footer: QR code artwork"] += 1
		elif visible.y1 < heads[0]["y"] - 40 and visible.x0 > page.rect.width * 0.8:
			ignored["page decoration: Apple logo beside the title"] += 1
		else:
			near = [h for h in heads if 0 < h["y"] - visible.y0 < 30 and visible.y1 <= h["y"] + 1 and h["x"] - 3 <= visible.x0 < h["x"] + 190]
			if near:
				head = max(near, key=lambda h: h["x"])
				wordmarks[id(head)].append((drawing, visible))
			else:
				fail(f"unrecognised drawing outside the cards at {visible}")

	unknown = {}

	def note_unknown(kind, key, where):
		unknown.setdefault((kind, key), []).append(where)

	# Wordmarks say who made a family. A family without one shares the last one before it.
	maker = wordmark = None
	for head in heads:
		mine = sorted(wordmarks.get(id(head), []), key=lambda item: item[1].x0)
		head["wordmark"] = None
		if mine:
			key = signature(mine)
			if key not in WORDMARKS:
				note_unknown("wordmark", key, (head["name"], pymupdf.Rect(min(v.x0 for _, v in mine), mine[0][1].y0, max(v.x1 for _, v in mine), head["y"])))
			else:
				wordmark, maker = WORDMARKS[key]
				head["wordmark"] = wordmark
		if not maker:
			fail(f"{head['name']} has no maker")
		head["maker"] = maker

	# Images.
	photos, small_images = {}, defaultdict(list)
	for info in page.get_image_info(xrefs=True):
		rect = pymupdf.Rect(info["bbox"])
		index = card_at(rect)
		if index is None:
			if rect.y0 >= footer_top - 1:
				ignored["footer: QR code image"] += 1
			else:
				fail(f"image outside every card at {rect}")
		elif rect.width > 60 and rect.height > 60:
			if index in photos:
				fail(f"card at {cards[index]} has two photos")
			photos[index] = info
		else:
			small_images[index].append(info)

	# Cards.
	bands = {}
	for index, card in enumerate(cards):
		where = f"card at ({card.x0:.0f}, {card.y0:.0f})"
		name_lines, subtitle_lines = [], []
		for line in rows_of(below[index]):
			(name_lines if line[0]["colour"] == 0x231F20 and not subtitle_lines else subtitle_lines).append(line_text(line))
		name = paragraph(name_lines)
		subtitle = paragraph(subtitle_lines) or None
		where = f"{where} {name!r}"
		if not name:
			fail(f"{where} has no name")

		band = {"name": name, "subtitle": subtitle, "season": None, "year": None, "models": None, "sizeCount": None, "caseSizes": None, "symbols": [], "award": None, "dotColours": None, "carbonNeutral": None, "hermesStoreOnly": None, "image": None, "storeFinish": None}
		undated = False
		for span in above[index]:
			text = clean(span["text"])
			if match := re.fullmatch(rf"({'|'.join(SEASONS)})/(20\d\d)\s*(\*?)", text):
				if band["season"]:
					fail(f"{where} has two dates")
				band["season"], band["year"] = match[1], int(match[2])
				band["hermesStoreOnly"] = True if match[3] else None
			elif text == "Season/Year":
				# The chart's own unfilled placeholder.
				undated = True
			elif text == "*":
				band["hermesStoreOnly"] = True
			elif text == "Hermès only":
				band["hermesStoreOnly"] = True
			elif text in ("N/A", "XXX"):
				pass
			elif match := re.fullmatch(r"(\d+) sizes?", text):
				band["sizeCount"] = int(match[1])
			elif re.fullmatch(rf"({MODEL})(\s*[/;]\s*({MODEL}))*", text):
				band["models"] = [m.strip() for m in re.split("[/;]", text)]
			else:
				fail(f"{where}: don't know what {text!r} above it means")
		if not band["season"] and not undated:
			fail(f"{where} has no release date")

		covered = []
		badges, pills = [], []
		for drawing, visible in in_card[index]:
			(pills if is_pill(drawing) else badges).append((drawing, visible))
			if is_pill(drawing):
				size, span = pill_size(visible)
				covered.append(visible)
				if size:
					band["caseSizes"] = sorted({*(band["caseSizes"] or []), size})
					span["used"] = span["used"] or where

		placeholder = False
		for box, shapes in cluster(badges, 2.0):
			covered.append(box)
			first = shapes[0][0]
			colour = colour_of(first)
			# The chart sometimes draws the same dot twice, a point apart.
			is_circle = all(d["type"] == "f" and "".join(i[0] for i in d["items"]) == "cccc" and 11 < v.width < 13 and colour_of(d) == colour for d, v in shapes) and box.width < 15 and box.height < 15
			if is_circle:
				band["dotColours"] = [*(band["dotColours"] or []), (round(box.y0), hex_colour(colour))]
				continue
			key = signature(shapes)
			if key in PLACEHOLDERS:
				placeholder = True
				continue
			if key not in SYMBOLS:
				note_unknown("symbol", key, (name, box))
				continue
			symbol = SYMBOLS[key]
			if symbol == "carbon-neutral":
				band["carbonNeutral"] = True
			elif symbol == "award":
				words = [s for s in inside[index] if box.contains(centre(s["rect"]))]
				band["award"] = clean("".join(s["text"] for s in sorted(words, key=lambda s: s["rect"].x0))) or None
				if not band["award"]:
					fail(f"{where} has an empty award badge")
			elif symbol not in band["symbols"]:
				band["symbols"].append(symbol)

		if band["dotColours"]:
			band["dotColours"] = [value for _, value in sorted(band["dotColours"])]

		for span in inside[index]:
			if span["used"] in ("painted under a photo", "label of a clipped-out outline"):
				continue
			text = clean(span["text"])
			in_pill = any(v.contains(centre(span["rect"])) for _, v in pills)
			in_award = band["award"] and text in band["award"]
			if not in_pill and not in_award:
				fail(f"{where}: unexpected text {text!r} on the card")

		# The activity rings are the only badge made of small inline images.
		if small := small_images.get(index):
			if len(small) != 6 or any(i["xref"] for i in small):
				fail(f"{where}: unrecognised small images")
			else:
				band["symbols"].append("activity-rings")
				covered += [pymupdf.Rect(i["bbox"]) for i in small]
		band["symbols"].sort()

		if index in photos:
			if placeholder:
				fail(f"{where} has both a photo and a placeholder")
			data, extension, image = extract_image(document, photos[index])
			difference = check_render(page, card, photos[index], image, covered)
			if difference > 30:
				# Another zoom puts both on a different pixel grid. A wrong image still differs there.
				difference = min(difference, check_render(page, card, photos[index], image, covered, zoom=3))
			if difference > 30:
				fail(f"{where}: the card doesn't look like the extracted photo and its badges (difference {difference})")
			band["photo"] = (data, extension, difference)
		elif not placeholder:
			fail(f"{where} has no photo and no placeholder")
		bands[index] = band

	for span in spans:
		if not span["used"]:
			fail(f"unused text {span['text']!r} at {span['rect']}")

	if unknown:
		crops = Path(".cache") / "bands"
		crops.mkdir(parents=True, exist_ok=True)
		for (kind, key), places in unknown.items():
			where, rect = places[0]
			path = (ROOT / crops / f"{kind}-{key}.png").resolve()
			path.parent.mkdir(parents=True, exist_ok=True)
			page.get_pixmap(matrix=pymupdf.Matrix(8, 8), clip=rect + (-2, -2, 2, 2)).save(path)
			fail(f"unknown {kind} {key}, {len(places)} times, first on {where!r}. See {path}", first=True)

	# Count the cards assigned to each family. The number printed in a header is text from
	# the chart; the cards themselves are the source of truth for the collected count.
	for head in heads:
		if not head["description"]:
			fail(f"{head['name']} has no description")
	fail.stop()

	write(document, heads, bands, sections, chart_date, ignored, len(cards))


def family_id(head):
	name = slug(head["name"])
	if head["wordmark"] == "Apple Watch Edition":
		return f"edition-{name}"
	if head["maker"] != "apple" and not name.startswith(head["maker"]):
		return f"{head['maker']}-{name}"
	return name


def family_ids(heads):
	"""When two families share a name, the bigger one keeps the plain id and the others add their case sizes."""
	ids = [family_id(head) for head in heads]
	for name in [i for i, n in Counter(ids).items() if n > 1]:
		same = sorted((i for i, value in enumerate(ids) if value == name), key=lambda i: -heads[i]["count"])
		for place, i in enumerate(same[1:], 2):
			sizes = "-".join(f"{s}mm" for s in sorted(set(heads[i]["pills"])))
			differs = sizes and sorted(set(heads[i]["pills"])) != sorted(set(heads[same[0]]["pills"]))
			ids[i] = f"{name}-{sizes if differs else place}"
	if len(set(ids)) != len(ids):
		fail(f"two families would share an id: {[i for i, n in Counter(ids).items() if n > 1]}")
	return ids


def unique(items, base, extras):
	"""Ids from the shortest description that tells items apart."""
	ids = [base(item) for item in items]
	for extra in extras:
		repeated = {i for i, n in Counter(ids).items() if n > 1}
		ids = [f"{i}-{extra(item)}" if i in repeated and extra(item) else i for i, item in zip(ids, items)]
	seen = Counter()
	for i, value in enumerate(ids):
		seen[value] += 1
		if seen[value] > 1:
			ids[i] = f"{value}-{seen[value]}"
	return ids


def colour_key(name, family):
	key = slug(name)
	return key.removesuffix("-titanium") if "titanium" in slug(family) else key


def match_store(part, bands, family):
	"""Marks the chart's band for each colour the store also lists. The newest wins when a name was reused."""
	for finish in part.get("finishes", []):
		# A new Pride or Unity edition reuses the name for a different design.
		if finish["name"].startswith(("Pride Edition", "Black Unity")):
			continue
		same = [b for b in bands if colour_key(b["name"], family) == colour_key(finish["name"], family) and b["image"]]
		if same:
			max(same, key=lambda b: (b["year"] or 0, SEASONS.index(b["season"]) if b["season"] else 0))["storeFinish"] = finish["id"]


def dump(value):
	return json.dumps(value, ensure_ascii=False, indent="\t") + "\n"


INFO = {"author": "xcode", "version": 1}


def namespace(folder):
	folder.mkdir(parents=True, exist_ok=True)
	(folder / "Contents.json").write_text(json.dumps({"info": INFO, "properties": {"provides-namespace": True}}, indent=2) + "\n")


def part_path(part):
	if part["type"] == "band":
		maker = part.get("chart", {}).get("maker", "apple")
		folder = {"apple": "Apple", "nike": "Nike", "hermes": "Hermes"}.get(maker, "Other")
		return PARTS / "Bands" / folder / f"{part['id']}.json"
	folder = {
		"chip": "Chips",
		"modem": "Modems",
		"wireless": "Wireless",
		"ultraWideband": "UltraWideband",
		"thermal": "Thermal",
		"pencil": "Pencils",
		"keyboard": "Keyboards",
		"accessory": "Accessories",
	}[part["type"]]
	return PARTS / folder / f"{part['id']}.json"


def write(document, heads, bands, sections, chart_date, ignored, card_count):
	ids = family_ids(heads)
	existing_paths = {path.stem: path for path in PARTS.rglob("*.json")}
	existing = {part_id: json.loads(path.read_text(encoding="utf-8")) for part_id, path in existing_paths.items()}
	for part_id in ids:
		if part_id in existing and existing[part_id]["type"] != "band":
			fail(f"{part_id} is already a part that isn't a band")

	files, assets, matched = {}, {}, Counter()
	for order, (part_id, head) in enumerate(zip(ids, heads)):
		members = [bands[i] for i in head["cards"]]
		band_ids = unique(members, lambda b: slug(b["name"]), [
			lambda b: slug(b["subtitle"] or ""),
			lambda b: f"{b['season']}-{b['year']}".lower() if b["season"] else "",
			lambda b: slug((b["models"] or [""])[0]),
			lambda b: "-".join(f"{s}mm" for s in b["caseSizes"] or []),
		])
		written = []
		for band_id, band in zip(band_ids, members):
			band = dict(band)
			photo = band.pop("photo", None)
			if photo:
				name = f"{ASSET_PREFIX}/{part_id}/{band_id}"
				if name.lower() in {a.lower() for a in assets}:
					fail(f"two images called {name}")
				band["image"] = name
				assets[name] = photo
			written.append({"id": band_id, **band})

		section = None
		for y, text in sections:
			if y < head["y"]:
				section = text
		# Apple's own bands carry on below the partners' with no heading of their own.
		# (The chart misspells Hermès in its heading.)
		if section and any(word in section and head["maker"] != maker for word, maker in (("Nike", "nike"), ("Hèrmes", "hermes"))):
			section = None
		description = paragraph(s["text"] for s in sorted(head["description"], key=lambda s: s["rect"].y0))
		chart = {
			"source": "bandbreite",
			"order": order,
			"maker": head["maker"],
			"name": head["name"],
			"section": section,
			"wordmark": head["wordmark"],
			"description": description,
			"notes": head["notes"],
			"caseSizes": sorted(set(head["pills"])) or None,
			"count": len(head["cards"]),
			"bands": written,
		}
		part = existing.get(part_id) or {"$schema": "../../../Schemas/part.schema.json", "kind": "part", "id": part_id, "type": "band", "name": head["name"], "summary": description, "sources": {}, "specs": {}}
		# Parts that came only from the chart follow the chart.
		if set(part["sources"]) <= {"bandbreite"}:
			part["name"], part["summary"] = head["name"], description
		part["sources"]["bandbreite"] = {"title": "Bandbreite — Every Apple Watch Band", "publisher": "Filip Chudzinski", "url": "https://bandbreite.watch", "checked": CHECKED}
		match_store(part, written, head["name"])
		matched[part_id] = sum(1 for b in written if b["storeFinish"])
		part.pop("chart", None)
		part["chart"] = chart
		files[part_id] = part
	fail.stop()

	# Chart-only parts for families that are no longer on the chart.
	for part_id, part in existing.items():
		if part_id not in files and set(part.get("sources", {})) == {"bandbreite"}:
			existing_paths[part_id].unlink()
	for part_id, part in files.items():
		path = part_path(part)
		path.parent.mkdir(parents=True, exist_ok=True)
		part["$schema"] = Path(os.path.relpath(ROOT / "Schemas/part.schema.json", path.parent)).as_posix()
		path.write_text(dump(part), encoding="utf-8")

	# Asset names are only "folder/name" when the folders provide namespaces.
	namespace(BANDS)
	for folder in BANDS.iterdir():
		if folder.is_dir() and folder != CHART and folder.suffix != ".imageset":
			namespace(folder)
	shutil.rmtree(CHART, ignore_errors=True)
	namespace(CHART)
	for name, (data, extension, _) in assets.items():
		_, part_id, band_id = name.rsplit("/", 2)
		namespace(CHART / part_id)
		imageset = CHART / part_id / f"{band_id}.imageset"
		imageset.mkdir()
		(imageset / f"{band_id}.{extension}").write_bytes(data)
		(imageset / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{band_id}.{extension}", "idiom": "universal"}], "info": INFO}, indent=2) + "\n")

	all_bands = [b for p in files.values() for b in p["chart"]["bands"]]
	print(f"Chart of {chart_date}: {len(files)} families, {card_count} bands, {len(assets)} photos, {card_count - len(assets)} without a photo")
	for maker, count in sorted(Counter(p["chart"]["maker"] for p in files.values()).items()):
		print(f"  {maker}: {count} families, {sum(len(p['chart']['bands']) for p in files.values() if p['chart']['maker'] == maker)} bands")
	print(f"Photos: {Counter(p[1] for p in assets.values())}, worst difference from the page {max(p[2] for p in assets.values())} of 255 (limit 30)")
	print(f"With model numbers: {sum(1 for b in all_bands if b['models'])}, size counts: {sum(1 for b in all_bands if b['sizeCount'])}, neither: {sum(1 for b in all_bands if not b['models'] and not b['sizeCount'])}")
	print(f"Carbon neutral: {sum(1 for b in all_bands if b['carbonNeutral'])}, Hermès store only: {sum(1 for b in all_bands if b['hermesStoreOnly'])}, awards: {sum(1 for b in all_bands if b['award'])}, dots: {sum(1 for b in all_bands if b['dotColours'])}, own sizes: {sum(1 for b in all_bands if b['caseSizes'])}")
	symbols = defaultdict(list)
	for part_id, part in files.items():
		for band in part["chart"]["bands"]:
			for symbol in band["symbols"]:
				symbols[symbol].append(f"{part_id}/{band['id']}")
	for symbol, places in sorted(symbols.items()):
		print(f"  {symbol}: {len(places)}, such as {places[0]}")
	print(f"Store colours shown by the chart instead: {sum(matched.values())}")
	print("Ignored:")
	for reason, count in sorted(ignored.items()):
		print(f"  {count} × {reason}")


if __name__ == "__main__":
	main()
