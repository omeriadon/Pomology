# To do

Things to add to Pomology later. Not urgent, not in any order.

## Planned

1. **Consistent images**
   - Make sure every device has its photo, added as an imageset (see Images in `Docs/collecting-data.md` for which catalogue).
   - Use the same angle, background and lighting for every device so the catalogue looks consistent.
   - Check for missing or mismatched images with a script, not by eye.
2. **Macs from before 2006**
   - More than 130 models, so it needs its own plan for where the specs and photos come from before any are added.

## Ideas

### Utilities & interactive tools

- **Case Swap** (utility): see which iPhones share the same body size. Camera bumps and buttons need checking too, so it says "same size", not "will fit".
- **Upgrade Calculator ("Should I Upgrade?")**: pick your current device (defaulting to This Device or an owned device) and a target upgrade to see a plain-English breakdown — Geekbench % jump, battery delta, weight/thickness change, newly gained capabilities (Apple Intelligence, ProMotion, USB-C, MagSafe, etc.), and remaining OS support difference.
- **Buyers' Guide ("Buy Now or Wait?")**: compute each product line's historical refresh cadence from `released` dates, `predecessor` chains and upcoming event predictions, showing days since release vs average cycle and a clear signal (Just Updated, Mid-Cycle, Approaching Refresh, Rumoured Soon).
- **Bag Weight & Travel Kit Builder**: pick devices from your collection (or any combination) to calculate total weight, combined battery energy (Wh, flagged against the 100 Wh airline cabin limit), and the single smallest multi-port charger and cables needed to fast-charge the whole kit.
- **Second-Hand Buyer Check**: look up any older device you're considering buying used for an instant report — lifecycle status (Supported / Vintage / Obsolete), latest OS and estimated years left, key missing modern features (5G, USB-C, Apple Intelligence, Find My), original launch price, and exact model numbers to verify before paying.
- **Bezel & Display Lab**: use `bezelTop/Bottom/Left/Right`, `screenCornerRadius`, `screenCornerProfile`, `displayArea` and cutouts to overlay displays and compare exact bezel thickness, corner curves and screen-to-body ratios across generations.
- **Desk & Port Planner**: combine a Mac with external displays and accessories to validate Thunderbolt/HDMI limits (`externalDisplays`, `thunderboltPorts`, `hdmiMax`) and show how many ports remain free.
- **Cable & Connection Matcher**: pick any two devices (or a device and a charger/display) to see the exact cable spec needed for full speed or full-wattage charging (USB 2 vs USB 3 vs Thunderbolt 3/4/5, Lightning, MagSafe, HDMI 2.1).
- **Zoom & Camera Range Comparator**: visually compare optical zoom ranges (`zoomLevels`), macro, ProRes, LiDAR and front camera features side by side across iPhones and iPads.
- **Water & Durability Guide**: compare devices by IP rating, submersion depth, dive certification, cover glass and frame/back materials (aluminium, stainless steel, titanium) with plain-English "safe for rain / pool / diving" guidance.

### Data insights, visualisations & history

- **OS Longevity & Support Matrix**: a swimlane chart from `launchOS` to `latestOS` for every device line, showing which models received the longest software support and which currently supported devices are likely next to drop off.
- **Vintage & Obsolete Countdown**: use `discontinued` dates and `serviceStatus` to show devices approaching Apple's 5-year Vintage and 7-year Obsolete thresholds, highlighting any in your Owned collection.
- **Product Lineage & Family Tree**: render interactive branching trees from `predecessor` links so you can trace how lines evolved, split (mini, Plus, Air, e, Pro, Max, Ultra) or merged over time.
- **Silicon & Co-Processor Map**: visualise Apple's chip families (A, M, S, H, W, U, C, N series) by generation, process node, core layout and Geekbench scaling, linking every chip, modem and wireless part to the devices that shipped with it.
- **Catalogue Records ("Hall of Fame")**: live-computed superlatives from the catalogue — thinnest, lightest, heaviest, brightest screen, highest PPI, biggest single-generation Geekbench jump, longest on sale, shortest on sale, most finishes in one generation — each tapping straight through to the device.
- **Technology Adoption Timeline ("Apple Firsts")**: pick any feature (USB-C, OLED, 120Hz ProMotion, MagSafe, LiDAR, Thread, Ultra Wideband, Wi-Fi 7, Apple Intelligence) to see the first device that introduced it and how it spread across every product line year by year.
- **Beta Cadence & Release Estimator**: analyse the 155 beta timelines to chart typical beta counts, intervals and release days for `.0`–`.6` updates, and estimate when the current active beta cycle is likely to hit RC and public release.
- **On This Day in Apple History**: daily card (and optional widget) surfacing announcements, launches and events that happened on today's date in previous years.
- **Inflation-Adjusted Price & Value Charts**: alongside price history, show real vs inflation-adjusted launch prices in local currencies plus performance-per-dollar (Geekbench per $100) and storage-per-dollar trends.

### Personal collection & ecosystem

- **Rich Ownership Details**: optionally record each owned device's configuration (storage, RAM/chip, cellular), nickname, purchase date, price paid, warranty / AppleCare+ expiry, serial number, notes, and status (Currently Using vs Previously Owned), all synced privately via iCloud.
- **My Apple History & Collection Poster**: a personal timeline of every Apple device you've owned (past and present) with collection stats — combined storage, combined Geekbench, most-owned colour, oldest/newest device — and a shareable "My Apple Setup" card.
- **Ecosystem Continuity Check**: inspect your Currently Using devices together to show which Continuity features work between them (Universal Control, Sidecar, iPhone Mirroring, Continuity Camera, Auto Unlock, Thread border routers, Precision Finding) and highlight any device holding back a feature.
- **Ownership & Support Alerts**: optional notifications when an owned device's warranty/AppleCare+ is nearly up, when it loses support for a new OS release, or when it approaches Vintage status.
- **Collection Export & Deep Links**: export your collection or any comparison as Markdown, CSV or JSON, and generate `pomology://` deep links to share live device pages or multi-device comparisons.

### Widgets, platform & system integration

- **Device widget**: a small widget showing a random device or a device of the day (plus variants for On This Day in Apple History and your current device's refresh cycle).
- **Spotlight Indexing**: index devices, parts and glossary terms with Core Spotlight so searching a model number, chip or device from iOS/macOS Spotlight opens it straight in Pomology.
- **macOS Menu Bar Quick Lookup**: an optional lightweight menu bar popover on Mac for instant spec lookups, quick comparisons and event/beta countdowns.
- **Expanded Siri & Shortcuts**: richer App Intents for natural queries ("Lightest iPad with OLED", "Compare this device to the latest Pro", "Which Pencil works with my iPad?").

### Accessibility & core ideas

- **Accessibility pass**: VoiceOver labels on every spec row, and Dynamic Type checked across the app.
- **Price history**: track launch price and later price changes for each device.

### Share cards

- **Configurable CPU and storage**: for devices with adjustable CPU or storage, let the person say how much of each their device has, so the card shows their configuration rather than the base model.
- **Wallpaper on cards**: put the device's wallpaper behind or around the card, so it can be shared with the device's own look.

### 3D, AR & visual experiences

- **3D Side-by-Side & AR Compare**: place two `.usdz` models next to each other (or stacked for thickness) at exact 1:1 physical scale in a shared 3D stage or on your real desk in AR.
- **3D "My Desk" Diorama**: automatically arrange the `.usdz` models of your Currently Using collection together on a virtual desk or in AR.
- **3D Hardware Callouts**: interactive pins on a 3D model (Action button, Camera Control, LiDAR, Thunderbolt ports, Digital Crown) that open the matching spec or glossary entry.
- **Wallpaper Colour Match & Live Mockup**: match wallpapers to a device's finish colour (connecting Wallpapers and Colour Browser) and preview any wallpaper inside a live bezel/cutout frame of your device.

### Discovery, games & delight

- **Pomology Daily (Hardware Quiz)**: a zero-bloat daily game powered purely by the catalogue, with modes for Wordle-style *Guess the Device* (year, category, chip, weight and screen clues), *Higher or Lower* (weight, brightness, Geekbench, launch price), *Silhouette Challenge* (from actual-size outlines) and *Name That Finish* (from colour swatches).
- **Launched Alongside**: on every device page, show a compact shelf of the other products announced at the same Apple event so you see each device in its historical context.
- **Smart Local Search**: let global search parse natural queries offline against the catalogue — e.g. "fanless Macs under 1.3 kg", "iPads with OLED", "iPhones in titanium", or "2024 launches".
- **Glossary Discovery**: a "Term of the Day" card and quick inline popovers across notes and summaries to make the 967 glossary terms effortless to explore.
- **Personal Device Notes**: let users attach a private iCloud-synced note to any device or part (e.g. "Work laptop", "Dad's iPad").

## Notes

- Specs are data. New specs are a new property in `properties.json`, not a Swift change.
- One interface across iPhone, iPad and Mac. Adapt to window width only.
