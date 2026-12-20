#!/usr/bin/env python3
"""Builds Assets/Data/Glossary/word-of-the-day.json: every glossary term once, in a shuffled order.

The app shows one term per day, counting from `start`, and wraps round when the list runs out.
Running this again keeps the order of terms already in the list, drops terms that were removed,
and adds new terms at the end in a shuffled order. So a rerun changes nothing that's already been shown.

Run from the repo root:
	python3 Tools/build_word_of_the_day.py --start 2026-12-20   (first time only)
	python3 Tools/build_word_of_the_day.py                      (after adding glossary terms)
"""

import argparse
import datetime
import glob
import json
import os
import random
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
GLOSSARY = os.path.join(ROOT, "Assets", "Data", "Glossary")
OUTPUT = os.path.join(GLOSSARY, "word-of-the-day.json")
SEED = "pomology word of the day"


def glossary_terms() -> list[str]:
	terms = []
	for path in sorted(glob.glob(os.path.join(GLOSSARY, "glossary-*.json"))):
		with open(path, encoding="utf-8") as handle:
			terms += [term["term"] for term in json.load(handle)["terms"]]
	return terms


def main() -> None:
	parser = argparse.ArgumentParser()
	parser.add_argument("--start", help="The first day, as YYYY-MM-DD. Only needed when the file doesn't exist yet.")
	args = parser.parse_args()

	existing = None
	if os.path.exists(OUTPUT):
		with open(OUTPUT, encoding="utf-8") as handle:
			existing = json.load(handle)

	start = args.start or (existing or {}).get("start")
	if start is None:
		sys.exit("No start date. Pass --start YYYY-MM-DD the first time.")
	datetime.date.fromisoformat(start)

	current = glossary_terms()
	present = set(current)
	kept = [term for term in (existing or {}).get("terms", []) if term in present]
	kept_set = set(kept)
	fresh = [term for term in current if term not in kept_set]
	random.Random(SEED).shuffle(fresh)
	terms = kept + fresh

	document = {"kind": "wordOfTheDay", "start": start, "terms": terms}
	with open(OUTPUT, "w", encoding="utf-8") as handle:
		json.dump(document, handle, ensure_ascii=False, indent="\t")
		handle.write("\n")
	print(f"{len(terms)} terms from {start}: {len(kept)} kept in order, {len(fresh)} added")


if __name__ == "__main__":
	main()
