# 3D Models & AR Quick Look — Handoff

This document captures the current state of 3D `.usdz` models in Pomology and the next three tasks to carry out.

## Repo Rules to Remember
- Do **not** build with `xcodebuild` or run `xcodegen` (the user builds in Xcode; new Swift files under `Pomology/` are picked up automatically).
- Use Australian spelling in user-facing text.
- Run `scripts/check.sh` before finishing.

---

## Current State

### Assets & R2 Publishing
- **Location:** `Assets/Models/Devices/<Category>/<Model Name>/<Finish>.usdz` (or `Product.usdz` for multi-colour USD variant files).
- **Current inventory:** **228 `.usdz` files** (227 unique blobs on R2, **1.33 GB** total):
  - `iPhone`: 116 files (601.0 MB) across 31 models
  - `Mac`: 31 files (197.1 MB) across 12 enclosure folders
  - `iPad`: 32 files (196.2 MB) across 18 models
  - `Watch`: 20 files (133.8 MB) across 14 generations
  - `AirPods`: 12 files (85.7 MB) across 8 folders
  - `HomePod`: 8 files (66.7 MB) — HomePod (2nd gen) + HomePod mini
  - `Vision`: 2 files (23.1 MB) — Vision Pro (M2) + Vision Pro (M5)
  - `Displays`: 3 files (21.3 MB) — Pro Display XDR, Studio Display, Studio Display XDR
  - `HomeView`: 1 file (8.4 MB)
  - `Apple TV`: 1 file (3.1 MB) — Apple TV 4K (3rd gen)
  - `AirTags`: 2 files (1.5 MB) — AirTag + AirTag (2nd gen)
- **R2 pipeline (`Tools/publish_remote.py`):**
  - Publishes `index/models-<sha256>.json` and content-addressed blobs under `objects/<git blob hash>`.
  - Defines a dedicated `"models"` collection (`"title": "3D Models"`, `"group": "Devices"`, `"symbol": "spatial"`, `"models": ["Devices"]`) directly beneath `"devices"` in `COLLECTIONS`.
  - Already pushed to `origin/main` at commit `c1c6e9b`, triggering the `Publish data` GitHub Actions workflow to upload the models and updated manifest to R2.

### App Support (Local Uncommitted Changes on top of `c1c6e9b`)
- **Custom symbol:** `Special/Bundled.xcassets/spatial.symbolset/` (`spatial.svg`, SF Symbol template v3.0).
- **Remote sync & storage:**
  - `Pomology/Support/Remote/RemoteCatalogue.swift` — `Manifest.models`, `Collection.models`, `ModelEntry`, `ModelIndex`.
  - `Pomology/Support/Remote/CatalogueFiles.swift` — `offlineModels`, `modelCache`, `modelIndexURL`, `modelIndex()`, `offlineModelURL(for:)`, `cachedModelURL(for:)`, deduplicated `usage(state:)`.
  - `Pomology/Support/Remote/CatalogueSync.swift` — syncs `models.json` and `syncOfflineModels(_:onProgress:)`, plus skips re-decoding the catalogue when `state.files == files`.
  - `Pomology/Support/Remote/CatalogueStore.swift` — calls `syncOfflineModels`, throttles progress updates, moves online-merge decoding & `WidgetCenter.shared.reloadAllTimelines()` off `@MainActor`, cancels & supersedes in-flight downloads on new toggle changes.
  - `Pomology/Views/Catalogue/CatalogueDownloadsViews.swift` & `CatalogueUpdateViews.swift` — **3D Models** row under **Devices** using `Image("spatial")`, includes model bytes in estimates/row detail, handles `SyncProgress.Stage.models`.
- **Device & Part viewer:**
  - `Pomology/Support/Remote/CatalogueModels.swift` — resolves `Device` / `Part` to `[CatalogueModels.Option]`, fetches from offline storage → cache → R2 on demand, hard-links under a readable `.usdz` filename for Quick Look.
  - `Pomology/Views/Shared/ModelViewerButton.swift` — toolbar button using `Image("spatial")`; opens a finish `Menu` if multiple `.usdz` files exist, or opens `.quickLookPreview($previewURL)` directly if 1 file.
  - Wired into `Pomology/Views/Devices/DeviceView.swift` and `Pomology/Views/More/PartsView.swift`.

### Existing Multi-Variant USDZ Files (Apple Native `variantSet`s)
These 6 models already ship from Apple as a single `.usdz` with built-in Quick Look variant pickers:
- `iPhone/iPhone 18 Pro/Product.usdz` — `Color` (`Black`, `Silver`, `Glacier`, `Burgundy`)
- `iPhone/iPhone Duo/Product.usdz` — `Color` (`Star_White`, `Night_Sky`) + `Pose`
- `Mac/MacBook Neo/Product.usdz` — `Color` (`Blush`, `Citrus`, `Indigo`, `Silver`)
- `Mac/MacBook Pro (14-inch, PROLED XDR)/Product.usdz` — `Color` (`Silver`, `Space_Black`)
- `AirPods/AirPods Max (USB-C)/Product.usdz` — `Color` (`Blue`, `Midnight`, `Orange`, `Purple`, `Starlight`)
- `HomeView/Apple HomeView/Product.usdz` — `Color` (`Rose_Pink`, `Silver`, `Space_Gray`, `Starlight`)

All other multi-colour devices (iPhone 12–16, iMac 24", MacBook Air, MacBook Pro M1–M4, iPad 10/A16/Air/Pro, HomePod mini, AirPods Max Lightning, Watch Series 7/10/Ultra 2) are currently separate per-colour `.usdz` files.

---

## Tasks to Complete

### 1. Deduplicate Physically Identical Models Across Generations
Any devices that are physically identical to previous or future generations should share the same underlying `.usdz` model (removing duplicate `.usdz` files in `Assets/Models/` where appropriate and updating `CatalogueModels.folderPath(for:)` in `Pomology/Support/Remote/CatalogueModels.swift`).

Audit every device family in `Assets/Data/Devices/` and `Assets/Data/Parts/` against `Assets/Models/Devices/`, including but not limited to:
- **iPad Pro:** M4 and M5 13-inch (and check 11-inch / 3rd–6th gen 11" & 4th–6th gen 12.9" where enclosures match)
- **iPad Air:** M2, M3, M4 13-inch (M2 and M3 currently have separate ~30 MB folders; M4 already aliases M3 — check if 4th/5th gen Air and 10th gen / A16 iPad and 7th/8th/9th gen iPad and mini 6 / A17 Pro also share physical enclosures)
- **MacBook Pro:** 14" & 16" Liquid Retina XDR across M1–M6, 13" Touch Bar across 2018–M2 (already mostly consolidated — verify every model in `Assets/Data/Devices/Mac/` maps cleanly, and check 16" PROLED if applicable)
- **Apple Vision Pro:** M2 and M5 (currently two ~11 MB files: `Apple Vision Pro/Silver.usdz` and `Apple Vision Pro (M5)/Silver.usdz` — note M5 has Dual Knit Band vs M2 Solo Knit Band, confirm or unify as requested)
- **HomePod:** HomePod (1st generation) and HomePod (2nd generation) (currently only 2nd gen has `.usdz`; map 1st gen to it too) and HomePod mini / HomePod mini 2 (map HomePod mini 2 to HomePod mini)
- **Apple TV:** Map physically matching Apple TV 4K generations (and Apple TV HD if matching) to the Apple TV 4K `.usdz`
- **AirPods:** AirPods 4 and AirPods 5 already serve the exact same binary (`5.34 MB`); deduplicate the folder in `Assets/Models/Devices/AirPods/` and map AirPods 1/2/3/4/5 & AirPods Max Lightning/USB-C/2 where physically identical
- **HomeView:** Map `Apple HomeView (Wall Mounted)` if appropriate
- **Watch & iPhone:** Check for any physically identical generations (e.g., SE 1 / SE 2 / SE 3, Ultra 1 / Ultra 2 / Ultra 3, iPhone 13 / 14, etc.) and ensure every physically identical model maps to a single shared model rather than duplicating megabytes in `Assets/Models/`.

### 2. Convert Multi-Colour Per-Finish `.usdz` Sets into Single Multi-Variant `.usdz` Files
The user prefers Apple's built-in Quick Look variant switcher (like `iPhone Duo`, `iPhone 18 Pro`, `MacBook Neo`, etc., which supports `Color` and other variant sets such as `Pose`).

- Build a repeatable script (e.g. in `Tools/`) using USD (`usdcat` / `usdz` / `pxr` or Reality Composer / Xcode's USD Python tools) to combine each multi-colour device's separate `<Finish>.usdz` files into a **single `Product.usdz`** containing a `Color` `variantSet` that works natively with Apple's AR Quick Look variant picker on iOS/iPadOS and macOS.
- Deduplicate shared meshes/geometry across variants so total size drops substantially while preserving full PBR textures and exact physical scale.
- Preserve existing Apple native multi-variant files (`iPhone 18 Pro`, `iPhone Duo` with `Color` + `Pose`, `MacBook Neo`, `MacBook Pro (14-inch, PROLED XDR)`, `AirPods Max (USB-C)`, `Apple HomeView`) untouched.
- Update `ModelViewerButton` / `CatalogueModels` accordingly (once a device has a single `Product.usdz` with all colours built in, tapping the `spatial` toolbar button opens Quick Look directly without needing a separate finish picker menu first).
- Verify that the generated `Product.usdz` files open cleanly and show the native colour switcher in Quick Look.

### 3. Fix Floating Tab Bar Covering Quick Look on iOS
On iOS, Pomology renders a floating tab bar in its own window (`windowLevel = .normal + 1`), which currently sits **on top of** SwiftUI's `.quickLookPreview($previewURL)` presentation.

- Look at how `WindowSheet` in `Pomology/Views/Catalogue/CatalogueUpdateViews.swift` already solves this for sheets: it creates a `PassthroughWindow` at `windowLevel = .normal + 2` above the tab bar window and presents a `UIViewController` inside it.
- Implement a dedicated iOS Quick Look presenter (`QLPreviewController` presented from a `PassthroughWindow` at `windowLevel = .normal + 2` — matching `WindowSheet`'s pattern, with clean teardown on dismiss and proper `QLPreviewControllerDataSource` / `QLPreviewControllerDelegate` handling) so the Quick Look / AR view appears cleanly above the floating tab bar.
- If `QLPreviewController` / ARKit has any issues inside a secondary `UIWindow`, fall back to hiding/offsetting the floating tab bar while Quick Look is presented and restoring it on dismissal.
- Keep macOS using native Quick Look (`.quickLookPreview($previewURL)` or `QLPreviewPanel`).
