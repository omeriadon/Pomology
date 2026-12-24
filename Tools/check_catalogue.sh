#!/bin/sh
# Builds the catalogue check from the app's own model files, then runs it.
# Run from anywhere: Tools/check_catalogue.sh
set -eu
cd "$(dirname "$0")/.."
build="$(mktemp -d)"
trap 'rm -rf "$build"' EXIT
# The decoding types, which the app compiles too, plus the checker. No app-only frameworks are needed.
swiftc -parse-as-library -o "$build/check-catalogue" \
	Pomology/Model/JSONValue.swift \
	Pomology/Model/Region.swift \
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
	Pomology/Model/ClearedContents.swift \
	Pomology/Support/Remote/Cleared.swift \
	Tools/check_catalogue.swift
"$build/check-catalogue"
