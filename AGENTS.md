# Pomology

A native SwiftUI catalogue of Apple hardware for iPhone, iPad and Mac, starting with the iPhone 8.

## Rules

- Never use `xcodebuild`. Build with the Xcode MCP's `BuildProject` instead, as described in Swift changes. Never launch the app: the person you're working for runs it from Xcode.
- Don't run `xcodegen` or any other project generator. Edit `Pomology.xcodeproj` the way Xcode would, because a generator would overwrite the project's hand-made settings. New files inside `Pomology/` are picked up automatically.
- Never invent a spec. The catalogue is only worth anything if every value is true and sourced. Unknown is `null`, never `false`, and only properties marked `nullable` in `properties.json` can be unknown.
- Everything the app shows lives in `Assets`: data in `Assets/Data`, photos in `Assets/Photos`, each photo named by its asset name (`Assets/Photos/Devices/iPhone/iPhone 17 Pro/Silver.heic` is `Devices/iPhone/iPhone 17 Pro/Silver`), with a dark version beside it as `<name>~dark.<ext>`. Don't link an image to an outside site.
- Photos, 3D models, wallpapers, Environments and the Bandbreite chart are hidden in the app unless `Special/Cleared.json` lists them with the right we have to use them. Never add an entry without that right in writing from the person you're working for. Logos that aren't ours are in `Withheld/`, outside the app, and `Image(custom:)` draws a system symbol instead. `Docs/withheld-content.md` explains it all. This is the `app-store` branch: work happens on `main` and is merged in here, never the other way.
- None of it ships in the app. When a push to `main` changes `Assets`, the Publish data workflow uploads the new files to Cloudflare R2, and the app downloads the collections each person picks (`Pomology/Support/Remote`). A new folder in `Assets` needs a collection in `COLLECTIONS` in `Tools/publish_remote.py`, or the publish stops. Pictures the app needs with no download, such as our own symbols, go in `Special/Bundled.xcassets`. Changing how the data is read in a way older apps can't follow means raising `RemoteCatalogue.schema`.
- Whenever the user tells you to use a symbol whose name ends in `.svg` (for example `apple.podcasts.svg`), that file is in `~/Documents/` and is a custom SF Symbol you should import into `Special/Bundled.xcassets/Symbols/<name>.symbolset/` and use as a custom symbol image.
- Specs are data. Adding one means adding a property to `Assets/Data/properties.json`, not changing Swift, so the validator and every screen pick it up without code changes.
- Use Australian spelling in text people see, because the app is in Australian English.
- iPhone, iPad and Mac share one interface. Adapt to the width of the window, never the kind of device, so resized windows behave on every device.
- The app doesn't support visionOS, and has no native Mac window tabs. This is about the app's platforms only, not the catalogue, so Apple products like Vision Pro can still be catalogued.

## Swift changes

- Read `Docs/DESIGN.md` before changing anything people see.
- When the change is finished, build once with the Xcode MCP's `BuildProject` and fix every error it causes. Checking single files with `XcodeRefreshCodeIssuesInFile` misses errors in other files. If someone else's unfinished work breaks the build, say so and leave it alone.
- For a visual change, render the view with `RenderPreview` and look at the picture before replying: light and dark, at phone and Mac widths. Add a small `#Preview` with real catalogue data if the view has none. Previews can't show gestures, or animation between states, so say what still needs trying in Xcode.
- When subagents write the Swift, only the last one to finish builds, so builds don't run over each other.
- Numbers that need tuning by eye (padding, blur, radius, animation) go in the debug tuning panel, `Pomology/Views/Debug/Tuning.swift`, so they can be adjusted live. Once the final values are given, write them into the code and remove the entries.
- If the same problem is still there after two fixes, stop patching. Explain why both failed, research it, and offer two different approaches before writing more code.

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

Keep testing minimal for most tasks — only run tests or checks when absolutely necessary for the task (or when asked). Don't run `scripts/check.sh` by default after every change — it's slow and runs everything (formatting, data validation, data tests, catalogue decoding and symbols). Only run `scripts/check.sh` when asked; when a check is genuinely needed, run only the targeted one relevant to what you changed (e.g. `cd Tools && bun run validate` for data edits, `Tools/check_catalogue.sh` for model edits, `swiftformat --lint .` for Swift formatting).

- `cd Tools && bun run unknowns` lists every `null` left, by property.
- `python3 Tools/check_quotes.py` checks that quotes appear on the pages they cite. It takes minutes because it downloads every page, so it isn't part of `scripts/check.sh`. Run it when you add or edit quotes.
- `.claude/skills/verify` says how to confirm a data change works.
