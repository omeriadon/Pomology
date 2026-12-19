#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10,<3.14"
# dependencies = ["usd-core"]
# ///
"""Merges each model folder's per-finish `.usdz` files into one `Product.usdz` with a `Color` variant set.

Run with `uv run Tools/merge_models.py`, which keeps `usd-core` (the `pxr` module) in its own
environment outside the repo. Without uv, make a venv outside the repo with Python 3.10 to 3.13,
`pip install usd-core`, and run this file with that Python. `/usr/bin/usdchecker` is also used.

    uv run Tools/merge_models.py                      # merge every folder that needs it
    uv run Tools/merge_models.py --keep-sources       # merge, but delete nothing
    uv run Tools/merge_models.py --only "iMac"        # folders whose path contains this

To add a colour later, drop `<Finish>.usdz` beside the merged `Product.usdz` and run this again.
A file named after an existing variant replaces it. Apple's own multi-variant `Product.usdz` files
aren't touched. Devices that share an enclosure but not its colours are listed in `SPLITS`, and get a
`Product.usdz` each.

Each variant holds its finish's whole model under `/Product/Model` (a single colour has no variant set), so finishes whose meshes or
hierarchy differ stay correct and materials can't cross. Meshes that are the same are still stored
once, because a `.usdc` file writes identical arrays only once, and textures are stored once by
content. A source is deleted only after its variant matches it prim for prim and `usdchecker
--arkit` reports nothing that the sources didn't.
"""

import argparse
import filecmp
import glob
import hashlib
import json
import os
import posixpath
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

os.environ.setdefault("PXR_USDC_EMIT_DEPRECATION_WARNINGS", "0")

from pxr import Gf, Sdf, Usd, UsdGeom, UsdShade, UsdUtils  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODELS = os.path.join(ROOT, "Assets/Models/Devices")
MARKER = "pomology:mergedColours"
ROOT_PATH = Sdf.Path("/Product")
MODEL = "Model"
# GitHub rejects files over this size.
SIZE_LIMIT = 100_000_000
# The colour a variant-less `Product.usdz` holds, for folders whose devices shipped in only one we have.
FINISH = "pomology:finish"

# Devices that share an enclosure but not its colours. No picker may offer a colour its device never
# shipped in, so each set of colours gets a folder of its own, holding the finishes in `Assets/Data`
# that there's a model for. The folders of one enclosure share their sources: a new `<Finish>.usdz`
# dropped into any of them reaches every folder whose devices shipped in it. A new device that uses
# one of these folders goes in its list here and in `CatalogueModels.folderPath`.
SPLITS: list[dict[str, list[str]]] = [
	{
		"HomePod/HomePod (2nd generation)": ["HomePod (2nd gen)"],
		"HomePod/HomePod (1st generation)": ["HomePod (1st gen)"],
	},
	{
		"HomePod/HomePod mini": ["HomePod mini"],
		"HomePod/HomePod mini 2": ["HomePod mini 2"],
	},
	{
		"Mac/MacBook Air (13-inch, Flat Edge)": ["MacBook Air (13-inch, M2)", "MacBook Air (13-inch, M3)"],
		"Mac/MacBook Air (13-inch, M4)": ["MacBook Air (13-inch, M4)", "MacBook Air (13-inch, M5)"],
	},
	{
		"Mac/MacBook Pro (14-inch, Liquid Retina XDR)": [
			f"MacBook Pro (14-inch, {chip})" for chip in ("M1 Pro", "M1 Max", "M2 Pro", "M2 Max", "M3")
		],
		"Mac/MacBook Pro (14-inch, M3 Pro)": [
			f"MacBook Pro (14-inch, {chip})"
			for chip in ("M3 Pro", "M3 Max", "M4", "M4 Pro", "M4 Max", "M5", "M5 Pro", "M5 Max", "M6")
		],
	},
	{
		"Mac/MacBook Pro (16-inch, Liquid Retina XDR)": [
			f"MacBook Pro (16-inch, {chip})" for chip in ("M1 Pro", "M1 Max", "M2 Pro", "M2 Max")
		],
		"Mac/MacBook Pro (16-inch, M3 Pro)": [
			f"MacBook Pro (16-inch, {chip})"
			for chip in ("M3 Pro", "M3 Max", "M4 Pro", "M4 Max", "M5 Pro", "M5 Max")
		],
	},
	{
		"Watch/Apple Watch Series 7": ["Apple Watch Series 7 (41mm)", "Apple Watch Series 7 (45mm)"],
		"Watch/Apple Watch Series 8": [
			f"Apple Watch Series {series} ({size}mm)" for series in (8, 9) for size in (41, 45)
		],
	},
	{
		"Watch/Apple Watch Ultra 2": ["Apple Watch Ultra 2", "Apple Watch Ultra 3", "Apple Watch Ultra 4"],
		"Watch/Apple Watch Ultra": ["Apple Watch Ultra"],
	},
	{
		"iPhone/iPhone 17e": ["iPhone 17e"],
		"iPhone/iPhone 16e": ["iPhone 16e"],
	},
	{
		"iPhone/iPhone SE (2nd generation)": ["iPhone SE (2nd gen)"],
		"iPhone/iPhone SE (3rd generation)": ["iPhone SE (3rd gen)"],
	},
]
# Folders shared by several devices, or not named after one, whose default must be a finish they all shipped in.
DEFAULTS = {
	"HomePod/HomePod (2nd generation)": "White",
	"Mac/iMac (24-inch)": "Blue",
	"Mac/MacBook Air (13-inch, Flat Edge)": "Silver",
	"Mac/MacBook Air (15-inch, Flat Edge)": "Silver",
	"Mac/MacBook Pro (13-inch, Touch Bar)": "Silver",
	"Mac/MacBook Pro (14-inch, Liquid Retina XDR)": "Silver",
	"Mac/MacBook Pro (16-inch, Liquid Retina XDR)": "Silver",
	"Watch/Apple Watch Series 7": "Midnight",
	"Watch/Apple Watch Series 10": "Jet Black",
	"Watch/Apple Watch Ultra 2": "Natural",
	"iPhone/iPhone SE (2nd generation)": "PRODUCT RED",
}


def variant_name(finish: str) -> str:
	"""Apple's spelling of a finish as a variant name: `(PRODUCT)RED` is `PRODUCT_RED`."""
	return re.sub(r"[^A-Za-z0-9]+", "_", finish).strip("_")


class Source:
	"""One finish's model: the layer it's in, and the path of its root prim there."""

	def __init__(self, label: str, file: str, variant: str | None = None):
		self.label = label
		self.file = file
		self.variant = variant
		self.package = zipfile.ZipFile(file)
		self.layer_name = self.package.namelist()[0]
		self.layer = Sdf.Layer.FindOrOpen(f"{file}[{self.layer_name}]")

	def texture(self, path: str) -> bytes | None:
		"""The texture's bytes, or `None` for one the source names but doesn't hold."""
		name = posixpath.normpath(posixpath.join(posixpath.dirname(self.layer_name), path))
		return self.package.read(name) if name in self.package.namelist() else None

	def stage(self) -> Usd.Stage:
		if self.variant is None:
			return Usd.Stage.Open(self.file)
		session = Sdf.Layer.CreateAnonymous()
		stage = Usd.Stage.Open(self.layer, session)
		stage.SetEditTarget(session)
		stage.GetPrimAtPath(ROOT_PATH).GetVariantSet("Color").SetVariantSelection(self.variant)
		return stage

	def root(self) -> Sdf.Path:
		if self.variant is None and not self.layer.customLayerData.get(FINISH):
			return Sdf.Path.absoluteRootPath.AppendChild(self.layer.defaultPrim)
		return ROOT_PATH.AppendChild(MODEL)


def check_mergeable(source: Source) -> None:
	"""Refuses anything that copying a prim tree wouldn't carry across."""
	if source.variant is not None:
		return
	if len(source.package.namelist()) > 1 and any(
		name.lower().endswith((".usd", ".usda", ".usdc", ".usdz")) for name in source.package.namelist()[1:]
	):
		raise ValueError("has more than one USD layer")
	if source.layer.subLayerPaths:
		raise ValueError("has sublayers")
	root = source.root()
	problems = []

	def visit(path: Sdf.Path):
		if not path.HasPrefix(root):
			return
		spec = source.layer.GetObjectAtPath(path)
		if isinstance(spec, Sdf.PrimSpec):
			for key in ("references", "payload", "inheritPaths", "specializes", "variantSetNames"):
				if spec.HasInfo(key):
					problems.append(f"{path} has {key}")
		elif isinstance(spec, (Sdf.RelationshipSpec, Sdf.AttributeSpec)):
			targets = spec.targetPathList if isinstance(spec, Sdf.RelationshipSpec) else spec.connectionPathList
			for target in targets.GetAddedOrExplicitItems():
				if not target.HasPrefix(root):
					problems.append(f"{path} points outside the model at {target}")

	source.layer.Traverse(Sdf.Path.absoluteRootPath, visit)
	if problems:
		raise ValueError("; ".join(problems[:3]))


def build(sources: dict[str, Source], default: str, staging: str) -> str:
	"""Writes the merged layer and its textures into `staging`, and returns the `.usdz` path."""
	stages = {name: source.stage() for name, source in sources.items()}
	units = {(UsdGeom.GetStageMetersPerUnit(s), UsdGeom.GetStageUpAxis(s)) for s in stages.values()}
	if len(units) > 1:
		raise ValueError(f"sources disagree on units or up axis: {units}")

	layer = Sdf.Layer.CreateNew(os.path.join(staging, "Product.usdc"))
	chosen = sources[default].layer
	for key in chosen.pseudoRoot.ListInfoKeys():
		if key not in ("defaultPrim", "documentation", "comment", "owner"):
			layer.pseudoRoot.SetInfo(key, chosen.pseudoRoot.GetInfo(key))
	data = dict(layer.customLayerData)
	data[MARKER] = True
	data.pop(FINISH, None)
	if len(sources) == 1:
		# One colour needs no picker, so no variant set.
		data[FINISH] = default
	layer.customLayerData = data
	layer.defaultPrim = ROOT_PATH.name

	root = Sdf.CreatePrimInLayer(layer, ROOT_PATH)
	root.specifier = Sdf.SpecifierDef
	root.typeName = "Xform"
	root.kind = "assembly"
	variant_set = None
	if len(sources) > 1:
		variant_set = Sdf.VariantSetSpec(root, "Color")
		root.variantSetNameList.prependedItems = ["Color"]
		root.variantSelections["Color"] = default

	textures: set[str] = set()
	for name, source in sources.items():
		copy = Sdf.Layer.CreateAnonymous(".usdc")
		copy.TransferContent(source.layer)

		def rename(path: str, source=source) -> str:
			if not path:
				return path
			data = source.texture(path)
			if data is None:
				# Already broken in Apple's file; left as it was.
				return path
			new = f"textures/{hashlib.sha1(data).hexdigest()[:20]}{posixpath.splitext(path)[1].lower()}"
			if new not in textures:
				textures.add(new)
				os.makedirs(os.path.join(staging, "textures"), exist_ok=True)
				with open(os.path.join(staging, new), "wb") as handle:
					handle.write(data)
			return "./" + new

		# Only the tree being copied, so textures used by other variants aren't pulled in twice.
		source_path = source.root()
		if source.variant is not None:
			source_path = ROOT_PATH.AppendVariantSelection("Color", source.variant).AppendChild(MODEL)
		isolated = Sdf.Layer.CreateAnonymous(".usdc")
		Sdf.CreatePrimInLayer(isolated, ROOT_PATH)
		if not Sdf.CopySpec(copy, source_path, isolated, ROOT_PATH.AppendChild(MODEL)):
			raise ValueError(f"couldn't copy {name}")
		UsdUtils.ModifyAssetPaths(isolated, rename)

		parent = ROOT_PATH
		if variant_set:
			Sdf.VariantSpec(variant_set, name)
			parent = ROOT_PATH.AppendVariantSelection("Color", name)
		if not Sdf.CopySpec(isolated, ROOT_PATH.AppendChild(MODEL), layer, parent.AppendChild(MODEL)):
			raise ValueError(f"couldn't add the {name} colour")
	layer.Save()

	output = os.path.join(staging, "Product.usdz")
	writer = Sdf.ZipFileWriter.CreateNew(output)
	for name in ["Product.usdc", *sorted(textures)]:
		path = os.path.join(staging, name)
		# A fixed date, so the zip doesn't record when it was made.
		os.utime(path, (315_576_000, 315_576_000))
		writer.AddFile(path, name)
	writer.Save()
	return output


def value_key(value, texture) -> str:
	if isinstance(value, Sdf.AssetPath):
		data = texture(value.path) if value.path else None
		return value.path if data is None else hashlib.sha1(data).hexdigest()
	if isinstance(value, Sdf.AssetPathArray):
		return repr([value_key(item, texture) for item in value])
	if hasattr(value, "__len__") and hasattr(value, "__getitem__") and type(value).__name__.endswith("Array"):
		return hashlib.sha1(repr(list(value)).encode()).hexdigest()
	return repr(value)


def describe(stage: Usd.Stage, root: Sdf.Path, texture) -> tuple[dict, list]:
	"""Everything about each prim under `root`, by its path from there, and the model's world bounds."""
	prims = {}
	bounds = Gf.Range3d()
	transforms = UsdGeom.XformCache()

	def relative(path: Sdf.Path) -> str:
		return str(path.MakeRelativePath(root))

	for prim in Usd.PrimRange(stage.GetPrimAtPath(root), Usd.PrimAllPrimsPredicate):
		entry = {
			"type": prim.GetTypeName(),
			"active": prim.IsActive(),
			"schemas": str(prim.GetMetadata("apiSchemas")),
			"instanceable": prim.IsInstanceable(),
		}
		for attribute in prim.GetAuthoredAttributes():
			samples = attribute.GetTimeSamples()
			entry[attribute.GetName()] = (
				value_key(attribute.Get(), texture),
				[(time, value_key(attribute.Get(time), texture)) for time in samples],
				[relative(p) for p in attribute.GetConnections()],
				repr(attribute.GetColorSpace()),
				repr(attribute.GetMetadata("interpolation")),
				repr(attribute.GetMetadata("elementSize")),
			)
		for relationship in prim.GetAuthoredRelationships():
			entry[relationship.GetName()] = [relative(p) for p in relationship.GetTargets()]
		if prim.IsA(UsdGeom.Imageable):
			entry["visibility"] = UsdGeom.Imageable(prim).ComputeVisibility()
		if prim.IsA(UsdGeom.Mesh) or prim.IsA(UsdGeom.Subset):
			material = UsdShade.MaterialBindingAPI(prim).ComputeBoundMaterial()[0]
			entry["material"] = relative(material.GetPath()) if material else None
		if prim.IsA(UsdGeom.Mesh):
			matrix = transforms.GetLocalToWorldTransform(prim)
			entry["world"] = repr(matrix)
			points = UsdGeom.Mesh(prim).GetPointsAttr().Get(Usd.TimeCode.EarliestTime())
			if points and prim.IsActive() and entry["visibility"] != "invisible":
				local = Gf.Range3d()
				for point in points:
					local.UnionWith(Gf.Vec3d(point))
				bounds.UnionWith(Gf.BBox3d(local, matrix).ComputeAlignedRange())
		prims[relative(prim.GetPath())] = entry
	return prims, [list(bounds.GetMin()), list(bounds.GetMax())]


def compare(source: Source, merged: Source) -> list[float]:
	before, after = source.stage(), merged.stage()
	if (UsdGeom.GetStageMetersPerUnit(before), UsdGeom.GetStageUpAxis(before)) != (
		UsdGeom.GetStageMetersPerUnit(after), UsdGeom.GetStageUpAxis(after)
	):
		raise ValueError(f"{source.label}: units or up axis changed")
	old, old_bounds = describe(before, source.root(), source.texture)
	new, new_bounds = describe(after, merged.root(), merged.texture)
	if old != new:
		paths = sorted(p for p in old.keys() | new.keys() if old.get(p) != new.get(p))
		detail = {k for k in (old.get(paths[0]) or {}).keys() | (new.get(paths[0]) or {}).keys()
			if (old.get(paths[0]) or {}).get(k) != (new.get(paths[0]) or {}).get(k)}
		raise ValueError(f"{source.label}: {len(paths)} prims differ, first {paths[0]} in {sorted(detail)}")
	if old_bounds != new_bounds:
		raise ValueError(f"{source.label}: bounds changed from {old_bounds} to {new_bounds}")
	return [round(high - low, 3) for low, high in zip(*old_bounds)]


def arkit_problems(path: str) -> set[str]:
	"""`usdchecker --arkit` findings, without the file and prim names that differ between files."""
	result = subprocess.run(["/usr/bin/usdchecker", "--arkit", path], capture_output=True, text=True)
	problems = set()
	for line in (result.stdout + result.stderr).splitlines():
		line = line.strip()
		if not line.startswith(("Error", "Warning:", "Fail")) or line == "Failed!" or "deprecated version" in line:
			continue
		line = re.sub(r"<[^>]*>|@[^@]*@|'[^']*'|\"[^\"]*\"|\([^()]*\)|\S*/\S*|\[[^\]]*\]", "…", line)
		problems.add(line)
	return problems


def finishes_by_device() -> dict[str, list[str]]:
	devices = {}
	for path in glob.glob(os.path.join(ROOT, "Assets/Data/Devices/**/*.json"), recursive=True):
		with open(path) as handle:
			device = json.load(handle)
		devices[device["name"].replace(" gen)", " generation)")] = [f["name"] for f in device.get("finishes") or []]
	return devices


def choose_default(folder: str, colours: list[str], members: list[str], devices: dict[str, list[str]]) -> str:
	wanted = [DEFAULTS[folder]] if folder in DEFAULTS else []
	for name in members or [folder.split("/", 1)[1]]:
		wanted += devices.get(name.replace(" gen)", " generation)"), [])
	for finish in wanted:
		if variant_name(finish) in colours:
			return variant_name(finish)
	raise ValueError(f"no default finish for {folder}: add it to DEFAULTS")


def is_merged(path: str) -> bool:
	layer = Source("Product", path).layer
	return bool(layer.customLayerData.get(MARKER))


def colours_in(product: str) -> dict[str, Source]:
	"""The colours a `Product.usdz` this script wrote already holds."""
	source = Source("Product", product)
	if not source.layer.customLayerData.get(MARKER):
		raise ValueError("Apple's own Product.usdz has other files beside it, which it wasn't given")
	finish = source.layer.customLayerData.get(FINISH)
	if finish:
		return {finish: Source(finish, product)}
	names = source.layer.GetPrimAtPath(ROOT_PATH).variantSets["Color"].variants.keys()
	return {name: Source(name, product, variant=name) for name in names}


def shipped(folder: str, members: list[str], pool: list[str], devices: dict[str, list[str]]) -> list[str]:
	"""The colours of `pool` that the folder's devices shipped in, which must be the same for each."""
	sets = {}
	for name in members:
		key = name.replace(" gen)", " generation)")
		if key not in devices:
			raise ValueError(f"SPLITS names {name}, which isn't in Assets/Data")
		finishes = {variant_name(finish) for finish in devices[key]}
		sets[name] = [colour for colour in pool if colour in finishes]
	if len({tuple(colours) for colours in sets.values()}) != 1:
		raise ValueError(f"{folder}'s devices shipped in different colours, so split them in SPLITS: {sets}")
	if not sets[members[0]]:
		raise ValueError(f"there's no model for any colour of {folder}'s devices")
	return sets[members[0]]


def merge(family: dict[str, list[str]], keep: bool, devices: dict[str, list[str]]) -> tuple[int, int]:
	"""Merges one folder, or the folders of one enclosure whose devices differ in colour.

	`family` maps each folder to its devices, which are empty for a folder that takes every colour.
	Returns the bytes before and after, both zero when there was nothing to do.
	"""
	pool: dict[str, Source] = {}
	held: dict[str, list[str]] = {}
	loose: dict[str, str] = {}
	files: list[str] = []
	added: dict[str, Source] = {}
	for folder in family:
		directory = os.path.join(MODELS, folder)
		found = sorted(glob.glob(os.path.join(glob.escape(directory), "*.usdz")))
		files += found
		product = os.path.join(directory, "Product.usdz")
		others = [file for file in found if file != product]
		if product in found:
			# Apple's own Product.usdz, on its own, is left alone.
			if not others and not is_merged(product):
				return 0, 0
			existing = colours_in(product)
			held[folder] = list(existing)
			for name, source in existing.items():
				pool.setdefault(name, source)
		for file in others:
			label = os.path.splitext(os.path.basename(file))[0]
			name = variant_name(label)
			if name in added and not filecmp.cmp(added[name].file, file, shallow=False):
				raise ValueError(f"two different {label}.usdz files: {added[name].file} and {file}")
			added[name] = Source(label, file)
			loose[file] = name
	if not loose and (not held or len(family) == 1):
		return 0, 0
	if not held and len(family) == 1 and len(loose) < 2:
		return 0, 0
	pool.update(added)
	pool = dict(sorted(pool.items()))

	wanted = {
		folder: shipped(folder, members, list(pool), devices) if members else list(pool)
		for folder, members in family.items()
	}
	unwanted = sorted(set(added) - {colour for colours in wanted.values() for colour in colours})
	if unwanted:
		raise ValueError(f"no device here shipped in {', '.join(unwanted)}")
	# A new file reaches, or replaces a colour in, every folder that offers it.
	changed = [folder for folder in family if held.get(folder) != wanted[folder] or set(wanted[folder]) & set(added)]
	if not changed:
		return 0, 0
	for source in pool.values():
		check_mergeable(source)

	before = sum(os.path.getsize(file) for file in files)
	known = set().union(*(arkit_problems(file) for file in files))
	reports = []
	with tempfile.TemporaryDirectory() as staging:
		outputs = {}
		for index, folder in enumerate(changed):
			sources = {name: pool[name] for name in wanted[folder]}
			default = choose_default(folder, wanted[folder], family[folder], devices)
			work = os.path.join(staging, str(index))
			os.mkdir(work)
			output = build(sources, default, work)
			single = len(sources) == 1
			bounds = {
				name: compare(source, Source(name, output, variant=None if single else name))
				for name, source in sources.items()
			}
			new = arkit_problems(output) - known
			if new:
				raise ValueError("new usdchecker findings: " + " | ".join(sorted(new)))
			outputs[folder] = output
			sizes = sorted({tuple(size) for size in bounds.values()})
			reports.append(f"{folder}: {', '.join(sources)} (default {default})\n"
				f"  {os.path.getsize(output) / 1e6:.1f} MB; bounds {' / '.join(map(str, map(list, sizes)))}")
			if os.path.getsize(output) > SIZE_LIMIT:
				reports.append(f"  OVER {SIZE_LIMIT / 1e6:.0f} MB")
		# Nothing is replaced until every folder's file has verified.
		for folder, output in outputs.items():
			os.makedirs(os.path.join(MODELS, folder), exist_ok=True)
			shutil.move(output, os.path.join(MODELS, folder, "Product.usdz"))
	if not keep:
		for file in loose:
			os.remove(file)

	after = sum(
		os.path.getsize(path)
		for folder in family
		for path in glob.glob(os.path.join(glob.escape(os.path.join(MODELS, folder)), "Product.usdz"))
	)
	print("\n".join(reports))
	if known:
		print(f"  usdchecker, already in the sources: {' | '.join(sorted(known))}")
	return before, after


def main() -> None:
	parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
	parser.add_argument("--keep-sources", action="store_true")
	parser.add_argument("--only", default="")
	options = parser.parse_args()

	devices = finishes_by_device()
	split = {folder for family in SPLITS for folder in family}
	families = SPLITS + [
		{folder: []}
		for folder in sorted(os.path.relpath(d, MODELS) for d in glob.glob(os.path.join(MODELS, "*", "*")))
		if folder not in split
	]
	failures = []
	totals = [0, 0]
	for family in families:
		if not any(options.only in folder for folder in family):
			continue
		try:
			result = merge(family, options.keep_sources, devices)
		except Exception as error:  # One bad folder is left as it was; the rest still merge.
			failures.append(f"{next(iter(family))}: {error}")
			continue
		totals = [total + value for total, value in zip(totals, result)]
	print(f"Total: {totals[0] / 1e6:.1f} MB -> {totals[1] / 1e6:.1f} MB")
	if failures:
		sys.exit("Left as they were:\n  " + "\n  ".join(failures))


if __name__ == "__main__":
	main()
