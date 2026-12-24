"""Works out the Pomology Score, one score for every iPhone, iPad and Mac from all its Geekbench scores, 2 to 7.

No Geekbench version runs on every device, but the versions overlap: most devices have scores from several,
so they form one connected web. This fits the whole web at once instead of chaining version to version:

	log(score) = offset[version] + build[version, platform] + slope[version] * speed[device] + noise

- speed is what's wanted: one single-core and one multi-core number per device. The overall score is their
  geometric mean, so doubling either counts the same. Geekbench 2, which has one score, measures the overall.
- slope is there because versions stretch differences differently. Geekbench 7 sets the scale.
- build corrects Geekbench 2, 3 and 4, which aren't the same test on every platform (32-bit code, and
  translated Intel code on Apple silicon Macs). 5, 6 and 7 are native everywhere, so they get no correction
  and are what ties the platforms together.
  The 32-bit iPhones and iPads get their own Geekbench 2 correction, because its 32-bit code undersells 64-bit
  chips. In every other version they share the other iPhones' correction, which keeps their level tied down.
- noise is learned for each version, by how well a device's other scores predict it, so consistent versions
  count for more. Outliers are damped.

Last, order is enforced. When every score two devices share says one is faster, the overall score says so too.
Where those facts contradict each other in a loop (A beats B, B beats C, C beats A), the weakest is dropped.

These are estimates worked out from sourced scores, not scores anyone published.

Usage: python3 Tools/unify_geekbench.py [--write | --verify] [--check]
	--write  puts the scores in the device files. Run it after adding or changing any Geekbench score, as each one
	         can move the others a little
	--verify fails if the device files don't have the scores this works out
	--check  hides scores and predicts them from the rest, to measure how far off the estimates are
"""
import argparse
import json
import math
import random
import re
import statistics
import sys
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEVICES = ROOT / "Assets" / "Data" / "Devices"

# Property key -> (version, core mode). Geekbench 6 came first in the catalogue, so its keys have no number.
TESTS = {"geekbench2": (2, "both")}
for _version in (3, 4, 5, 6, 7):
	_name = "geekbench" + ("" if _version == 6 else str(_version))
	TESTS[_name + "SingleCore"] = (_version, "single")
	TESTS[_name + "MultiCore"] = (_version, "multi")

SCORE = "pomologyScore"
SCALE_VERSION = 7
PLATFORMS = ("intel", "ios", "ios32", "silicon")
CHIPS_32_BIT = {"samsung-arm11", "samsung-cortex-a8", "a4", "a5", "a5x", "a6", "a6x"}
NATIVE_VERSIONS = {5, 6, 7}
# How much of each speed a test measures.
LOADING = {"single": (1.0, 0.0), "multi": (0.0, 1.0), "both": (0.5, 0.5)}
# The device that scores exactly 10,000. High enough that the first iPhone still gets a useful whole number.
REFERENCE, REFERENCE_SCORE = "macbook-air-13-inch-m1", 10000

ROUNDS = 400
TOLERANCE = 1e-5  # Stop once no speed moves by more than this, in log terms.
OUTLIER = 2.0  # Residuals past this many deviations are damped.
MINIMUM_NOISE = 0.02  # So no version is ever trusted completely.
SPREAD_PULL, USUAL_SPREAD = 0.01, 0.6  # The usual log gap from single-core to multi-core on early dual-core devices.
MINIMUM_GAP = 1e-4  # Smallest log gap between two devices whose order is known.


def load():
	"""{device id: {"name", "platform", "chip", "scores": {test: log score}}}, for devices with any score."""
	devices = {}
	for path in sorted(DEVICES.glob("*/*.json")):
		record = json.loads(path.read_text())
		scores = {
			key: math.log(record["specs"][key]["value"])
			for key in TESTS
			if record.get("specs", {}).get(key, {}).get("value")
		}
		if not scores:
			continue
		specs = [record["specs"]] + [configuration["specs"] for configuration in record.get("configurations", [])]
		chips = {spec["chip"]["value"] for spec in specs if spec.get("chip", {}).get("value")}
		if not chips:
			raise SystemExit(f"{record['id']} has no chip, so its platform isn't known")
		if record["category"] != "mac":
			platform = "ios32" if chips <= CHIPS_32_BIT else "ios"
		else:
			platform = "intel" if any(chip.startswith(("core-", "xeon-")) for chip in chips) else "silicon"
		devices[record["id"]] = {"name": record["name"], "platform": platform, "chip": min(chips), "scores": scores}
	return devices


def build(version, platform):
	"""Which build of a Geekbench version a platform ran, for the correction it gets."""
	return "ios" if platform == "ios32" and version != 2 else platform


def solve(matrix, vector):
	"""Gaussian elimination with pivoting, for the small systems here."""
	size = len(vector)
	rows = [list(matrix[i]) + [vector[i]] for i in range(size)]
	for i in range(size):
		pivot = max(range(i, size), key=lambda r: abs(rows[r][i]))
		rows[i], rows[pivot] = rows[pivot], rows[i]
		for r in range(i + 1, size):
			factor = rows[r][i] / rows[i][i]
			for c in range(i, size + 1):
				rows[r][c] -= factor * rows[i][c]
	result = [0.0] * size
	for i in reversed(range(size)):
		result[i] = (rows[i][size] - sum(rows[i][c] * result[c] for c in range(i + 1, size))) / rows[i][i]
	return result


def damped(error, noise):
	"""How much a score counts: less for noisy versions, and less again for outliers."""
	distance = abs(error) / noise
	return min(1.0, OUTLIER / distance if distance else 1.0) / noise ** 2


class Model:
	"""The fitted web. `speeds` is {device id: (log single, log multi)} on Geekbench 7's scale."""

	def __init__(self, devices):
		self.devices = devices
		self.tests = {}
		by_test = defaultdict(list)
		for device, record in devices.items():
			for test in record["scores"]:
				by_test[test].append(device)
		for test, members in by_test.items():
			version, mode = TESTS[test]
			# Intel is the baseline where it's present ("intel" sorts first), and each other platform gets a correction.
			platforms = sorted({build(version, devices[device]["platform"]) for device in members})
			corrected = [] if version in NATIVE_VERSIONS else platforms[1:]
			self.tests[test] = {
				"members": members, "loading": LOADING[mode], "version": version,
				"offset": 0.0, "slope": 1.0, "build": {name: 0.0 for name in corrected}, "noise": 0.1,
			}
		self.leverage = {}
		self.speeds = self.starting_speeds()
		for _ in range(ROUNDS):
			for test in self.tests:
				self.fit_test(test)
			if self.fit_speeds() < TOLERANCE:
				break

	def starting_speeds(self):
		"""Rough speeds, from roughly how much bigger each version's scores are than Geekbench 7's."""
		rough = {2: 0.75, 3: 1.15, 4: 1.25, 5: 0.05, 6: 0.0, 7: 0.0}
		speeds = {}
		for device, record in self.devices.items():
			modes = defaultdict(list)
			for test, value in record["scores"].items():
				version, mode = TESTS[test]
				modes[mode].append(value - rough[version])
			mean = {mode: sum(values) / len(values) for mode, values in modes.items()}
			both = mean.get("both", 7.0)
			single = mean.get("single", both - 0.3)
			speeds[device] = (single, mean.get("multi", max(single, both)))
		return speeds

	def line(self, test, platform):
		"""A test's (constant, single slope, multi slope) on one platform, for predicting a log score."""
		fitted = self.tests[test]
		slope, (single, multi) = fitted["slope"], fitted["loading"]
		return fitted["offset"] + fitted["build"].get(build(fitted["version"], platform), 0.0), slope * single, slope * multi

	def fit_test(self, name):
		"""Weighted straight line from speed to score, with a step for each corrected platform."""
		test = self.tests[name]
		platforms, (single_load, multi_load) = list(test["build"]), test["loading"]
		size, noise = 2 + len(platforms), test["noise"]
		lines = {platform: self.line(name, platform) for platform in PLATFORMS}
		points = []
		for device in test["members"]:
			record = self.devices[device]
			single, multi = self.speeds[device]
			points.append((device, record["platform"], record["scores"][name], single, multi))
		if test["version"] != SCALE_VERSION:
			matrix = [[0.0] * size for _ in range(size)]
			vector = [0.0] * size
			for _, platform, value, single, multi in points:
				constant, single_slope, multi_slope = lines[platform]
				weight = damped(value - constant - single_slope * single - multi_slope * multi, noise)
				row = [(0, 1.0), (1, single_load * single + multi_load * multi)]
				if build(test["version"], platform) in platforms:
					row.append((2 + platforms.index(build(test["version"], platform)), 1.0))
				for i, left in row:
					vector[i] += weight * left * value
					for j, right in row:
						matrix[i][j] += weight * left * right
			solution = solve(matrix, vector)
			test["offset"], test["slope"] = solution[:2]
			test["build"] = dict(zip(platforms, solution[2:]))
			lines = {platform: self.line(name, platform) for platform in PLATFORMS}
		# Dividing by what's left of the leverage gives the error had this score been left out. Without that, a version
		# that already counts for most looks the most accurate, counts for more, and ends up deciding everything.
		# A device's only score is always "right", so it says nothing here. The median ignores a few odd results.
		errors = []
		for device, platform, value, single, multi in points:
			leverage = self.leverage.get((name, device), 0.0)
			if leverage < 0.95:
				constant, single_slope, multi_slope = lines[platform]
				errors.append(abs(value - constant - single_slope * single - multi_slope * multi) / (1 - leverage))
		errors.sort()
		test["noise"] = max(MINIMUM_NOISE, 1.4826 * errors[len(errors) // 2])

	def fit_speeds(self):
		"""Each device's best speeds given the lines. Returns the biggest change."""
		change = 0.0
		lines = {(test, platform): self.line(test, platform) for test in self.tests for platform in PLATFORMS}
		for device, record in self.devices.items():
			old_single, old_multi = self.speeds[device]
			# A faint pull towards the usual gap between single and multi, for devices with only an overall score.
			aa, ab, bb = SPREAD_PULL, -SPREAD_PULL, SPREAD_PULL
			a, b = -SPREAD_PULL * USUAL_SPREAD, SPREAD_PULL * USUAL_SPREAD
			used = []
			for test, value in record["scores"].items():
				constant, single, multi = lines[test, record["platform"]]
				value -= constant
				weight = damped(value - single * old_single - multi * old_multi, self.tests[test]["noise"])
				aa += weight * single * single
				ab += weight * single * multi
				bb += weight * multi * multi
				a += weight * single * value
				b += weight * multi * value
				used.append((test, weight, single, multi))
			size = aa * bb - ab * ab
			new_single, new_multi = (bb * a - ab * b) / size, (aa * b - ab * a) / size
			for test, weight, single, multi in used:
				# How much of this score's own prediction comes from itself, from 0 to 1.
				self.leverage[test, device] = (
					weight * (bb * single * single - 2 * ab * single * multi + aa * multi * multi) / size
				)
			change = max(change, abs(new_single - old_single), abs(new_multi - old_multi))
			self.speeds[device] = (new_single, new_multi)
		return change

	def overall(self):
		return {device: (single + multi) / 2 for device, (single, multi) in self.speeds.items()}


def comparable(a, b):
	"""The tests two devices share that are the same test on both."""
	return [
		test for test in a["scores"]
		if test in b["scores"] and (
			TESTS[test][0] in NATIVE_VERSIONS
			or build(TESTS[test][0], a["platform"]) == build(TESTS[test][0], b["platform"])
		)
	]


def known_order(devices):
	"""Every (faster, slower) pair whose shared tests all agree, without contradictions, and how many were dropped.

	Pairs are taken strongest first, and one that would contradict those already taken is dropped (Tideman's
	ranked pairs, from voting). `below` and `above` are bit sets of the devices known to be slower and faster.
	"""
	ids = sorted(devices)
	pairs = []
	for i, a in enumerate(ids):
		for b in ids[:i]:
			tests = comparable(devices[a], devices[b])
			gaps = [devices[a]["scores"][test] - devices[b]["scores"][test] for test in tests]
			if not gaps or not any(gaps):
				continue
			if min(gaps) >= 0:
				pairs.append((sum(gaps) / len(gaps) * math.sqrt(len(gaps)), a, b))
			elif max(gaps) <= 0:
				pairs.append((-sum(gaps) / len(gaps) * math.sqrt(len(gaps)), b, a))
	pairs.sort(reverse=True)
	index = {device: i for i, device in enumerate(ids)}
	below = [1 << i for i in range(len(ids))]
	above = [1 << i for i in range(len(ids))]
	kept, dropped = [], []
	for _, fast, slow in pairs:
		f, s = index[fast], index[slow]
		if below[s] >> f & 1:
			dropped.append((fast, slow))
			continue
		kept.append((fast, slow))
		if below[f] >> s & 1:
			continue
		for i in range(len(ids)):
			if above[f] >> i & 1:
				below[i] |= below[s]
			if below[s] >> i & 1:
				above[i] |= above[f]
	return kept, dropped


def put_in_order(overall, kept, trust):
	"""Moves the scores as little as possible so every kept pair is the right way round (isotonic regression).

	Dykstra's method, on only the pairs that have ever been the wrong way round. `trust` is how much each device
	resists being moved.
	"""
	overall = dict(overall)
	push = {}
	while True:
		broken = [pair for pair in kept if overall[pair[0]] - overall[pair[1]] < MINIMUM_GAP * 0.5]
		if not broken:
			return overall
		for pair in broken:
			push.setdefault(pair, 0.0)
		for _ in range(500):
			largest = 0.0
			for fast, slow in push:
				ease = 1 / trust[fast] + 1 / trust[slow]
				new = max(0.0, push[fast, slow] + (MINIMUM_GAP - overall[fast] + overall[slow]) / ease)
				step = new - push[fast, slow]
				push[fast, slow] = new
				overall[fast] += step / trust[fast]
				overall[slow] -= step / trust[slow]
				largest = max(largest, abs(step) * ease)
			if largest < MINIMUM_GAP * 0.05:
				break


def unify(devices):
	"""The finished overall log scores, the model behind them, and the pairs kept and dropped."""
	model = Model(devices)
	kept, dropped = known_order(devices)
	trust = {device: len(record["scores"]) for device, record in devices.items()}
	return put_in_order(model.overall(), kept, trust), model, kept, dropped


def points(overall):
	"""Log scores as whole numbers, with the reference device on its round number."""
	return {
		device: round(REFERENCE_SCORE * math.exp(speed - overall[REFERENCE])) for device, speed in overall.items()
	}


def versions(record):
	return {TESTS[test][0] for test in record["scores"]}


def without(devices, hidden):
	"""A copy of the devices with some (device, test) scores hidden."""
	return {
		device: {**record, "scores": {t: v for t, v in record["scores"].items() if (device, t) not in hidden}}
		for device, record in devices.items()
	}


def predict_hidden(job):
	"""Fits without the hidden scores, then returns the overall speeds and a prediction of each hidden score."""
	devices, hidden = job
	model = Model(without(devices, hidden))
	predictions = {}
	for device, test in hidden:
		constant, single, multi = model.line(test, devices[device]["platform"])
		speed = model.speeds[device]
		predictions[device, test] = constant + single * speed[0] + multi * speed[1]
	return model.overall(), predictions


def error_summary(errors):
	errors = sorted(math.exp(abs(error)) - 1 for error in errors)
	return f"typically {statistics.median(errors):.1%}, 9 in 10 within {errors[int(len(errors) * 0.9)]:.1%} ({len(errors)})"


def check(devices):
	"""Prints how close the estimates come when some of the scores are hidden."""
	shuffled = random.Random(1)
	folds = 4
	# Any one version hidden from a device that has others.
	pairs = [(d, version) for d, r in devices.items() if len(versions(r)) > 1 for version in sorted(versions(r))]
	shuffled.shuffle(pairs)
	jobs, labels = [], []
	for fold in range(folds):
		chosen = set(pairs[fold::folds])
		# Never hide everything a device has.
		for device in {device for device, _ in chosen}:
			if versions(devices[device]) <= {version for d, version in chosen if d == device}:
				chosen.discard((device, max(versions(devices[device]))))
		jobs.append({(d, t) for d, version in chosen for t in devices[d]["scores"] if TESTS[t][0] == version})
		labels.append(None)
	# Everything but one version hidden, which is how it is for devices that only ever ran one.
	for kept in (2, 4, 6):
		for platform in PLATFORMS:
			members = [d for d, r in devices.items() if r["platform"] == platform and kept in versions(r) and len(versions(r)) > 1]
			# Devices with the same chip are hidden together, so none is predicted from its twin.
			chips = sorted({devices[device]["chip"] for device in members})
			shuffled.shuffle(chips)
			for fold in range(folds):
				chosen = [device for device in members if devices[device]["chip"] in chips[fold::folds]]
				if chosen:
					jobs.append({(d, t) for d in chosen for t in devices[d]["scores"] if TESTS[t][0] != kept})
					labels.append((kept, platform))
	truth = Model(devices).overall()
	with ProcessPoolExecutor(4) as pool:
		results = list(pool.map(predict_hidden, [(devices, job) for job in jobs]))
	by_version, by_label = defaultdict(list), defaultdict(list)
	for label, job, (overall, predictions) in zip(labels, jobs, results):
		if label is None:
			for (device, test), value in predictions.items():
				by_version[TESTS[test][0]].append(value - devices[device]["scores"][test])
		else:
			by_label[label] += [overall[device] - truth[device] for device in {device for device, _ in job}]
	print("\nA hidden version's scores, predicted from the others:")
	for version in sorted(by_version):
		print(f"  Geekbench {version}: {error_summary(by_version[version])}")
	print("\nThe overall score from one version alone, against using them all:")
	for (kept, platform), errors in by_label.items():
		print(f"  Geekbench {kept} on {platform}: {error_summary(errors)}")


def write(scores):
	"""Puts the scores in the device files, before their Geekbench scores, leaving everything else as it is."""
	changed = 0
	for path in sorted(DEVICES.glob("*/*.json")):
		text = path.read_text()
		device = json.loads(text)["id"]
		new = re.sub(rf'\t\t"{SCORE}": \{{\n.*?\n\t\t\}},\n', "", text, count=1, flags=re.DOTALL)
		if device in scores:
			entry = f'\t\t"{SCORE}": {{\n\t\t\t"value": {scores[device]},\n\t\t\t"computed": true\n\t\t}},\n'
			new, count = re.subn(rf'^\t\t"({"|".join(TESTS)})"', lambda found: entry + found.group(), new, count=1, flags=re.MULTILINE)
			if not count or json.loads(new)["specs"].get(SCORE, {}).get("value") != scores[device]:
				raise SystemExit(f"{path}: couldn't place the score")
		if new != text:
			path.write_text(new)
			changed += 1
	print(f"Wrote {changed} files")


def verify(scores):
	"""Fails if any device file has a different score from the one worked out here."""
	wrong = []
	for path in sorted(DEVICES.glob("*/*.json")):
		record = json.loads(path.read_text())
		found = record.get("specs", {}).get(SCORE, {}).get("value")
		if found != scores.get(record["id"]):
			wrong.append(f"{record['id']}: has {found}, should be {scores.get(record['id'])}")
	if wrong:
		print("\n".join(wrong[:10]), f"{len(wrong)} Pomology Scores are out of date. Run python3 Tools/unify_geekbench.py --write", sep="\n", file=sys.stderr)
		raise SystemExit(1)
	print(f"{len(scores)} Pomology Scores are up to date")


def main():
	parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	parser.add_argument("--check", action="store_true", help="measure how far off the estimates are")
	action = parser.add_mutually_exclusive_group()
	action.add_argument("--write", action="store_true", help="put the scores in the device files")
	action.add_argument("--verify", action="store_true", help="fail if the device files are out of date")
	arguments = parser.parse_args()

	devices = load()
	overall, model, kept, dropped = unify(devices)
	scores = points(overall)
	if arguments.verify:
		verify(scores)
		return
	for device in sorted(scores, key=lambda device: (-scores[device], device)):
		found = sorted(versions(devices[device]))
		rough = "  from one version only" if len(found) == 1 else ""
		print(f"{scores[device]:>7,}  {device}{rough}")

	ids = sorted(devices)
	shared = sum(bool(comparable(devices[a], devices[b])) for i, a in enumerate(ids) for b in ids[:i])
	print(f"\n{len(ids)} devices, {len(ids) * (len(ids) - 1) // 2:,} pairs, {shared:,} with a test in common")
	print(f"{len(kept) + len(dropped):,} pairs where every shared test agrees on the order:")
	print(f"  {len(dropped)} contradict stronger pairs and can't all be kept")
	print(f"  {sum(scores[a] == scores[b] for a, b in kept)} tie once rounded")
	print(f"  {sum(scores[a] < scores[b] for a, b in kept)} the wrong way round")
	if arguments.write:
		write(scores)
	if arguments.check:
		check(devices)


if __name__ == "__main__":
	main()
