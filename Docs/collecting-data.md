# Collecting data

Pomology is a native app for iPhone, iPad and Mac that catalogues Apple hardware. People filter, sort and compare devices with this data, so **a wrong value is much worse than a missing one**.

Scope: iPhones and iPads released in 2022 or later, and Apple silicon Macs. For iPads, that starts with iPad Air (5th generation), the M1 model. For Macs, it starts with the first M1 Macs from November 2020.

## Where things are

- `Pomology/Data/properties.json` lists every property, with its type, unit and allowed options. Read it first. A property with `categories` only applies to those kinds of device, such as `["ipad"]`. Every other property applies to all of them. On Macs, a property with `formFactors` only applies to those form factors, such as `["Laptop"]`.
- `Pomology/Data/Devices/iphone-17-pro.json` is a finished example. Copy its structure. There's no finished iPad or Mac yet, so copy the same structure and use the properties for the `ipad` or `mac` category instead.
- `Pomology/Data/Parts/` holds chips, modems, wireless chips, Ultra Wideband chips, thermal systems, Apple Pencils, keyboards and accessories. Devices link to these by ID.
- `Schemas/` holds the JSON Schemas.

Check your work with `cd Tools && bun install && bun run validate`. It has to finish with 0 errors. It can't tell whether a value is true, only whether it makes sense.

Then run `python3 Tools/check_quotes.py <id>` for each file you made. It checks that every quote really appears on the page it cites. Fix anything it can't find. If it can't read a page, check that quote by hand and say so in your report. Use one evidence entry per quote, rather than joining phrases together.

Only change files in `Pomology/Data/Devices` and `Pomology/Data/Parts`. If the schema can't describe something real, don't force the value in and don't change the schema. Say so in your report.

## Values

- Every known value needs evidence: a source from the file's `sources` list and the short, exact text that supports it. Don't reword quotes.
- Unknown is `null` with a short `note` saying why. Never fill a gap from memory, or because a similar model has it.
- `false` means a source shows the device doesn't have the feature. There's one shortcut: if a yes/no feature has its own row on Apple's compare page and this device's cell is blank, use `false` and quote it as `(blank) LiDAR Scanner`. A blank cell for anything other than a yes/no feature is unknown.
- For links, `"none"` means a source shows the device doesn't have that part. Otherwise use `null`.
- Each model gets its own file. Pro and Pro Max are separate, even where Apple describes them on one page. So is each iPad size, such as iPad Pro 11-inch (M5) and iPad Pro 13-inch (M5).
- Use Australian models, prices and dates. If something differs by region, say so in `note`.
- `1TB` is `1024` GB. "USB 2" is `0.48` Gbps and "USB 3 (up to 10 Gbps)" is `10`.
- If the same chip ships with different GPU core counts, give it `variants` and name the right one in the device's `chip` value. Otherwise put `gpuCores` in the chip's own `specs`.
- For a part Apple introduced after this phone, `"none"` can cite the announcement that introduced the part. Apple's N1 wireless chip arrived in September 2025, for example. `thermal` stays unknown unless a source describes the system.
- `launchOS` is the version Apple says it shipped with. `latestOS` is the major version only.
- Accessories are things that work with the device. Leave out cases and chargers. An iPhone that supports Apple Pencil lists it here. An iPad lists Apple Pencils under `pencils` and keyboards under `keyboards` instead.
- Links only go one way, from device to part. The app works out the reverse.
- `announced` is the date in Australia, which is usually a day after the US event. Some Australian releases keep the US date by mistake.
- Apple's spec pages sometimes list the model numbers of two phones together. Use `https://support.apple.com/en-au/108044` to get the right one, or `https://support.apple.com/en-au/108043` for iPads.
- If Apple's compare page and tech specs page disagree, use the compare page, because it covers every iPhone in one table. Say what the other page says in `note`.
- `predecessor` is the previous phone in the same line. Leave it out if there isn't a real one.

## iPads

Most iPads since iPad Air (M1) share the same kinds of facts, so the rules above all apply. These are the differences.

- `id` follows Apple's name, such as `ipad-pro-13-inch-m5`, `ipad-air-11-inch-m3`, `ipad-a16` or `ipad-mini-a17-pro`. `line` is `standard`, `air`, `pro` or `mini`.
- Device-wide values describe the Wi-Fi model. `weightCellular`, `launchPriceCellular` and `webBrowsingCellular` describe the Wi-Fi + Cellular model, and so do `cellular`, `sim` and `modem`. `modelNumbers` lists both.
- `videoPlayback` is Apple's "surfing the web on Wi-Fi or watching video" figure. `batteryEnergy` is the watt-hour figure on the tech specs page. iPads don't use `batteryCapacity`.
- `displayName` is the name Apple gives the display, such as Liquid Retina or Ultra Retina XDR. `nanoTexture` is true when any configuration offers it. Say which in `note`.
- `finishes`: use the enclosure material for both `frame` and `back`, as the tech specs page gives it.
- `pencils` lists every Apple Pencil on Apple's compatibility page for this iPad, `https://support.apple.com/en-au/108937`. If the iPad needs an adapter for one, say so in `note`.
- `pencilHover` is whether the iPad supports Apple Pencil hover. It's the only Apple Pencil feature that depends on the iPad as well as the Pencil. Apple lists the iPads that support hover in a footnote on the Apple Pencil tech specs pages and on `https://www.apple.com/au/apple-pencil/`.
- `externalDisplays` and `externalDisplayMax` come from the Display Support section of the tech specs page.
- `fullExternalDisplay` is whether the iPad can use an external display as a second screen with Stage Manager, rather than only mirroring. Apple lists these iPads in a footnote to its iPadOS announcements on Newsroom. Stage Manager itself isn't recorded, because Apple ties it to the iPadOS version.
- `keyboards` lists every Apple keyboard that Apple says fits this iPad, from `https://www.apple.com/au/ipad-keyboards/` and the keyboard's tech specs page.

## Macs

Most Apple silicon Macs share the same kinds of facts, so the rules above apply. These are the differences.

- Each Mac model, size and chip family gets its own file, such as `macbook-pro-14-inch-m4-pro` and `macbook-pro-14-inch-m4-max`, even where one tech specs page covers both chips. Where Apple splits a model across two tech specs pages, such as iMac (24-inch, 2024) with two ports and with four ports, follow Apple's split.
- `id` follows Apple's name, such as `macbook-air-13-inch-m4`, `imac-24-inch-m4-four-ports`, `mac-mini-m4-pro` or `mac-studio-m3-ultra`. `line` is `macbook-air`, `macbook-pro`, `imac`, `mac-mini`, `mac-studio` or `mac-pro`, and `formFactor` follows from it: MacBooks are `Laptop`, iMacs are `All-in-One`, and the rest are `Desktop`.
- `chip` links to the chip family, such as `m4-pro`, with no `variant`. Mac chips are parts with `"type": "chip"`, like the A-series chips, plus `memoryBandwidth`.
- `configurations` has one entry for each version of the chip this Mac is sold with, such as the 12-core and 14-core M4 Pro. When a chip has more than one version, give its part `variants`, and use each variant's `id` as the configuration's `id`. A chip with one version gets one configuration. Name each one the way Apple does, such as `12-core CPU, 16-core GPU`.
- Each configuration holds what changes with the chip version:
	- `memory` and `storageOptions` are the sizes in Apple's standard configurations, the first list on the tech specs page.
	- `memoryToOrder` and `storageToOrder` are the larger "Configurable to" sizes that aren't standard. Use an empty list when there are none.
	- `startingPrice` is the Australian price on release of the cheapest standard configuration with that version. The device's `launchPrice` is the cheapest of these.
	- `powerAdapter` lists the adapters in the box, or that Apple lets you pick at no cost. `powerAdapterToOrder` lists the ones that cost extra. Laptops and iMacs only.
- Anything else that changes between configurations goes on the device as the standard configuration's value, with the rest in `note`. If a configure-to-order option changes it, say so too.
- Desktops have no `screens` and no `cameras`. Laptops and iMacs have one screen and their built-in cameras, all `Front`. `cameraVideo` is the camera's highest video resolution, such as 1080p.
- Display: `brightnessTypical` is Apple's SDR figure, `brightnessHDR` its peak HDR figure, and `brightnessOutdoor` its outdoor SDR figure where Apple gives one. `cutout` is `Notch`, or `Bezel` when the camera sits above the display.
- Ports come from the Charging and Expansion section of the tech specs page. Count every port, front and back. `thunderboltVersion` is the name Apple gives them, such as `Thunderbolt / USB 4` or `Thunderbolt 5`. `usbCPorts` counts USB-C ports that aren't Thunderbolt, with their speed in `note`. Use `0` when Apple lists none. `usbSpeed` is the fastest port's rate. `hdmiMax` is only for a Mac with an HDMI port. `ethernet` lists every speed offered, and is empty when there's no Ethernet port.
- `externalDisplays` and `externalDisplayMax` come from the Display Support section. Give the most displays Apple lists at once, and the other arrangements in `note`.
- Battery: `batteryEnergy` is the watt-hour figure, `videoPlayback` is Apple's Apple TV app movie playback figure, and `wirelessWeb` is its wireless web figure.
- `touchID` is true when it's built into the Mac or into the keyboard in the box. If it's configure-to-order, say so in `note`.
- `deskView` is Desk View from the Mac's own camera, as Apple lists under Camera. Desk View through an iPhone depends on macOS, so it doesn't count.
- `fanless` is true when Apple describes a fanless design.
- `finishes`: use the enclosure material for both `frame` and `back`, as the tech specs page gives it.
- Apple publishes Mac model identifiers on its Identify your Mac model pages, such as `https://support.apple.com/en-au/108052` for MacBook Pro, so one Apple source is enough. It publishes memory on the tech specs page.
- Leave out anything that depends only on the macOS version, such as Continuity features or iPhone Mirroring. Record a feature only when Apple ties it to particular Macs.

## Apple Pencils

Each Apple Pencil is a part with `"type": "pencil"`, such as `apple-pencil-usb-c`. Its `specs` hold the features Apple compares on `https://www.apple.com/au/apple-pencil/`: pressure and tilt sensitivity, hover, double-tap, squeeze, barrel roll, haptic feedback, Find My, magnetic attachment and how it pairs and charges. Length and weight come from its tech specs page. The validator notes any feature that's still missing.

## Keyboards

Each Apple keyboard for iPad is a part with `"type": "keyboard"`, such as `magic-keyboard-for-ipad-air`. Each fits only some iPads, which list it under `keyboards`. Its `specs` hold the trackpad, haptic trackpad, function row, backlit keys, pass-through charging and weight, from `https://www.apple.com/au/ipad-keyboards/` and its tech specs page. A keyboard sold in two sizes is one part. Give the weight of the size for the smaller iPad and say so in `note`.

## True Tone, colour gamut and Centre Stage

These apply to iPhones and iPads. They're optional for now, because the iPhone files don't have them yet. Add them to every new device anyway.

## Sources

Use Apple first:

1. `python3 Tools/compare_column.py "iPhone 14"` prints that phone's whole column from Apple's compare page. Cite it as `https://www.apple.com/au/iphone/compare/`. For an iPad, pass its name as Apple's iPad compare page gives it, and cite `https://www.apple.com/au/ipad/compare/`. The script doesn't read Apple's Mac compare page yet, so for a Mac use the tech specs page first.
2. The device's tech specs page on `support.apple.com/en-au`. Fetch slowly, because that site blocks rapid requests.
3. Apple Newsroom (`apple.com/au/newsroom`) for dates, the starting price and what changed.

Other useful Apple pages:

- Battery capacity: search for the phone's EU product information sheet on `regulatoryinfo.apple.com`. The iPhone Duo's is cited in `iphone-duo.json`. Older phones may not have one.
- Model numbers: `https://support.apple.com/en-au/108044`
- Latest iOS: `https://support.apple.com/en-au/guide/iphone/iphe3fa5df43/ios`
- Latest iPadOS: `https://support.apple.com/en-au/guide/ipad/ipad213a25b2/ipados`
- Apple Pencil compatibility: `https://support.apple.com/en-au/108937`

Apple doesn't publish memory, model identifiers or most modem names for iPhones and iPads. Those, and any battery capacity without an Apple sheet, need **two independent sources that agree**. Sites that copy each other count as one. Regulatory filings and real teardowns are the strongest. If you can't find two, leave the value unknown. If sources disagree, leave it unknown and report the conflict. Don't spend long on these.

`bun run validate` doesn't check this rule, so check it yourself. The one exception is a value Adon confirms himself: his word settles it. Record it with the sources you have and say in the `note` that he confirmed it. If no page states it, add a source with publisher `Owner`, title `Confirmed by Adon` and the repository's URL, and quote his words.

## Writing

- `whatChanged`: up to 5 bullets comparing the phone with its predecessor, each with a fitting SF Symbol. Check the symbols exist with `swift Tools/check_symbols.swift`. Every bullet must be supported by the file's sources. With no predecessor, describe what's new.
- `finishes`: Apple's exact colour names plus the frame and back materials. Don't estimate hex values or textures, because those are tuned by hand.
- `wikipedia`: one short paragraph copied exactly from the article's introduction, with the article link and a permanent `oldid` link.
- Use Australian spelling, except inside quotes.

The repo is public. Link to Apple's photos, 3D models and pages. Never commit copies.

## Report

When you finish, list:

- what you added
- what's still unknown
- any conflicts between sources
- the values you're least sure about
- anything the schema couldn't describe
