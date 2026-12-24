#!/bin/sh
# Builds FuzzyMatch + the app's real search engine and runs the search quality test suite
# against Assets/Data. No xcodebuild required.
# Run from anywhere: Tools/check_search.sh
set -eu
cd "$(dirname "$0")/.."

FUZZY_DIR="$(find "$HOME/Library/Developer/Xcode/DerivedData" -maxdepth 6 -type d -path "*/SourcePackages/checkouts/FuzzyMatch/Sources/FuzzyMatch" 2>/dev/null | head -n 1)"
if [ -z "$FUZZY_DIR" ]; then
	echo "error: FuzzyMatch checkout not found in DerivedData" >&2
	exit 1
fi

build="$(mktemp -d)"
trap 'rm -rf "$build"' EXIT

# 1. Build FuzzyMatch as a Swift module.
FUZZY_SOURCES="$(find "$FUZZY_DIR" -name "*.swift" ! -path "*/Highlighting/FuzzyMatcher+AttributedString.swift")"
swiftc -parse-as-library -emit-module -emit-library \
	-module-name FuzzyMatch \
	-emit-module-path "$build/FuzzyMatch.swiftmodule" \
	-o "$build/libFuzzyMatch.dylib" \
	$FUZZY_SOURCES

# 2. Build the app's model + search files + test suite linked against FuzzyMatch.
swiftc -parse-as-library \
	-I "$build" -L "$build" -lFuzzyMatch \
	-Xlinker -rpath -Xlinker "$build" \
	-o "$build/check-search" \
	Pomology/Model/JSONValue.swift \
	Pomology/Model/Property.swift \
	Pomology/Model/FinishAppearance.swift \
	Pomology/Model/Device.swift \
	Pomology/Model/BandChart.swift \
	Pomology/Model/OperatingSystem.swift \
	Pomology/Model/Event.swift \
	Pomology/Model/BetaTimeline.swift \
	Pomology/Model/Glossary.swift \
	Pomology/Model/Wallpaper.swift \
	Pomology/Model/VisionEnvironment.swift \
	Pomology/Model/Leadership.swift \
	Pomology/Model/Service.swift \
	Pomology/Model/RepairPrices.swift \
	Pomology/Model/LifecycleStatus.swift \
	Pomology/Model/CatalogueRecord.swift \
	Pomology/Model/CatalogueContents.swift \
	Pomology/Model/Benchmark.swift \
	Pomology/Model/ChipPerformance.swift \
	Pomology/Model/Catalogue.swift \
	Pomology/Support/CurrentDevice.swift \
	Pomology/Support/FuzzyTextSearch.swift \
	Pomology/Support/DeviceSearch.swift \
	Pomology/Support/GlobalSearch.swift \
	Tools/check_search.swift

"$build/check-search" "$@"
