# Collecting data

Pomology is a native app for iPhone, iPad and Mac that catalogues Apple hardware. People filter, sort and compare devices with this data, so **a wrong value is much worse than a missing one**.

Scope: iPhones, iPads, Apple Watches and AirPods released in 2022 or later, and Apple silicon Macs. For iPads, that starts with iPad Air (5th generation), the M1 model. For Macs, it starts with the first M1 Macs from November 2020. For Apple Watches, it starts with Apple Watch Series 8, Apple Watch SE (2nd generation) and Apple Watch Ultra. For AirPods, it starts with AirPods Pro (2nd generation).

## Where things are

- `Pomology/Data/properties.json` lists every property, with its type, unit and allowed options. Read it first. A property with `categories` only applies to those kinds of device, such as `["ipad"]`. Every other property applies to all of them. A property with `lines` only applies to those lines of its one category, such as `["max"]` for AirPods Max. On Macs, a property with `formFactors` only applies to those form factors, such as `["Laptop"]`.
- `Pomology/Data/Devices/iphone-17-pro.json` is a finished example. Copy its structure. There's no finished iPad, Mac or Apple Watch yet, so copy the same structure and use the properties for the `ipad`, `mac` or `watch` category instead.
- `Pomology/Data/Parts/` holds chips, modems, wireless chips, Ultra Wideband chips, thermal systems, Apple Pencils, keyboards, Apple Watch bands and accessories. Devices link to these by ID.
- `Schemas/` holds the JSON Schemas.

Check your work with `cd Tools && bun install && bun run validate`. It has to finish with 0 errors. It can't tell whether a value is true, only whether it makes sense.

Then run `python3 Tools/check_quotes.py <id>` for each file you made. It checks that every quote really appears on the page it cites. Fix anything it can't find. If it can't read a page, check that quote by hand and say so in your report. Use one evidence entry per quote, rather than joining phrases together.

Only change files in `Pomology/Data/Devices`, `Pomology/Data/Parts` and `Pomology/Data/Systems`. If the schema can't describe something real, don't force the value in and don't change the schema. Say so in your report.

## Values

- Every known value needs evidence: a source from the file's `sources` list and the short, exact text that supports it. Don't reword quotes.
- Unknown is `null` with a short `note` saying why. Never fill a gap from memory, or because a similar model has it.
- `false` means a source shows the device doesn't have the feature. There's one shortcut: if a yes/no feature has its own row on Apple's compare page and this device's cell is blank, use `false` and quote it as `(blank) LiDAR Scanner`. A blank cell for anything other than a yes/no feature is unknown.
- For links, `"none"` means a source shows the device doesn't have that part. Otherwise use `null`.
- Each model gets its own file. Pro and Pro Max are separate, even where Apple describes them on one page. So is each iPad size, such as iPad Pro 11-inch (M5) and iPad Pro 13-inch (M5), and each Apple Watch case size.
- Use Australian models, prices and dates. If something differs by region, say so in `note`.
- `1TB` is `1024` GB. "USB 2" is `0.48` Gbps and "USB 3 (up to 10 Gbps)" is `10`.
- If the same chip ships with different GPU core counts, give it `variants` and name the right one in the device's `chip` value. Otherwise put `gpuCores` in the chip's own `specs`.
- For a part Apple introduced after this phone, `"none"` can cite the announcement that introduced the part. Apple's N1 wireless chip arrived in September 2025, for example. `thermal` stays unknown unless a source describes the system.
- `launchOS` is the version Apple says it shipped with. `latestOS` is the major version only.
- Accessories are things that work with the device. Leave out cases and chargers. An iPhone that supports Apple Pencil lists it here. An iPad lists Apple Pencils under `pencils` and keyboards under `keyboards` instead, and an Apple Watch lists bands under `bands`.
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
- `keyboards` lists every Apple keyboard that Apple says fits this iPad, from `https://www.apple.com/au/ipad-keyboards/` and the keyboard's tech specs page. Each keyboard size is its own part, so list the one for this iPad's size.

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

Each Apple Pencil is a part with `"type": "pencil"`, such as `apple-pencil-usb-c`, catalogued in full like a device. Copy the device rules above for evidence, unknowns and Australian models.

- Its `specs` hold the features Apple compares on `https://www.apple.com/au/apple-pencil/`: pressure and tilt sensitivity, hover, double-tap, squeeze, barrel roll, haptic feedback, Find My, magnetic attachment and how it pairs and charges. A blank cell for a yes/no feature on that page is `false`, as on the iPhone compare page.
- Length, diameter, weight and the tip come from its tech specs page.
- The `product` properties hold what every Pencil and keyboard has: `productAnnounced`, `productReleased`, `productDiscontinued`, `productPrice`, `productWeight` and `productModelNumbers`. Dates and price come from Apple Newsroom, and model numbers from the tech specs page.
- `finishes` lists Apple's colour names, each with evidence. There's no frame or back.
- `hover` is whether the Pencil can hover. The iPad has to support it too, which is the iPad's `pencilHover`.
- Leave out anything that depends only on the iPadOS version, such as which apps support a gesture.
- Compatibility links only go one way: each iPad lists its Pencils under `pencils`, and the app shows the reverse.

The validator notes any value that's still missing, so a Pencil can be added before everything is known.

## Keyboards

Each Apple keyboard for iPad is a part with `"type": "keyboard"`, catalogued in full like a device.

- **Each size is its own part**, like each iPad size is its own device, such as `magic-keyboard-for-ipad-air-11-inch-m3` and `magic-keyboard-for-ipad-air-13-inch-m3`. Name the id after Apple's name and the size. `keyboardScreenSize` is the iPad size in Apple's name, such as `11` or `13`, and the validator checks that an iPad only lists keyboards made for its size.
- Its `specs` hold the trackpad, haptic trackpad, function row, backlit keys, pass-through charging, how it connects, key travel, hinge, viewing angles, whether the keyboard detaches, materials, languages and its closed dimensions, from `https://www.apple.com/au/ipad-keyboards/` and its tech specs page.
- The `product` properties hold its dates, price, weight and model numbers, as for Apple Pencils. `productModelNumbers` lists the Australian English model first.
- `keyboardLanguages` lists every layout Apple sells in Australia, as Apple names them.
- `finishes` lists the colours sold in this size.

## AirPods

Each AirPods model is a device with `"category": "airpods"`, built from Apple's tech specs page. The rules above all apply. These are the differences.

- **One file per model Apple sells**, such as `airpods-pro-3`, `airpods-4` and `airpods-4-with-active-noise-cancellation`. AirPods 4 and AirPods 4 with Active Noise Cancellation are separate files because Apple sells them as two products with different hardware. AirPods Max (Lightning) and AirPods Max (USB-C) are separate too, because they have different model numbers. `line` is `standard`, `pro` or `max`.
- `screens` and `cameras` are empty lists. `finishes` have a name and evidence, with no frame or back.
- Device-wide values describe the earbuds, or the headphones for AirPods Max. `weight`, `height`, `width` and `depth` are for one earbud. `modelNumbers` lists the earbuds' or headphones' models.
- `chip` links to the H-series chip, a `chip` part such as `h2`, which needs no chip specs.
- `chargingCases` has one entry for each charging case the model has been sold with, such as the Lightning and USB-C cases of AirPods Pro 2. Each holds the case's port, MagSafe, Qi and Apple Watch charging, speaker, lanyard loop, Ultra Wideband chip, water rating, weight, dimensions, listening and talk time with the case, the date it was first sold and its own model numbers. The first case's `chargingCaseReleased` is the AirPods' `released`. AirPods Max have no charging case, and `chargingPort` holds their port instead.
- `listeningTime` is Apple's figure on one charge, with noise cancellation on where the AirPods have it. Give Apple's other figures, such as with Transparency or noise cancellation off, in `note`.
- `sweatResistance` is the earbuds' rating, and `chargingCaseWaterRating` is the case's. Leave either unknown when Apple gives none.
- Sensors are recorded as hardware: skin-detect, motion- and speech-detecting accelerometers, gyroscope and heart rate. `controls` lists every control Apple names, such as force sensor or Digital Crown. `microphones` counts every microphone Apple lists in one earbud, or in AirPods Max.
- Audio features stay when Apple's compare page, `https://www.apple.com/au/airpods/compare/`, lists them by model, because they need the AirPods' hardware and H-series chip as well as firmware: Adaptive Audio, Conversation Awareness, Voice Isolation, Personalised Volume, Adaptive EQ, Spatial Audio with head tracking, Lossless Audio, Live Translation, pressure equalisation and the hearing health features. Hearing Test and Hearing Aid also need approval in each country, so say in `note` whether Australia has them. A blank cell for one of these yes/no features on the compare page is `false`, as on the iPhone compare page.
- Leave out what every AirPods model in scope has, such as automatic switching, Siri and audio sharing, and the firmware version.
- Apple's model numbers for AirPods and their cases are on `https://support.apple.com/en-au/109525`.

## Apple Watches

The rules above apply to Apple Watches too. These are the differences.

- `id` follows Apple's name and the case size, such as `apple-watch-series-11-46mm` or `apple-watch-se-3rd-generation-40mm`. A model sold in one size leaves the size out, such as `apple-watch-ultra-3`. `line` is `series`, `se` or `ultra`.
- Each case size is its own device, like each iPad size. `caseSize` is the size Apple names it by, and `height`, `width` and `depth` are the case's.
- `cases` has one entry for each case material and connectivity sold in that size, such as aluminium GPS, aluminium GPS + Cellular and titanium GPS + Cellular. Give each an id like `aluminium-gps` or `titanium-cellular` and a name like `Aluminium, GPS`. Each holds `caseMaterial`, `caseCellular`, `caseWeight`, `caseCrystal` (Ion-X glass or sapphire crystal), `caseBack` and `casePrice`, because those change from case to case. Hermès and other special editions get a case of their own only if Apple lists them on the same tech specs page.
- The device's `weight` is the lightest case and its `launchPrice` is the cheapest. The validator checks both.
- `finishes`: one for each colour. `frame` is that colour's case material, spelt exactly like a `caseMaterial` option, and `back` is the back as the tech specs page gives it. The validator checks that every finish matches a case. Band colours aren't finishes.
- `cellular`, `sim` and `modem` describe the GPS + Cellular model. If a size isn't sold with cellular, `modem` is `"none"`, citing the page that lists only GPS models, and `cellular` and `sim` are `null` with a note saying so.
- The screen has `displayArea` in square millimetres, as Apple gives it, instead of a size in inches. `brightnessPeak` is the highest brightness Apple lists and `brightnessMinimum` the lowest. Watches don't use `brightnessTypical` or `brightnessHDR`.
- Battery: `batteryLife` is Apple's all-day figure, `batteryLifeLowPower` is its Low Power Mode figure for that model, and `fastChargeTo80` is its 0 to 80% time. Watches don't use `videoPlayback`, `batteryCapacity` or `fastChargeTime`.
- Water and dust: `waterResistance` is the depth in Apple's rating under ISO 22810, such as 50 or 100. `dustResistant` is IP6X. `diveCertified` is EN 13319. `depthGaugeRange` is only for watches with a depth gauge.
- `gps` is `L1` or `L1 and L5` (Apple's precision dual-frequency GPS).
- `buttons` lists the Digital Crown, side button and Action button. `ultraWidebandChip`, `satellite` and `crashDetection` work the same way as on iPhones.
- Health & Sensors records the sensor, not the feature. `heartSensorElectrical` is the hardware the ECG app uses. `bloodOxygenSensor` is true when the watch has the sensor, even where the feature is turned off in a region, so say that in `note` if Apple mentions it. Leave out features that watchOS and the chip decide, such as Vitals, Sleep Score, sleep apnoea and hypertension notifications, double tap and wrist flick.
- `bands` lists every Apple band that Apple says fits this case size.

## Bands

Each Apple Watch band is a part with `"type": "band"`, such as `sport-band`. A band style is one part, whatever its colours or lengths. `bandCaseSizes` lists every case size Apple says it fits, and `bandMaterial` says what it's made of. The validator stops a watch listing a band that doesn't fit its case size. Leave out bands Apple doesn't sell.

## True Tone, colour gamut and Centre Stage

These apply to iPhones and iPads. They're optional for now, because the iPhone files don't have them yet. Add them to every new device anyway.

## Sources

Use Apple first:

1. `python3 Tools/compare_column.py "iPhone 14"` prints that phone's whole column from Apple's compare page. Cite it as `https://www.apple.com/au/iphone/compare/`. For an iPad, pass its name as Apple's iPad compare page gives it, and cite `https://www.apple.com/au/ipad/compare/`. The script doesn't read Apple's Mac or Apple Watch compare pages yet, so for those use the tech specs page first. For a watch, use `https://www.apple.com/au/watch/compare/` by hand.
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

## Operating systems

Each major version of each platform has one file in `Pomology/Data/Systems/`, such as `ios-18.json` or `macos-15.json`, with `"kind": "system"`. Copy an existing one.

- `version` is the major number. `name` is only for versions Apple names, such as Sequoia.
- `introduced` is the date Apple announced it, in Australia. Its year groups the app's list and decides which versions are equivalent, so each platform has one version a year and the date can't be unknown.
- `released` is when everyone could get it.
- Use Apple Newsroom (`apple.com/au/newsroom`) for both dates.
- `icon` links to Apple's image, from `https://developer.apple.com/assets/elements/icons/<name>/<name>-256x256_2x.png`. Prefer the numbered icon, and open it to check it. iPadOS, macOS and watchOS 27 use iOS 27's, as Apple's developer pages do. If there's none, use `null` with a `note`.
- Don't list devices. The app works them out from each device's `launchOS` and `latestOS`.

**When a new version comes out, add its file and update `latestOS` on every device that gets it.** Otherwise the device disappears from the new version's supported list. Check each platform's devices against Apple's compatibility list, such as `https://support.apple.com/en-au/guide/iphone/iphe3fa5df43/ios`, and report any device where the list and the data disagree.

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
