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
    uv run Tools/merge_models.py --thumbnails <dir>   # render every variant of every merged file

To add a colour later, drop `<Finish>.usdz` beside the merged `Product.usdz` and run this again.
A file named after an existing variant replaces it. Apple's own multi-variant `Product.usdz` files
aren't touched.

Each variant holds its finish's whole model under `/Product/Model`, so finishes whose meshes or
hierarchy differ stay correct and materials can't cross. Meshes that are the same are still stored
once, because a `.usdc` file writes identical arrays only once, and textures are stored once by
content. A source is deleted only after its variant matches it prim for prim and `usdchecker
--arkit` reports nothing that the sources didn't.
"""

import argparse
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
# Folders shared by several devices, or not named after one, whose default must be a finish they all shipped in.
DEFAULTS = {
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
		if self.variant is None:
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
	layer.customLayerData = data
	layer.defaultPrim = ROOT_PATH.name

	root = Sdf.CreatePrimInLayer(layer, ROOT_PATH)
	root.specifier = Sdf.SpecifierDef
	root.typeName = "Xform"
	root.kind = "assembly"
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
		source_path = source.root() if source.variant is None else ROOT_PATH.AppendVariantSelection("Color", source.variant).AppendChild(MODEL)
		isolated = Sdf.Layer.CreateAnonymous(".usdc")
		Sdf.CreatePrimInLayer(isolated, ROOT_PATH)
		if not Sdf.CopySpec(copy, source_path, isolated, ROOT_PATH.AppendChild(MODEL)):
			raise ValueError(f"couldn't copy {name}")
		UsdUtils.ModifyAssetPaths(isolated, rename)

		Sdf.VariantSpec(variant_set, name)
		variant_path = ROOT_PATH.AppendVariantSelection("Color", name)
		if not Sdf.CopySpec(isolated, ROOT_PATH.AppendChild(MODEL), layer, variant_path.AppendChild(MODEL)):
			raise ValueError(f"couldn't add the {name} variant")
	layer.Save()

	output = os.path.join(staging, "Product.usdz")
	writer = Sdf.ZipFileWriter.CreateNew(output)
	for name in ["Product.usdc", *sorted(textures)]:
		path = os.path.join(staging, name)
		# A fixed date, so the same sources always give the same file and R2 isn't sent it again.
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


def choose_default(folder: str, labels: dict[str, str], devices: dict[str, list[str]]) -> str:
	wanted = [DEFAULTS[folder]] if folder in DEFAULTS else devices.get(folder.split("/", 1)[1], [])
	for finish in wanted:
		if variant_name(finish) in labels:
			return variant_name(finish)
	raise ValueError("no default finish: add this folder to DEFAULTS")


def is_merged(path: str) -> bool:
	layer = Source("Product", path).layer
	return bool(layer.customLayerData.get(MARKER))


def merge(directory: str, keep: bool, devices: dict[str, list[str]]) -> str | None:
	folder = os.path.relpath(directory, MODELS)
	files = sorted(glob.glob(os.path.join(glob.escape(directory), "*.usdz")))
	product = os.path.join(directory, "Product.usdz")
	loose = [f for f in files if f != product]
	if product in files:
		if not loose:
			return None
		if not is_merged(product):
			raise ValueError("Apple's own Product.usdz has other files beside it, which it wasn't given")
	elif len(loose) < 2:
		return None

	sources: dict[str, Source] = {}
	labels: dict[str, str] = {}
	if product in files:
		merged = Source("Product", product)
		for name in merged.layer.GetPrimAtPath(ROOT_PATH).variantSets["Color"].variants.keys():
			sources[name] = Source(name, product, variant=name)
			labels[name] = name
	for file in loose:
		label = os.path.splitext(os.path.basename(file))[0]
		sources[variant_name(label)] = Source(label, file)
		labels[variant_name(label)] = label
	sources = dict(sorted(sources.items()))
	for source in sources.values():
		check_mergeable(source)
	default = choose_default(folder, labels, devices)

	before = sum(os.path.getsize(f) for f in files)
	with tempfile.TemporaryDirectory() as staging:
		output = build(sources, default, staging)
		bounds = {name: compare(source, Source(name, output, variant=name)) for name, source in sources.items()}

		known = set().union(*(arkit_problems(f) for f in files))
		new = arkit_problems(output) - known
		if new:
			raise ValueError("new usdchecker findings: " + " | ".join(sorted(new)))

		after = os.path.getsize(output)
		shutil.move(output, product)
	if not keep:
		for file in loose:
			os.remove(file)

	sizes = sorted({tuple(b) for b in bounds.values()})
	print(f"{folder}: {', '.join(sources)} (default {default})")
	print(f"  {before / 1e6:.1f} MB -> {after / 1e6:.1f} MB; bounds {' / '.join(map(str, map(list, sizes)))}")
	if known:
		print(f"  usdchecker, already in the sources: {' | '.join(sorted(known))}")
	if after > SIZE_LIMIT:
		print(f"  OVER {SIZE_LIMIT / 1e6:.0f} MB")
	return f"{before} {after}"


def thumbnails(directory: str, destination: str) -> None:
	"""Renders each variant off screen with Quick Look, through copies that select it by default."""
	for product in sorted(glob.glob(os.path.join(glob.escape(directory), "Product.usdz"))):
		if not is_merged(product):
			continue
		folder = os.path.basename(directory)
		source = Source("Product", product)
		for name in source.layer.GetPrimAtPath(ROOT_PATH).variantSets["Color"].variants.keys():
			with tempfile.TemporaryDirectory() as staging:
				layer = Sdf.Layer.CreateNew(os.path.join(staging, "Product.usdc"))
				layer.TransferContent(source.layer)
				layer.GetPrimAtPath(ROOT_PATH).variantSelections["Color"] = name
				layer.Save()
				copy = os.path.join(staging, f"{folder} - {name}.usdz")
				writer = Sdf.ZipFileWriter.CreateNew(copy)
				writer.AddFile(layer.realPath, "Product.usdc")
				for entry in source.package.namelist()[1:]:
					writer.AddFile(source.package.extract(entry, staging), entry)
				writer.Save()
				subprocess.run(["/usr/bin/qlmanage", "-t", "-s", "600", "-o", destination, copy], capture_output=True)


def main() -> None:
	parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
	parser.add_argument("--keep-sources", action="store_true")
	parser.add_argument("--only", default="")
	parser.add_argument("--thumbnails", metavar="DIR")
	options = parser.parse_args()

	devices = finishes_by_device()
	directories = [d for d in sorted(glob.glob(os.path.join(MODELS, "*", "*"))) if options.only in d]
	if options.thumbnails:
		os.makedirs(options.thumbnails, exist_ok=True)
		for directory in directories:
			thumbnails(directory, os.path.abspath(options.thumbnails))
		return

	failures = []
	totals = [0, 0]
	for directory in directories:
		try:
			result = merge(directory, options.keep_sources, devices)
		except Exception as error:  # One bad folder is left as it was; the rest still merge.
			failures.append(f"{os.path.relpath(directory, MODELS)}: {error}")
			continue
		if result:
			totals = [total + int(value) for total, value in zip(totals, result.split())]
	print(f"Total: {totals[0] / 1e6:.1f} MB -> {totals[1] / 1e6:.1f} MB")
	if failures:
		sys.exit("Left as they were:\n  " + "\n  ".join(failures))


if __name__ == "__main__":
	main()
