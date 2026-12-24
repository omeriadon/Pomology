# Withheld content

Pomology used to show Apple's photos, 3D models, logos and artwork, and data and photos from the Bandbreite chart, without written permission. App Review can reject an app for that (guideline 5.2), so everything we can't show a right to is hidden until we can.

**Nothing was deleted from the repo.** Every photo, model, logo and data file is still here, and this page says how to bring each one back on its own, in any order.

## How it works

Everything is hidden unless it's listed in [`Special/Cleared.json`](../Special/Cleared.json). It starts empty:

```json
{
	"photos": [],
	"models": [],
	"sections": [],
	"bandChart": null
}
```

- **The app** reads it and shows a symbol in place of anything that isn't listed, even if an older version already downloaded the photo.
- **The publisher** (`Tools/publish_remote.py`) reads the same file and doesn't upload anything that isn't listed. It stops if an entry has no `rights`.

Logos and custom symbols are separate, because they were inside the app. They moved to `Withheld/Bundled.xcassets`, which isn't part of the app.

A new photo is hidden until it's listed too.

## What changed, and how to bring it back

### 1. Things you bring back with `Special/Cleared.json`

| What's hidden | What shows instead | Where the originals are | Entry that brings it back |
| --- | --- | --- | --- |
| Device, accessory, legacy and band photos | A symbol for the kind of device, with no white backdrop | `Assets/Photos/Devices` | `photos`: `Devices/…` |
| Event invites and artwork | The event symbol | `Assets/Photos/Events` | `photos`: `Events/…` |
| Operating system icons | A plain tile with the version number | `Assets/Photos/Systems` | `photos`: `Systems/…` |
| Service and app icons | A plain symbol, such as a music note | `Assets/Photos/Services` | `photos`: `Services/…` |
| Leadership portraits | A person symbol | `Assets/Photos/Leadership` | `photos`: `Leadership/…` |
| 3D models, and Models in Downloads | Nothing | `Assets/Models` | `models`: the model's name |
| Wallpapers: the page, its menu items, links and downloads | Nothing | `Assets/Data/Wallpapers`, `Assets/Photos/Wallpapers` | `sections`: `wallpapers`, **and** `photos`: `Wallpapers` |
| visionOS Environments: the page, its menu items and links | Nothing | `Assets/Data/Environments`, `Assets/Photos/Environments` | `sections`: `environments`, **and** `photos`: `Environments` |
| The Bandbreite chart: [11 band families](#band-families-that-are-hidden), and the extra colours, dates, descriptions and badges on the others | The 44 families that have a source of their own, with only that source's colours and text | the `chart` blocks in `Assets/Data/Parts/Bands` | `bandChart`, **and** `photos`: `Devices/Watch/Bands/Chart` for its photos |

A `path` is one photo's asset name, or a folder of them, with no file ending and no slash at the end. For example, to bring back one iPhone, all the wallpapers and the band chart:

```json
{
	"photos": [
		{ "path": "Devices/iPhone/iPhone 17 Pro", "rights": "Photographed by me, 3 January 2027" },
		{ "path": "Wallpapers", "rights": "…" },
		{ "path": "Devices/Watch/Bands/Chart", "rights": "Email from Filip Chudzinski, 5 January 2027" }
	],
	"models": [],
	"sections": [
		{ "section": "wallpapers", "rights": "…" }
	],
	"bandChart": { "rights": "Email from Filip Chudzinski, 5 January 2027" }
}
```

Then:

1. Check the list without uploading anything: `python3 Tools/publish_remote.py /tmp/pomology-publish`. It prints how many photos and models would go up.
2. Push to `main`. The Publish data workflow uploads them.
3. Release an app update. The list is inside the app, so people on an older version still see symbols.

To replace one of Apple's photos with your own, save yours over the original in `Assets/Photos` first, then list it.

### 2. Logos and symbols

| What's gone | What shows instead |
| --- | --- |
| Nike and Hermès logos | Their names as text |
| Band badges: activity rings, carbon neutral, Hermès logo | System symbols |
| Apple Watch band picture | The `applewatch.side.right` symbol |
| `apple.logo.tvscreen` (Apple Events) | `calendar` |
| `apple.podcasts` | `mic` |
| `apple.music.lossless` | `waveform` |
| `bluetooth` | `dot.radiowaves.left.and.right` |
| `dolby.logo` | `hifispeaker` |
| `findmy` | `location.circle` |
| `firewire` | `cable.connector.horizontal` |
| `nfc`, `nfc.app` | `wave.3.right` |
| `thunderbolt` | `bolt.horizontal` |
| `usb` | `cable.connector` |
| `port.thunderbolt` | Nothing, because no screen used it |

**To bring back a symbol**, such as `usb`:

1. `git mv Withheld/Bundled.xcassets/Symbols/usb.symbolset Special/Bundled.xcassets/Symbols/`
2. Delete its line from `standIns` in `Pomology/Views/Shared/BrandSymbol.swift`.

**To bring back a logo, a badge or the band picture**, move its folder back the same way (`Logos`, `Bands/Badges` or `Bands/Icons`, with the `Contents.json` beside it), then put back the code that drew it. See [Getting the old code](#4-getting-the-old-code) for these files:

- Nike and Hermès logos: `Pomology/Views/More/Bands/MakerLogo.swift`, and `BandMaker.logo` in `Pomology/Model/BandChart.swift`
- Badges: `Pomology/Views/More/Bands/BandBadge.swift`
- Band picture: `Pomology/Views/Shared/KindIcon.swift` and `Pomology/Views/Root/TabBar.swift`

### 3. The Apple logo, credits and settings

| What changed | How to bring it back |
| --- | --- |
| No Apple logo (or "tv" beside it) on drawings of devices and chips | Set `showsAppleLogo` to `true` in `Pomology/Views/Shared/BrandSymbol.swift` |
| The event Live Activity and widgets have a calendar instead of the Apple logo | Change `calendar` back to `applelogo` in `PomologyWidgets/EventLiveActivity.swift` (twice) and `defaultSymbol` in `PomologyWidgets/EventSchedule.swift` |
| Sign in with Apple has a key instead of the Apple logo, in iOS 13 and iPadOS 13 | Change `person.badge.key` back to `apple.logo` in `Assets/Data/Systems/ios-13.json` and `ipados-13.json` |
| About no longer credits photos, OS icons, 3D models, Bandbreite, Apple Invite Archive or 512 Pixels, or mentions Nike's Swoosh or the Hermès logo. The README no longer credits Bandbreite | Put back the credit for whatever you bring back, from the old `Pomology/Views/More/AboutView.swift`, with its French and Italian in `Pomology/Localizable.xcstrings`, and from the old `README.md`. **Bandbreite must be credited again if its data returns** |
| The App Store category is Reference | Change it in the target's General tab in Xcode |
| The app no longer always uses iCloud's Development database. Xcode now picks Development for builds you run and Production for TestFlight and the App Store | Leave this one. TestFlight needs it |

Symbols that name an Apple feature or product (Apple Intelligence, Siri, AirPlay, HomeKit, AirTag and Matter) are still there. They're Apple's own SF Symbols, which it allows for referring to that feature or product. AirTag's has a small Apple logo in it. If App Review objects to one, add it to `standIns` for places that draw custom symbols, or change its name where it's used.

### 4. Getting the old code

`5499f03a` is the last commit before any of this. To see how a file was:

```
git show 5499f03a:Pomology/Views/More/AboutView.swift
```

To see everything that changed in one file since: `git diff 5499f03a -- <file>`.

To undo all of it at once, revert the pull request's merge.

## Still to do by hand

These can't be done from the code. In order:

1. **Decide whether the GitHub repo stays public.** It's public now, so everyone can still see and download the original photos, models, logos and chart data in it, now and in its history. Hiding them in the app doesn't change that. Making the repo private does.
2. **Merge.** That runs Publish data, which publishes a catalogue without the withheld files.
3. **Run Prune data** (GitHub → Actions → Prune data → Run workflow). Publishing never deletes, so until this runs, photos uploaded before are still on the public server at their old addresses. Run it once as it is to see the list, then again with **delete** ticked. Bringing something back later uploads it again.
4. **Move downloads off `r2.dev`.** Cloudflare limits how fast that address works and says not to use it in production. Connect your own domain to the `pomology-catalogue` bucket in Cloudflare, then change `RemoteCatalogue.baseURL` in `Pomology/Support/Remote/RemoteCatalogue.swift` and the `R2_PUBLIC_URL` repository variable to match.
5. **Deploy the iCloud schema.** In CloudKit Console, deploy the schema from Development to Production, or saved devices won't sync in TestFlight. Anything saved in the Development database doesn't carry over.
6. **Change the app icon.** Avoid the Apple logo and anything shaped like it.
7. **Take new App Store screenshots** from this version, so none show Apple's photos.
8. **Email Filip Chudzinski** at [Bandbreite](https://bandbreite.watch) if you want the band chart back. A written yes is what goes in `rights`.

## Band families that are hidden

These are only on the chart. A family stops being hidden as soon as it has another source, such as Apple's store.

- **Apple:** Sport Band, Classic Buckle and Modern Buckle (Edition)
- **Hermès:** Attelage Single Tour, Attelage Single Tour (45 mm), Casaque Single Tour, Clou de Selle Single Tour, Hapi (Attelage) Double Tour, Médor, Single Tour (the second one), Sport Band, Tricot Single Tour, Twill Jump Attelage Single Tour

## Checking how it looks

`Pomology/Views/Debug/WithheldPreviews.swift` has an Xcode preview of each page that changed the most.
