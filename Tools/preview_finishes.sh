#!/bin/sh
# Draws finishes with the app's own shader beside their photos, to check a recorded `appearance` by eye.
# Tools/preview_finishes.sh out.png Assets/Data/Devices/Watch/apple-watch-ultra-3.json
# Takes device files, or a list such as Pomology/Views/Debug/FinishSamples.json. Finishes with no appearance are skipped.
set -eu
cd "$(dirname "$0")/.."
build="$(mktemp -d)"
trap 'rm -rf "$build"' EXIT
swiftc -parse-as-library -o "$build/preview" Pomology/Model/FinishAppearance.swift Tools/preview_finishes.swift
"$build/preview" "$@"
