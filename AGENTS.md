# Pomology

A native SwiftUI catalogue of Apple hardware for iPhone, iPad and Mac, starting with the iPhone 8.

## Rules

- Never build with `xcodebuild`.
- Never run `xcodegen` or any other project generator. Edit `Pomology.xcodeproj` the way Xcode would. New files inside `Pomology/` are picked up automatically.
- Never invent a spec. Unknown is `null`, never `false`, and only properties marked `nullable` in `properties.json` can be unknown.
- Device photos always live in the repo, as imagesets in `Special/Assets.xcassets`. Never link an image to an outside site.
- Specs are data. Adding one means adding a property to `Pomology/Data/properties.json`, not changing Swift.
- Use tabs and Australian spelling in text people see.
- iPhone, iPad and Mac share one interface. Adapt to the width of the window, never the kind of device.
- No visionOS: the app doesn't support visionOS. This is about the app's platforms only, not the catalogue, so Apple products like Vision Pro can still be catalogued. No native Mac window tabs.

## Replies

- Never list which files you modified, added or deleted unless it's something the user urgently needs to know.
- Don't give low-level implementation details (such as exact SwiftUI modifiers used) unless we're actively discussing those details.
- Keep summaries short. If you did what was asked, don't restate the request or write a verbose list explaining what you did.

## Where things are

- `Pomology/Model` reads the catalogue. `SpecRow` is what the list, table, device page and Compare all show.
- `Pomology/Views` has the screens, one folder per tab (plus `Root` and `Shared`), and `Pomology/Support` has settings, units and formatting.
- `Pomology/Views/Events` is the timeline of Apple's events and their pages. It's reached from More, or the app menu on Mac.
- `Pomology/Views/More/BetasView.swift` is Beta Timelines: every beta of every platform's updates, from `Pomology/Data/Betas`. It's reached from More, or the app menu on Mac.
- `Pomology/Data` is the catalogue, checked against `Schemas/`.
- `Special` holds one-off project files: the asset catalogue, entitlements and app icon.
- `Docs/collecting-data.md` explains how to add devices. Read it before touching `Pomology/Data`.

## Checks

- Data: `cd Tools && bun install && bun run validate && bun test`
- Unknown values: `cd Tools && bun run unknowns` lists every `null` left, by property.
- Catalogue decoding: `Tools/check_catalogue.sh`. Run it after every change to `Pomology/Data`, before you finish. It reads the catalogue with the app's own model files, so a file the app can't read fails here first.
- Quotes: `python3 Tools/check_quotes.py` and `swift Tools/check_symbols.swift`
- App: don't build it from the command line. Leave building to the person you're working for.
