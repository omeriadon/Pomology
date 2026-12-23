"""Lists what a set of catalogue files still needs: missing values, unknown values, values that rest only on the owner's word,
and values whose quote is only a product name or date-free label that may not support them.

Usage: python3 Tools/find_gaps.py [--summary] <id or folder, such as Devices/iPhone> ...
"""
import json
import re
import sys
from collections import Counter
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "Assets" / "Data"
PROPERTIES = json.loads((DATA / "properties.json").read_text())["properties"]
FORM = {"macbook-air": "Laptop", "macbook-pro": "Laptop", "macbook": "Laptop", "macbook-neo": "Laptop", "imac": "All-in-One"}
PART_SCOPES = {"chip": ["chip"], "accessory": ["accessory", "product"], "charger": ["accessory", "product"], "magsafe": ["accessory", "product"],
	"airport": ["accessory", "product"], "remote": ["remote", "accessory", "product"], "band": ["band"]}


def applies(prop, record):
	if "category" not in record:
		return True
	if prop.get("categories") and record["category"] not in prop["categories"]:
		return False
	if prop.get("lines") and record["line"] not in prop["lines"]:
		return False
	return record["category"] != "mac" or not prop.get("formFactors") or FORM.get(record["line"], "Desktop") in prop["formFactors"]


def groups(record):
	if record["kind"] == "device":
		yield "", record["specs"], ["device"]
		for key, scope in (("screens", "screen"), ("cameras", "camera"), ("configurations", "configuration"), ("cases", "case"), ("chargingCases", "chargingCase")):
			for item in record.get(key) or []:
				yield item["id"] + ".", item["specs"], [scope]
	else:
		scopes = PART_SCOPES.get(record["type"], [record["type"], "product"])
		variants = record.get("variants") or []
		shared = set.intersection(*(set(v["specs"]) for v in variants)) if variants else set()
		yield "", {**{k: {"value": 0} for k in shared}, **record["specs"]}, scopes
		for v in variants:
			yield v["id"] + ".", v["specs"], []


def main():
	summary = "--summary" in sys.argv
	totals = Counter()
	for arg in [a for a in sys.argv[1:] if a != "--summary"]:
		files = sorted((DATA / arg).rglob("*.json")) if (DATA / arg).is_dir() else list(DATA.rglob(f"{arg}.json"))
		for file in files:
			record = json.loads(file.read_text())
			if record.get("kind") not in ("device", "part"):
				continue
			found = {"missing": [], "unknown": [], "owner only": [], "check quote": []}
			for prefix, specs, scopes in groups(record):
				for p in PROPERTIES:
					if p["scope"] in scopes and applies(p, record) and p["key"] not in specs:
						found["missing"].append(prefix + p["key"])
				for key, spec in specs.items():
					evidence = spec.get("evidence") or []
					if spec["value"] is None:
						found["unknown"].append(prefix + key)
					elif evidence and all(e["source"] == "owner" for e in evidence):
						found["owner only"].append(prefix + key)
					elif isinstance(spec["value"], (int, float)) and not isinstance(spec["value"], bool) and spec["value"] and evidence and not any(re.search(r"\d|one|two|three|four|five|six|eight|dual|single|quad", e["quote"], re.I) for e in evidence):
						found["check quote"].append(prefix + key)
			for kind, keys in found.items():
				totals.update(f"{kind}: {k.rsplit('.', 1)[-1]}" for k in keys)
				if keys and not summary:
					print(f"{record['id']}  {kind}: {', '.join(keys)}")
	if summary:
		for name, count in sorted(totals.items(), key=lambda t: (t[0].split(":")[0], -t[1])):
			print(f"{count:5}  {name}")


if __name__ == "__main__":
	main()
