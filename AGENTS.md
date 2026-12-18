# Pomology

A native SwiftUI catalogue of Apple hardware for iPhone, iPad and Mac, starting with the iPhone 8.

## Rules

- Don't build with `xcodebuild`. The person you're working for builds in Xcode, so leave building to them.
- Don't run `xcodegen` or any other project generator. Edit `Pomology.xcodeproj` the way Xcode would, because a generator would overwrite the project's hand-made settings. New files inside `Pomology/` are picked up automatically.
- Never invent a spec. The catalogue is only worth anything if every value is true and sourced. Unknown is `null`, never `false`, and only properties marked `nullable` in `properties.json` can be unknown.
- Device photos live in the repo as imagesets, so the app never breaks when a site changes. iPhone, iPad, Mac, Watch and band photos are in the `PomologyAssets` packages, and the rest are in `Special/Assets.xcassets`. Don't link an image to an outside site.
- Neither photo catalogue ships in the app. The Publish data workflow puts the data and photos on the `data` branch after Check passes on `main`, and the app downloads changed data files and photos as it needs them (`Pomology/Support/Remote`). Pictures the app needs offline, such as logos and badges, go in `Special/Bundled.xcassets`. Changing how the data is read in a way older apps can't follow means raising `RemoteCatalogue.schema`.
- Specs are data. Adding one means adding a property to `Pomology/Data/properties.json`, not changing Swift, so the validator and every screen pick it up without code changes.
- Use Australian spelling in text people see, because the app is in Australian English.
- iPhone, iPad and Mac share one interface. Adapt to the width of the window, never the kind of device, so resized windows behave on every device.
- The app doesn't support visionOS, and has no native Mac window tabs. This is about the app's platforms only, not the catalogue, so Apple products like Vision Pro can still be catalogued.

## Replies

- Don't list which files you modified, added or deleted unless it's something the user urgently needs to know.
- Don't give low-level implementation details (such as exact SwiftUI modifiers used) unless we're actively discussing those details.
- Keep summaries short. If you did what was asked, don't restate the request or write a verbose list explaining what you did.

## Data

`Docs/collecting-data.md` explains how to add devices, and the catalogue is checked against `Schemas/`. It's long, so read only the sections you need (list them with `grep -n '^#' Docs/collecting-data.md`):

- Photo jobs: only `Images`. Don't read the rest.
- Adding or editing a device, part or system: `Where things are`, `Values`, `Writing` and `Report`, plus the section for that kind of device. Add `Sources` when you're looking things up.
- Events, beta timelines and operating systems each have their own section.

## Checks

Run `scripts/check.sh` before you finish. It runs the formatting, data, decoding and symbol checks, and the Stop hook runs it too. It reads the catalogue with the app's own model files, so a file the app can't read fails here first.

- `cd Tools && bun run unknowns` lists every `null` left, by property.
- `python3 Tools/check_quotes.py` checks that quotes appear on the pages they cite. It takes minutes because it downloads every page, so it isn't part of `scripts/check.sh`. Run it when you add or edit quotes.
- `.claude/skills/verify` says how to confirm a data change works.
