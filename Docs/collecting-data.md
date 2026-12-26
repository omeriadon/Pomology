# Collecting data

Pomology is a native app for iPhone, iPad and Mac that catalogues Apple hardware. People filter, sort and compare devices with this data, so **a wrong value is much worse than a missing one**.

Scope: every Apple device ever made. That covers iPhones, iPads, Macs, Apple Watches, AirPods, HomePods, Apple TVs, HomeViews, AirTags, Apple displays, Apple TV remotes and Vision Pro, from the first model onwards. Coverage is built up over time, so a device not yet in `Assets/Data` is a gap to fill, not a reason to leave it out.

## Where things are

- `Assets/Data/properties.json` lists every property, with its type, unit and allowed options. Read it first. A property with `categories` only applies to those kinds of device, such as `["ipad"]`. Every other property applies to all of them. A property with `lines` only applies to those lines of its one category, such as `["max"]` for AirPods Max. On Macs, a property with `formFactors` only applies to those form factors, such as `["Laptop"]`.
- Finished examples in `Assets/Data/Devices/`, in a folder for each category: `iPhone/`, `iPad/`, `Mac/`, `Watch/`, `AirPods/`, `HomePod/`, `AppleTV/` and `HomeView/`. Copy the one for your kind of device:
	- iPhone: `iPhone/iphone-17-pro.json`
	- iPad: `iPad/ipad-pro-11-inch-m5.json`, with Apple Pencils in `Parts/Pencils/` and keyboards in `Parts/Keyboards/`
	- Mac: `Mac/macbook-pro-14-inch-m5-pro.json`, with `m5-pro` in `Parts/Chips/`
	- Apple Watch: `Watch/apple-watch-series-12-46mm.json`, with `s11` and `w3` in `Parts/Chips/` and bands in `Parts/Bands/`
	- AirPods: `AirPods/airpods-pro-3.json`, with `h2` in `Parts/Chips/`
	- HomePod: `HomePod/homepod-mini-2.json`, with `s10` in `Parts/Chips/`
	- Apple TV: `AppleTV/apple-tv-4k-4th-generation.json`
	- HomeView: `HomeView/apple-homeview.json`
	- Apple Vision Pro: `Vision/apple-vision-pro-m5.json`, with `m5` and `r1` in `Parts/Chips/`
- `Assets/Data/Parts/` groups records into `Accessories/`, `Bands/`, `Chips/`, `Keyboards/`, `Modems/`, `Pencils/`, `Thermal/`, `UltraWideband/` and `Wireless/`. Bands are grouped by maker under `Bands/`. Devices link to parts by ID.
- `Assets/Data/Services/` holds Apple's subscriptions, one file each, with their icons in `Assets/Photos/Services/`. See `Services`.
- `Assets/Data/Repairs/` holds Apple's repair prices in one file. See `Repair prices`.
- `Assets/Data/Environments/` lists the visionOS Environments in one file, with their pictures in `Assets/Photos/Environments/`. See `Environments`.
- `Schemas/` holds the JSON Schemas.

Check your work with `scripts/check.sh`. It must finish with "All checks passed". It runs `bun run validate`, which can tell whether a value makes sense but not whether it's true, and `Tools/check_catalogue.sh`, which reads every file with the app's own decoding code, as the app does at launch, and catches a value the schema allows but the app can't read, such as an unknown scope.

Then run `python3 Tools/check_quotes.py <id>` for each file you made. It checks that every quote really appears on the page it cites. Fix anything it can't find. If it can't read a page, check that quote by hand and say so in your report. Use one evidence entry per quote, rather than joining phrases together.

Only change files in `Assets/Data/Devices`, `Assets/Data/Parts`, `Assets/Data/Systems`, `Assets/Data/Events` and `Assets/Data/Betas`. If the schema can't describe something real, don't force the value in and don't change the schema. Say so in your report.

## Values

- Every known value needs evidence: a source from the file's `sources` list and the short, exact text that supports it. Don't reword quotes.
- Unknown is `null` with a short `note` saying why. Never fill a gap from memory, or because a similar model has it.
- Only properties marked `nullable` in `properties.json` can be unknown. Every other property needs a known value on every device it applies to, and the validator fails on `null`. Mark a property `nullable` only when Apple doesn't publish it for every device, and remove the mark once no file needs it.
- `false` means a source shows the device doesn't have the feature. There's one shortcut: if a yes/no feature has its own row on Apple's compare page and this device's cell is blank, use `false` and quote it as `(blank) LiDAR Scanner`. A blank cell for anything other than a yes/no feature is unknown.
- For links, `"none"` means a source shows the device doesn't have that part. Otherwise use `null`.
- Each model and size is its own file, and its own row, page and Compare entry in the app. There is no `sizeGroup` and no picker. Pro and Pro Max are separate even where Apple describes them on one page, as are iPhone 15 and 15 Plus, each iPad size (iPad Pro 11-inch (M5) and 13-inch (M5)), each MacBook size and each Apple Watch case size.
- Use Australian models, prices and dates in `value`. Where the United States differs, add `us` to the spec, with its own `value` and `evidence`, such as `"us": { "value": { "USD": 1099 }, "evidence": [...] }`. Every price needs one if the device was sold there, because the app shows no price for the US without it. A date needs one only when it differs, and `announced` usually does. US prices are Apple's list price before tax. If something differs by another region, say so in `note`.
- `1TB` is `1024` GB. "USB 2" is `0.48` Gbps and "USB 3 (up to 10 Gbps)" is `10`.
- If the same chip ships with different CPU or GPU core counts, give it `variants` and name the right one in the device's `chip` value (Macs name it in `configurations` instead). Otherwise put the counts in the chip's own `specs`. Variant ids are `<n>-core-gpu` when only the GPU differs, and `<n>-core-cpu-<n>-core-gpu` otherwise, and always for M-series chips. Check the variants a part already has before adding one. If Apple names the chip but not which version a device has, link the chip without a `variant` and say so in `note`.
- "Doesn't have it" still needs evidence. For a port or slot that isn't there, use `false`, `0` or `[]` and quote Apple's list of the ports it does have, with a `note`.
- Apple gives some sizes in cm and kg. `height`, `width` and `depth` are mm, and `weight` is g. Quote the text as Apple prints it.
- `resolution` is `[x, y]` in pixels, always in that order, whichever side is longer. On a screen that stands upright, `x` is the narrower side, as on an iPhone, iPad or Apple Watch.
- The enclosure material is often only in the environment section of a tech specs page, such as "100% recycled aluminium in the enclosure".
- For a part Apple introduced after this phone, `"none"` can cite the announcement that introduced the part. Apple's N1 wireless chip arrived in September 2025, for example. `brightnessMinimum` is only for displays with low-brightness technology, such as 1 nit. Leave it out on the rest. `brightnessHDR` and `brightnessOutdoor` are left out the same way on displays that aren't HDR or have no outdoor boost. `thermal` is only for a heatsink or vapour chamber Apple names, and is left out on devices without one. Macs don't have it: `fanless` says whether a Mac has a fan.
- `launchOS` is the version released the same day as the device, or the last one before it. iPads from before iPadOS 13 give the iOS version, such as iOS 12. `latestOS` is the major version only.
- Accessories are things that work with the device. Leave out cases and chargers. An iPhone that supports Apple Pencil lists it here. An iPad lists Apple Pencils under `pencils` and keyboards under `keyboards` instead. Bands aren't tied to any watch, so no watch lists them.
- Links only go one way, from device to part. The app works out the reverse.
- `announced` is the date in Australia, which is usually a day after the US event. Some Australian releases keep the US date by mistake.
- Apple's spec pages sometimes list the model numbers of two phones together. Use `https://support.apple.com/en-au/108044` to get the right one, or `https://support.apple.com/en-au/108043` for iPads.
- If Apple's compare page and tech specs page disagree, use the compare page, because it covers every iPhone in one table. Say what the other page says in `note`.
- `predecessor` is the previous model in the same line. Leave it out if there isn't a real one.
- `cutout` says what the display gives up at the top. iPhones: `Square Display` (Home button below the display, no cutout), `Notch` (iPhone X to 12), `Smaller Notch` (iPhone 13 and later notched phones), `Dynamic Island`, `Smaller Dynamic Island` (iPhone 18 Pro), `Side Dynamic Island` (iPhone Duo's outer display) and `Under Display` (iPhone Duo's inner display). iPads: `Home Button` or `No Home Button`. Macs: `None`, `Notch` or `Dynamic Island`.
- `threeDTouch` is the pressure-sensitive display on iPhone 6s to iPhone XS. iPhone XR and every iPhone since use Haptic Touch, a long press, so they're `false`.

### Pomology Score

`pomologyScore` is worked out from the Geekbench scores, never collected or typed in. After adding or changing any Geekbench score, run `python3 Tools/unify_geekbench.py --write`. It fits every device together, so other devices' scores can move a little too. It needs the device's `chip`, and is marked `computed` instead of having evidence.

## Cameras, sensors and Mac hardware

These fields are filled in from Apple's tech specs page first.

- Each entry in `cameras` is one lens, with its own `aperture`, `focalLength`, `fieldOfView`, `pixelSize`, `lensElements`, `stabilisation`, `cameraAutofocus`, `slowMotion` and `cameraVideo`.
- When Apple lists a feature for the phone and not for a lens, only record it on the lens Apple names. Otherwise use `null` with a note.
- `null` is only for a value you looked for and couldn't find. The note says what was missing, such as "Apple gives no focal length."
- `stabilisation` is `None` and `slowMotion` is `None` only when Apple's list of camera features is there and doesn't have it. Quote the list.
- `gyroscope`, `accelerometer`, `barometer`, `compass`, `proximitySensor` and `ambientLightSensor` come from the Sensors list. A sensor missing from a complete list is `false`, quoting a line of the list, with a note.
- `nfc` is `Reader Mode` when Apple lists NFC with reader mode, and `Apple Pay Only` when NFC only pays.
- Mac `configurations` hold `memoryType`, `storageKind`, `graphics` and `graphicsMemory`, because they change with the processor. The last two are for Intel Macs only.
- `opticalDrive`, `fireWire` and `displayOutput` go on the Mac.
- `clockSpeed` and `turboSpeed` go on the chip, or on each of its variants. Apple gives them for Intel Macs. It doesn't for its own chips, so those need two independent sources that agree.

## iPads

Most iPads since iPad Air (M1) share the same kinds of facts, so the rules above all apply. These are the differences.

- `id` follows Apple's name, such as `ipad-pro-13-inch-m5`, `ipad-air-11-inch-m3`, `ipad-a16` or `ipad-mini-a17-pro`. `line` is `standard`, `air`, `pro` or `mini`.
- Some iPads change CPU cores or memory with storage, such as iPad Pro (M5). Give `ram` and the chip `variant` for the smallest storage size, then add `byStorage` to `ram`, such as `[{ "memory": [12], "storage": [256, 512], "variant": "9-core-cpu-10-core-gpu" }, { "memory": [16], "storage": [1024, 2048], "variant": "10-core-cpu-10-core-gpu" }]`. Leave out `variant` when the chip is the same at every size. The evidence has to cover every group.
- Apple now publishes memory on many iPad tech specs pages. Use Apple's figure where it does.
- iPads have `waterRating` and `waterDepth`. Leave them out when Apple gives none.
- `refreshRate` is 120 on an iPad with ProMotion and 60 on every other iPad, even where Apple's page gives no rate.
- Leave `maxFrameRate4K` out on an iPad that can't record 4K.
- `zoomLevels` is `[1]` for an iPad with one rear camera, quoting that camera, with a `note` that any other zoom is digital.
- Device-wide values describe the Wi-Fi model. `weightCellular`, `launchPriceCellular` and `webBrowsingCellular` describe the Wi-Fi + Cellular model, and so do `cellular`, `sim` and `modem`. `modelNumbers` lists both.
- `videoPlayback` is Apple's "surfing the web on Wi-Fi or watching video" figure. `batteryEnergy` is the watt-hour figure on the tech specs page, and `batteryCapacity` is the mAh figure, from Apple's EU sheet where there is one.
- `displayName` is the name Apple gives the display, such as Liquid Retina or Ultra Retina XDR. `nanoTexture` is true when any configuration offers it. Say which in `note`.
- `finishes`: use the enclosure material for both `frame` and `back`, as the tech specs page gives it.
- `pencils` lists every Apple Pencil on Apple's compatibility page for this iPad, `https://support.apple.com/en-au/108937`. If the iPad needs an adapter for one, say so in `note`. Leave `pencils` out when no Apple Pencil works with the iPad.
- `pencilHover` is whether the iPad supports Apple Pencil hover. It's the only Apple Pencil feature that depends on the iPad as well as the Pencil. Apple lists the iPads that support hover in a footnote on the Apple Pencil tech specs pages and on `https://www.apple.com/au/apple-pencil/`.
- `externalDisplays` and `externalDisplayMax` come from the Display Support section of the tech specs page. Older pages have no such section: there, the "Video mirroring and video out support" line means one display at the resolution it gives.
- `fullExternalDisplay` is whether the iPad can use an external display as a second screen with Stage Manager, rather than only mirroring. Apple lists these iPads in a footnote to its iPadOS announcements on Newsroom. Stage Manager itself isn't recorded, because Apple ties it to the iPadOS version.
- `keyboards` lists every Apple keyboard that Apple says fits this iPad, from `https://www.apple.com/au/ipad-keyboards/` and the keyboard's tech specs page. Each keyboard size is its own part, so list the one for this iPad's size. Check `Parts/` first, because a keyboard often fits two generations. If Apple has no keyboard for an iPad, use `[]` and quote the compare page's blank keyboard row. Leave `keyboards` out when the iPad's keyboards are ones Apple no longer sells.

## Macs

Most Macs share the same kinds of facts, so the rules above apply. These are the differences.

- Each Mac model, size and chip family gets its own file, such as `macbook-pro-14-inch-m4-pro` and `macbook-pro-14-inch-m4-max`, even where one tech specs page covers both chips. Where Apple splits a model across two tech specs pages, such as iMac (24-inch, 2024) with two ports and with four ports, follow Apple's split.
- `id` follows Apple's name, such as `macbook-air-13-inch-m4`, `imac-24-inch-m4-four-ports`, `mac-mini-m4-pro` or `mac-studio-m3-ultra`. `line` is `macbook-air`, `macbook-pro`, `imac`, `mac-mini`, `mac-studio`, `mac-pro` or `macbook-neo`, and `formFactor` follows from it: MacBooks are `Laptop`, iMacs are `All-in-One`, and the rest are `Desktop`.
- `chip` links to the chip family, such as `m4-pro`, with no `variant`. Mac chips are parts with `"type": "chip"`, like the A-series chips, plus `memoryBandwidth`.
- `configurations` has one entry for each version of the chip this Mac is sold with, such as the 12-core and 14-core M4 Pro. When a chip has more than one version, give its part `variants`, and use each variant's `id` as the configuration's `id`. A chip with one version gets one configuration. Name each one the way Apple does, such as `12-core CPU, 16-core GPU`.
- A version Apple only sells configure-to-order has `memory` and `storageOptions` as `[]`, everything in `memoryToOrder` and `storageToOrder`, and a `startingPrice` that is the cheapest build Apple sells with it.
- The tech specs page often lists standard storage per chip, not per version. If Apple doesn't say which version comes with which, leave each version's `storageOptions` unknown, as `macbook-pro-14-inch-m5-pro.json` does. Don't use retailers for it.
- Newsroom usually gives one starting price per chip family. Give it to the cheapest version, and take the other versions' prices from EveryMac's Australian price list.
- `memoryBandwidth` that depends on the memory size, such as on M6, goes in as the base figure with the rest in `note`.
- Each configuration holds what changes with the chip version:
	- `memory` and `storageOptions` are the sizes in Apple's standard configurations, the first list on the tech specs page.
	- `memoryToOrder` and `storageToOrder` are the larger "Configurable to" sizes that aren't standard. Use an empty list when there are none.
	- When a memory size is only sold with some storage sizes, add `byStorage` to `memory`: groups of `memory` and `storage` sizes that are sold together, including the configure-to-order ones, with evidence for the limit. Leave it out when every combination is sold, or when Apple doesn't say.
	- `startingPrice` is the Australian price on release of the cheapest standard configuration with that version. The device's `launchPrice` is the cheapest of these.
	- `powerAdapter` lists the adapters in the box, or that Apple lets you pick at no cost. `powerAdapterToOrder` lists the ones that cost extra. Laptops and iMacs only.
- Anything else that changes between configurations goes on the device as the standard configuration's value, with the rest in `note`. If a configure-to-order option changes it, say so too.
- MacBook Neo is `line` `macbook-neo`, a laptop. A Mac with no Thunderbolt has `thunderboltPorts` `0` and `thunderboltVersion` `None`.
- Intel Macs link to a chip part for the processor generation, such as `core-8th-generation`, and each `configurations` entry is one of its variants, named by speed and cores, such as `2-3ghz-quad-core-i5`. Put a processor Apple only sells configure-to-order in the device's `notes`, not in a configuration of its own. Each Apple tech specs page is one file, so the 13-inch MacBook Pro with two Thunderbolt ports and the one with four are separate.
- Desktops have no `screens` and no `cameras`. Laptops and iMacs have one screen and their built-in cameras, all `Front`. `cameraVideo` is the camera's highest video resolution, such as 1080p.
- Display: `brightnessTypical` is Apple's SDR figure, `brightnessHDR` its peak HDR figure, and `brightnessOutdoor` its outdoor SDR figure where Apple gives one. `cutout` is `Notch`, `Dynamic Island`, or `None` when the camera sits in the bezel above the display. `refreshRate` is 120 with ProMotion and 60 on every other Mac. `touchscreen` is `true` on a Mac with a touch display, such as MacBook Pro with PROLED XDR Display, and left out on the rest.
- Ports come from the Charging and Expansion section of the tech specs page. Count every port, front and back. `thunderboltVersion` is the name Apple gives them, such as `Thunderbolt / USB 4` or `Thunderbolt 5`. `usbCPorts` counts USB-C ports that aren't Thunderbolt, with their speed in `note`. Use `0` when Apple lists none. `usbSpeed` is the fastest port's rate. `hdmiMax` is only for a Mac with an HDMI port. `ethernet` lists every speed offered, and is empty when there's no Ethernet port.
- `externalDisplays` and `externalDisplayMax` come from the Display Support section. Give the most displays Apple lists at once, and the other arrangements in `note`.
- Battery: `batteryCapacity` is the rated mAh of the whole pack on laptops, never worked out from watt-hours. `batteryEnergy` is the watt-hour figure, `videoPlayback` is Apple's video streaming figure (Apple TV app movie playback on older pages), and `wirelessWeb` is its wireless web figure.
- `touchID` is true when it's built into the Mac or into the keyboard in the box. If it's configure-to-order, say so in `note`.
- `deskView` is Desk View from the Mac's own camera, as Apple lists under Camera. Desk View through an iPhone depends on macOS, so it doesn't count.
- `fanCooled` is true when the Mac has a fan, and false when Apple describes a fanless design.
- Apple quotes no fast-charge time for any Mac, so Macs have no `fastChargeTime`. `fastChargeAdapter` is the adapter Apple says fast-charges a MacBook, and is left out where Apple doesn't call it fast-charge capable. iPads leave out both where Apple quotes no time.
- `finishes`: as for iPads, the enclosure material for both `frame` and `back`.
- Apple publishes Mac model identifiers on its Identify your Mac model pages, such as `https://support.apple.com/en-au/108052` for MacBook Pro, so one Apple source is enough. It publishes memory on the tech specs page.
- The identify pages often list two identifiers for an M-series Pro and Max pair without saying which is which. Leave `modelIdentifier` unknown then. They give part numbers, not the A model numbers `modelNumbers` wants. Take those from EveryMac's model number lists, checked against AppleDB or The Apple Wiki.
- Apple rounds screen sizes in names, such as 24-inch for a 23.5-inch display. `screenSize` is the actual figure. An iMac's `depth` is its stand's depth.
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

- **Each size is its own part**, like each iPad size is its own device, such as `magic-keyboard-for-ipad-air-11-inch-m3` and `magic-keyboard-for-ipad-air-13-inch-m3`. Name the id after Apple's name, the size and the chip of the first iPad it came with, such as `magic-keyboard-for-ipad-pro-11-inch-m4`. It stays one part when it also fits newer iPads. `keyboardScreenSize` is the iPad size in Apple's name, such as `11` or `13`, and the validator checks that an iPad only lists keyboards made for its size.
- Its `specs` hold the trackpad, haptic trackpad, function row, backlit keys, pass-through charging, how it connects, key travel where Apple gives it, hinge, viewing angles, whether the keyboard detaches and materials, from `https://www.apple.com/au/ipad-keyboards/` and its tech specs page.
- The `product` properties hold its dates, price, weight and model numbers, as for Apple Pencils. `productModelNumbers` lists the Australian English model first.
- `finishes` lists the colours sold in this size.

## AirPods

Each AirPods model is a device with `"category": "airpods"`, built from Apple's tech specs page. The rules above all apply. These are the differences.

- **One file per model Apple sells**, such as `airpods-pro-3`, `airpods-4` and `airpods-4-with-active-noise-cancellation`. AirPods 4 and AirPods 4 with Active Noise Cancellation are separate files because Apple sells them as two products with different hardware. AirPods Max (Lightning) and AirPods Max (USB-C) are separate too, because Apple sells them as different headphones. A new charging case for the same earbuds isn't a new file. `line` is `standard`, `pro` or `max`.
- `screens` and `cameras` are empty lists. `finishes` have a name and evidence, with no frame or back.
- Device-wide values describe the earbuds, or the headphones for AirPods Max. `weight`, `height`, `width` and `depth` are for one earbud. `modelNumbers` lists the earbuds' or headphones' models.
- `chip` links to the H-series chip, a `chip` part such as `h2`, which needs no chip specs.
- `chargingCases` has one entry for each charging case the model has been sold with, such as the Lightning and USB-C cases of AirPods Pro 2. Each holds the case's port, MagSafe, Qi and Apple Watch charging, speaker, lanyard loop, Ultra Wideband chip, water rating, weight, dimensions, listening time with the case, the date it was first sold and its own model numbers. The first case's `chargingCaseReleased` is the AirPods' `released`. AirPods Max have no charging case, and `chargingPort` holds their port instead.
- `listeningTime` is Apple's figure on one charge, with noise cancellation on where the AirPods have it. Give Apple's other figures, such as with Transparency or noise cancellation off, in `note`.
- `sweatResistance` is the earbuds' rating, left out where Apple gives none, as on AirPods Max. `chargingCaseWaterRating` is the case's, unknown when Apple gives none.
- Sensors are recorded as hardware: skin-detect, motion- and speech-detecting accelerometers, gyroscope and heart rate. `controls` lists every control Apple names, such as force sensor or Digital Crown. `microphones` counts every microphone Apple lists in one earbud, or in AirPods Max.
- Audio features stay when Apple's compare page, `https://www.apple.com/au/airpods/compare/`, lists them by model, because they need the AirPods' hardware and H-series chip as well as firmware: Adaptive Audio, Conversation Awareness, Voice Isolation, Personalised Volume, Adaptive EQ, Spatial Audio with head tracking, Lossless Audio, Live Translation, pressure equalisation and the hearing health features. Hearing Test and Hearing Aid also need approval in each country, so say in `note` whether Australia has them. A blank cell for one of these yes/no features on the compare page is `false`, as on the iPhone compare page.
- Leave out what every AirPods model in scope has, such as automatic switching, Siri and audio sharing, and the firmware version.
- Apple's model numbers for AirPods and their cases are on `https://support.apple.com/en-au/109525`.
- AirPods Max 2's specs are on `https://www.apple.com/au/airpods-max/specs/`.
- "Optical in-ear sensor" counts as `skinDetectSensor`.
- Apple's spec pages don't name the colour of white AirPods. The colour rows on the AirPods compare page do, so quote `White` from there.
- Say in `hearingHealth`'s `note` what `https://www.apple.com/au/airpods-pro/feature-availability/` lists for Australia, and leave out what it doesn't list.

## HomePods

- `id` follows Apple's name, such as `homepod`, `homepod-mini-2` or `homepod-2nd-generation`. `line` is `standard` or `mini`.
- HomePods have no screens and no cameras. They have no cases, configurations or charging cases.
- `chip` links to the S-series chip, such as `s10`. Apple often names the chip without its core counts, so a part with no specs is enough.
- Audio is hardware: `woofer`, `tweeters`, `fullRangeDrivers`, `passiveRadiators`, `spatialAudio`, `roomSensing`, `stereoPair`, `multiroomAudio`, `surroundSound`, `soundRecognition` and `dolbyAtmos`. Use `0` for a count Apple lists none of, and leave out `woofer` on a speaker without one, such as the mini.
- `temperatureSensor` and `humiditySensor` are separate, though Apple lists them on one line, so both can cite the same quote. `thread`, `wifi`, `bluetooth`, `microphones` and `ultraWidebandChip` work as on other devices.
- `height` and `width` are the speaker's own. A round model gives one diameter, so use it for `depth` too and say so in `note`.
- Apple gives the mini's release as "the week of", so use the Monday and say so in `note`.
- Apple publishes no model numbers for HomePods. Take them from EveryMac, checked against The Apple Wiki.

## Apple TVs

- `id` follows Apple's name and generation, such as `apple-tv-4k-4th-generation`. `line` is `standard`.
- An Apple TV has no screens and no cameras, and no cases, configurations or charging cases.
- `maxResolution`, `hdrFormats` and `hdmiVersion` describe the video output, and `remote` names the Siri Remote in the box.
- `storage`, `ethernet`, `thread`, `wifi` and `microphones` work as on other devices. `dolbyAtmos` says whether Apple lists Dolby Atmos.
- Apple sold the 3rd generation with two storage sizes, where only the larger one has Ethernet. Use one file and explain which is which in `note`.
- `launchOS` and `latestOS` are for models that run tvOS, from Apple TV HD on. Leave both out on the 1st, 2nd and 3rd generation, which run Apple TV Software.
- An Apple TV with no built-in microphone leaves `microphones` unknown, because the property is a count and `0` needs `allowNone`.

## AirTags

Each AirTag is a part with `"type": "airtag"`, in `Parts/AirTags/`, and each file is checked against `Schemas/airtag.schema.json`.

- `airtagDiameter` and `airtagThickness` are the round body's. `airtagBattery` is the battery Apple names, not a capacity Apple doesn't give.
- `airtagUltraWideband` links to the Ultra Wideband part, such as `ultra-wideband-2`.
- Apple sells one colour, so the photo has no finish.

## Displays

Each Apple display is a part with `"type": "display"`, in `Parts/Displays/`, and each file is checked against `Schemas/display.schema.json`.

- One file per model. Two Studio Displays share a name, so the 2026 one is `studio-display-2026`.
- `displaySize`, `displayResolution`, `displayPixelDensity`, `displayBrightness` and `displayColourGamut` describe the screen. `displayBrightnessHDR` is only for a display Apple rates for HDR.
- `displayRefreshRate` stays unknown when Apple's page gives no figure. Don't assume 60.
- `displayPorts` lists every port in Apple's words. `displayHostCharging` is the watts the display gives the Mac.
- `productPartNumbers` holds Apple's part numbers from `https://support.apple.com/en-au/126265`, which gives part numbers but no model numbers. The tech specs page is still the source for the stand list.
- A display with no built-in camera or speakers leaves those properties out.

## Apple TV remotes

Each Apple TV remote is a part with `"type": "remote"`, in `Parts/Remotes/`, and each file is checked against `Schemas/remote.schema.json`.

- One file per generation, such as `siri-remote-4th-generation`. It takes the `product` facts and the `accessory` connection and charging facts.
- `remoteInput`, `remoteSiri`, `remoteIR`, `remoteFindMy`, `remoteMaterial` and `remoteColour` are the remote's own hardware.
- Every remote is one colour, so the photo has no finish.

## HomeViews

- Each model is its own device, such as `apple-homeview` and `apple-homeview-wall-mounted`. `line` is `standard` or `wall-mount`.
- A HomeView has one screen and one front camera. `screenSize` is the measured diagonal, so 6.98 inches where Apple calls it 7.
- `multiTouch`, `proximitySensing` and `wallMount` are its own properties. `wallMount` is false for the tabletop model, which uses a mount sold separately.
- The tabletop model tilts, so Apple gives a range of heights and depths. Store one figure and give the range in `note`.
- Audio and sensors work as on HomePods. The wall-mounted model has no woofer and no passive radiators, so leave `woofer` out and use `0`.

## Apple Vision Pro

Apple Vision Pro devices have `"category": "vision"` and follow `Schemas/vision.schema.json`, which copies the Mac's shape with a few changes: one display, its cameras, one finish with a frame and no back, and no configurations.

- `id` follows Apple's name, such as `apple-vision-pro` or `apple-vision-pro-m5`. `line` is always `standard`.
- `chip` links to the main chip, and `coProcessor` to the chip Apple pairs with it, the R1. `r1` has no CPU or GPU of its own, so it holds only its memory bandwidth.
- `eyesight` is whether the outward display shows the wearer's eyes. Apple never names the colour; the one finish is Silver, as Adon confirmed.
- `straps` lists every Apple head strap that Apple says fits this device. They are names, not parts, because Apple sells them without a photo the catalogue can copy.
- Apple publishes no dimensions, so `height`, `width` and `depth` come from Adon, confirmed in `note`. `weight` is the low end of Apple's range, with the rest in `note`.
- The display has no brightness setting of its own, so `brightnessMinimum` is unknown even though the display has a known range.
- `launchOS` and `latestOS` name a visionOS version, such as `visionOS 26`, which has its own file in `Assets/Data/Systems`.

## Apple Watches

The rules above apply to Apple Watches too. These are the differences.

- `id` follows Apple's name and the case size, such as `apple-watch-series-11-46mm` or `apple-watch-se-3rd-generation-40mm`. A model sold in one size leaves the size out, such as `apple-watch-ultra-3`. `line` is `series`, `se` or `ultra`.
- Each case size is its own device, like each iPad size. `caseSize` is the size Apple names it by, and `height`, `width` and `depth` are the case's.
- The device's `height`, `width` and `depth` are the aluminium case's, with other materials' sizes in `note`.
- A case weight that changes with the colour is the lightest one, with the rest in `note`. A GPS + Cellular case can be lighter than the GPS one.
- `refreshRate` is 60 on every watch.
- `caseBack` for each material is on `https://support.apple.com/en-au/108056` (Identify your Apple Watch). The compare page words it differently, so put that in `note`.
- Apple usually gives one starting price, for the cheapest case in the smallest size. Leave other `casePrice` values unknown, and `launchPrice` for sizes it doesn't cover.
- "Second-generation Ultra Wideband chip" is `ultra-wideband-2`.
- `cases` has one entry for each case material and connectivity sold in that size, such as aluminium GPS, aluminium GPS + Cellular and titanium GPS + Cellular. Give each an id like `aluminium-gps` or `titanium-cellular` and a name like `Aluminium, GPS`. Each holds `caseMaterial`, `caseCellular`, `caseWeight`, `caseCrystal` (Ion-X glass, Ceramic Shield 2 or sapphire crystal), `caseBack` and `casePrice`, because those change from case to case. Hermès and other special editions get a case of their own only if Apple lists them on the same tech specs page.
- The device's `weight` is the lightest case and its `launchPrice` is the cheapest. The validator checks both.
- `finishes`: one for each colour. `frame` is that colour's case material, spelt exactly like a `caseMaterial` option, and `back` is that case's back, as in `caseBack`. The validator checks that every finish matches a case. Band colours aren't finishes.
- `cellular` and `sim` describe the GPS + Cellular model. If a size isn't sold with cellular, they are `null` with a note saying so. Watches have no `modem`, because Apple names none and no two sources do.
- The screen has `displayArea` in square millimetres, as Apple gives it, instead of a size in inches. `brightnessPeak` is the highest brightness Apple lists and `brightnessMinimum` the lowest. Watches don't use `brightnessTypical` or `brightnessHDR`.
- Battery: `batteryLife` is Apple's all-day figure, `batteryLifeLowPower` is its Low Power Mode figure for that model, left out where Apple gives none, and `fastChargeTo80` is its 0 to 80% time, left out on watches that don't fast charge. Watches don't use `videoPlayback`, `batteryCapacity` or `fastChargeTime`.
- Water and dust: `waterResistance` is the depth in Apple's rating under ISO 22810, such as 50 or 100. `dustResistant` is IP6X. `diveCertified` is EN 13319. `depthGaugeRange` is only for watches with a depth gauge, and left out on every other watch.
- `gps` is `L1` or `L1 and L5` (Apple's precision dual-frequency GPS).
- `buttons` lists the Digital Crown, side button and Action button. `ultraWidebandChip`, `satellite` and `crashDetection` work the same way as on iPhones.
- Health & Sensors records the sensor, not the feature. `healthSensingSystem` is true only where Apple's tech specs list the sensors under that name. `heartSensorElectrical` is the hardware the ECG app uses. `bloodOxygenSensor` is true when the watch has the sensor, even where the feature is turned off in a region, so say that in `note` if Apple mentions it. Leave out features that watchOS and the chip decide, such as Vitals, Sleep Score, sleep apnoea and hypertension notifications, double tap and wrist flick.

## Bands

Each Apple Watch band is a part with `"type": "band"`, such as `sport-band`. A band style is one part, whatever its colours or lengths. Bands aren't tied to any watch, so watches don't link to them. Leave out bands Apple doesn't sell.

- `bandCaseSizes` lists the case sizes Apple sells the band in, taken from the case size filter on its store page.
- `finishes` lists every colour Apple sells that style in, using Apple's colour names. A special edition sold under a style, such as Pride Edition, is one of its colours.
- `images` holds a photo of each colour, with the band alone and no watch. Its file goes in `Assets/Photos/Devices/Watch/Bands/<band name>/<colour>.<ext>`, so the asset name is `Devices/Watch/Bands/<band name>/<colour>`.
- `bandMaterial` is `null` with a note when Apple's store description doesn't name the material.
- Apple's store lists only what it sells, so there's no record of a colour that Apple has stopped selling.

### The Bandbreite chart

Every band family and colour released up to 9 September 2024, including Nike's and Hermès', comes from the chart "Bandbreite — Every Apple Watch Band" by [Filip Chudzinski](https://bandbreite.watch), credited as the `bandbreite` source. Buy the PDF, keep it outside the repo and run:

```
uv run Tools/extract_bands.py <chart.pdf>
```

Then run `python3 Tools/harvest_bandbreite.py --catalog` for each band's own page, and `python3 Tools/import_band_prices.py` last. That one adds `australianPrice` from archived copies of Apple's Australian store, because Bandbreite's prices are American, and puts the chart's text in Australian spelling. It lists the bands with no Australian price, which show the US one, marked US$.

**Never edit a `chart` block or `Devices/Watch/Bands/Chart` by hand.** The script writes both, and running it again gives the same result. It writes nothing unless:

- every family has as many cards as the number after its name, apart from the few in `MISCOUNTS`, where the chart itself is wrong
- every card has a name, a date and either a photo or the chart's placeholder
- every piece of text, drawing and image on the page is used, or ignored for a reason it prints
- every extracted photo looks the same as its card when drawn over the page

For a badge it doesn't know, it saves a picture of the badge in `.cache/bands` and stops. Name badges after what they look like unless the chart makes their meaning plain. It has no legend.

In a part:

- `chart` holds what the chart shows. Its shape is `Schemas/band.schema.json`. `null` means the chart doesn't say, so `carbonNeutral` and `hermesStoreOnly` are only ever `true` or `null`.
- `finishes` and `images` still hold the colours quoted from Apple's store. When the chart has a colour of the same name, its band's `storeFinish` names the finish, and the app shows the chart's version. Pride and Unity editions are never matched, because each year's is a new design, and nor is Sport Band's 2026 Clementine, a different shade from the chart's 2019 one.
- A family that only the chart knows has `bandbreite` as its only source and no `specs`.

## Accessories

Accessories sold on their own are parts, and each `type` has its own list in the app:

| Kind | `type` | Folder in `Parts/` and `Photos/Devices/` |
|---|---|---|
| Mac keyboards, mice and trackpads | `accessory` | `Accessories/` |
| Power adapters, cables, Apple Watch chargers and MagSafe chargers, battery packs, wallets and stands | `charger` | `Chargers/` |

- They take the `product` facts and any `accessory` ones that apply, such as `chargerOutput`. Leave out the ones that don't.
- Cover everything Apple sold in 2015 or later, even if it came out earlier.
- The app groups Chargers & Cables by name: names starting with `Apple Watch` are Apple Watch chargers, those starting with `MagSafe` or `iPhone` are MagSafe, those with `Converter`, or `Adapter` but not `Cable`, are power adapters, and the rest are cables.
- One file for each version Apple gives its own model number, unless only the colour or the plug differs.
- Each one needs a photo (see Images). One sold in several colours can have `finishes`, with a photo for each.
- Older tech specs pages give the year only. Leave a date `null` with a note when no source gives the day.

## Legacy machines

Apple's old machines of every kind, such as early Macs and AirPort base stations, are parts with `"type": "legacy"`, in `Assets/Data/Parts/Legacy/`, with photos in `Assets/Photos/Devices/Legacy/<name>/`. They have their own list in the app, and their own download. Their pages are simple: photos, a paragraph, then rows.

- `family` is the heading it's listed under, one of `Apple I & Apple II`, `Apple III & Lisa`, `Macintosh`, `Power Macintosh`, `PowerBook`, `Newton`, `AirPort`, `Displays`, `Printers` or `Other`.
- `summary` is the paragraph on its page: a few sentences.
- The photos matter most. At least one is required, and the first is the one in the header and lists. Add more without `finish`, such as the front, back and inside, each with an optional `caption` shown under it.
- A photo whose licence asks for credit, such as CC BY or CC BY-SA, also needs an entry in `Pomology/Model/Credits.swift`, so About names its author. Public domain and CC0 photos don't.
- The rows are any of `legacyProcessor`, `legacyMemory`, `legacyStorage`, `legacyDisplay`, `legacyPorts`, `legacySystem` and `legacyCodename`, plus the `product` facts, the `accessory` ones that apply, and on AirPort the `router` ones. All are optional, so leave out what you can't source.

## Layout

`layout` says where each button, port, camera, sensor and display cutout is, in millimetres. The app draws its dimensions, buttons and camera diagrams from it, and leaves out a part that isn't listed, so leave out one whose place you can't find. The outlines of AirPods, HomePods, Vision Pro and HomeView's stand are drawn in the app.

- `face` is the side it's on, and `x` and `y` are its **centre**, from the left and top of that face as you look at it. So the back's `x` starts at the edge that's on the right from the front.
- A part on a thin edge gives only its place along it: `y` and `height` on the left and right, `x` and `width` on the top and bottom. On a MacBook's left and right, `y` starts at the hinge.
- `state` is only for a part that moves: `open` or `closed` on iPhone Duo, and `case` for the AirPods charging case.
- `radius` is a corner radius, left out for circles. `rise` is how far it stands out from the body, and a lens counts from the back glass rather than from its plateau.
- `source` is one of the file's `sources`. Use the figures printed on Apple's dimensional drawings, which are in the Accessory Design Guidelines and its archived editions.
- Add `"estimated": true` when any of its figures was measured off a drawing, photo or 3D model, or taken from a similar device. If Apple prints some of them, say which in `note`.

## True Tone, colour gamut and Centre Stage

These apply to iPhones and iPads. They're optional for now, because the iPhone files don't have them yet. Add them to every new device anyway.

## Images

Each device can have `images`, one copy of Apple's product photo for each finish in the app. They aren't specs, so they have no evidence.

Apple Pencils, keyboards and Magic accessories have `images` too. **Every one of them needs a photo**, and the validator fails when one is missing.

- A part that comes in one colour has a single photo with no `finish`, such as `Devices/Pencils/Apple Pencil Pro/Product` or `Devices/Accessories/Magic Mouse (USB-C)/Product`.
- A part that comes in more than one colour has one photo for each of its `finishes`, named after the finish, such as `Devices/Keyboards/Magic Keyboard for iPad Air 11-inch/White` and `.../Black`.
- Take the photo from Apple's store, as `https://store.storeimages.cdn-apple.com/1/as-images.apple.com/is/<SKU>?wid=1200&hei=1200&fmt=png-alpha`, and open the file to check it. A `note` says so when the photo shows a newer generation of the same part.

- Save one image for each finish, such as `Assets/Photos/Devices/AirPods/AirPods Pro 3/White.png`, which is called `Devices/AirPods/AirPods Pro 3/White`.
- A photo's file is `Assets/Photos/<asset name>.<ext>`, such as `Assets/Photos/Devices/AirPods/AirPods 4/Product.png` for `Devices/AirPods/AirPods 4/Product`. A dark version goes beside it as `<name>~dark.<ext>`. Photos don't ship in the app: the Publish data workflow uploads them and the app downloads each one by its asset name.
- Each entry has `"finish"`, spelt exactly as `finishes` spells it, and `"asset"` with that name. Every folder in the catalogue is a namespace, so keep images inside `Devices/<category>` or `Systems`.
- **Every finish needs its own image.** The validator fails when one is missing, when an image isn't a finish, or when two images show the same finish. A device can still have no `images` at all.
- AirPods photos show both earbuds in the open case. Take them from Apple's store page at `apple.com/au/shop/buy-airpods`, as `https://as-images.apple.com/is/<name>?wid=800&hei=800&fmt=png-alpha`, and open the file to check it. Apple publishes no dark photos of devices, so device photos have no dark variant.
- Every finish of a device uses the same pose, angle and scale, and devices in a category match where they can. iPhones and iPads are upright, with the back at left and the front overlapping it. If one finish has no photo in that pose, switch the whole device to a pose every finish has.
- Photos have a transparent background and sit centred on a square canvas, with the longest side at 92% of it. If a background can't be removed cleanly, keep every finish of that device on white.
- Apple's compare pages have the best matching set of iPhones and iPads, with one photo for each finish. Old versions still download from Apple, so use the Wayback Machine only to find their names: list `apple.com/v/iphone/compare/*` or `apple.com/v/ipad/compare/*` in its CDX index and take the `_large_2x` files. The store address above also still serves many old names, such as `iphone-xs-space-select-2018`, with real transparency.
- Every image is a copy inside the repo, under `Assets/Photos`. Never link one to an outside site, even when the copy hasn't been made yet.

## Finish appearance

A finish's `appearance` says what it looks like, and the app draws its capsule from it. It's one surface, the one people know the colour by: the back of an iPhone or iPad, the lid of a Mac, the case of an Apple Watch, the shell of AirPods, the mesh of a HomePod. A finish named after the front of a device with a plain metal back, such as a black iPad 2, is its front glass. iPhone 17 Pro, 17 Pro Max, 18 Pro and 18 Pro Max also have an `edge`: the face is the glass panel on the back, and the edge is the aluminium body around it, measured from the camera plateau or frame. No other device has one, so leave an iPhone's frame out, except on iPhones with brushed titanium (15 Pro and 16 Pro), where the titanium frame is the surface to measure instead of the back.

1. Look at the photo: `swift Tools/sample_colour.swift <photo> view <out.png>` makes a copy with a grid in tenths. Never go by the colour's name, because the same name changes from year to year.
2. Measure it: `swift Tools/sample_colour.swift <photo> 0.4,0.3,0.1,0.05` reads that area. Pick a flat, evenly lit part of the surface, away from logos, lenses, bands, screens and reflections, and try a few. Use the full-size photo.
3. `colour` is the middle of an evenly lit area. `highlight` is where light catches that same surface and `shadow` is where it falls away; measure them where the photo shows them, and leave them out where it doesn't.
4. `material` is the real material, from `frame` or `back`. Ceramic Shield is `glass`. `treatment` is how it's worked:
   - `anodised`: the satin aluminium of most Macs, iPads, iPhones and Apple Watches
   - `blasted`: dull, even titanium, such as Apple Watch Ultra
   - `brushed`: visible straight lines, such as the frame of iPhone 15 Pro
   - `polished`: a mirror, such as stainless steel, polished titanium and jet black aluminium, which also takes `roughness` 0.03 and `gloss` 1 because it's the shiniest of them
   - `glossy`: shiny glass, ceramic and plastic
   - `frosted`: textured matte glass
   - `matte`: plastic or ceramic with no shine
   - `woven`: mesh and fabric
5. Add a number only when the treatment's own look is wrong for this finish. Their defaults are in `FinishTreatment.light` in `Pomology/Model/FinishAppearance.swift`.
6. Check it: `Tools/preview_finishes.sh <out.png> <device file>` draws the capsule beside the photo with the app's own shader. Look at it and adjust until they match.

## Sources

Use Apple first:

1. `python3 Tools/compare_column.py "iPhone 14"` prints that phone's whole column from Apple's compare page. Cite it as `https://www.apple.com/au/iphone/compare/`. For an iPad, pass its name as Apple's iPad compare page gives it, and cite `https://www.apple.com/au/ipad/compare/`. It reads the Mac, Apple Watch and AirPods compare pages too, such as `"MacBook Pro 14-in. (M5 Pro)"`, `"Apple Watch Series 12"` or `"AirPods Pro 3"`. Names are as the compare page gives them, such as `"iPad Pro 11-in. (M5)"`. It leaves out price rows that don't line up, so take prices from Newsroom.
2. The device's tech specs page on `support.apple.com/en-au`. Fetch slowly, because that site blocks rapid requests.
3. Apple Newsroom (`apple.com/au/newsroom`) for dates, the starting price and what changed. An Australian article's address can differ from the US one.

Other useful Apple pages:

- Battery capacity: search for the phone's EU product information sheet on `regulatoryinfo.apple.com`. The iPhone Duo's is cited in `iphone-duo.json`. Older phones may not have one.
- Model numbers: `https://support.apple.com/en-au/108044`
- Latest iOS: `https://support.apple.com/en-au/guide/iphone/iphe3fa5df43/ios`
- Latest iPadOS: `https://support.apple.com/en-au/guide/ipad/ipad213a25b2/ipados`
- Apple Pencil compatibility: `https://support.apple.com/en-au/108937`

`batteryCapacity` applies to iPhones, iPads, MacBooks, Apple Watches, AirPods (one earbud, or the AirPods Max headphones, not the case), iPods and Apple Vision Pro (its external battery). Use `null` with a `note` where no source gives it. Never calculate it from watt-hours, or copy it from a similar model without a source saying they share the battery. Ratings of third-party replacement batteries don't count.

Apple doesn't publish memory for iPhones, or model identifiers or most modem names for iPhones and iPads. Some iPads' pages don't give memory either. Those, and any battery capacity without an Apple sheet, need **two independent sources that agree**. Sites that copy each other count as one. Regulatory filings and real teardowns are the strongest. If you can't find two, leave the value unknown. If sources disagree, leave it unknown and report the conflict. Don't spend long on these.

`bun run validate` doesn't check this rule, so check it yourself. The one exception is a value Adon confirms himself: his word settles it. Record it with the sources you have and say in the `note` that he confirmed it. If no page states it, add a source with publisher `Owner`, title `Confirmed by Adon` and the repository's URL, and quote his words.

## Operating systems

Each major version of each platform has one file in `Assets/Data/Systems/`, such as `ios-18.json` or `macos-15.json`, with `"kind": "system"`. Copy an existing one.

- `version` is the major number. Before macOS 11 the second number was the major one, so Mac OS X 10.0 to macOS 10.15 have `"version": 10` and `minor`, such as `macos-10-14` with `"minor": 14`, and devices name them as `macOS 10.14`. `name` is only for versions Apple names, such as Sequoia.
- `introduced` is the date Apple announced it, in Australia. Its year groups the app's list and decides which versions are equivalent, so each platform has one version a year and the date can't be unknown.
- `released` is when everyone could get it.
- Use Apple Newsroom (`apple.com/au/newsroom`) for both dates. Versions from before iOS 13 and macOS 11 can use Wikipedia's version histories. `introduced` is the date in Australia, the same as the event that lists the system, so when the source gives the US date, use the event's date and say in the note what the US date was. `released` can keep the US date, with a note saying so.
- `icon` names a copy in `Assets/Photos/Systems`, as `"asset": "Systems/ios-18"` for `Assets/Photos/Systems/ios-18.png`, with a dark version as `ios-18~dark.png` when there is one. Make it from Apple's icon at `https://developer.apple.com/assets/elements/icons/<name>/<name>-256x256_2x.png`. Prefer the numbered icon, and open it to check it. Apple's iOS 26 and iPadOS 26 files say the platform's name instead, so those two use AppleDB's numbered `ios26` and `ipados26`. iPadOS, macOS and watchOS 27 use iOS 27's, as Apple's developer pages do. For a version Apple has taken down, use AppleDB's copy at `https://img.appledb.dev/images@256/<name>/0.png`, such as `watchos9` or `Ventura`. Never use AppleDB's general logo in place of a version's own image.
- Some versions have a dark icon too, at `https://img.appledb.dev/images@256/<name>/0_dark.png`. Save it beside the light one as `<id>~dark.png`, and set `"darkVariant": true` in `icon`, as `ios-27` does. The app puts every other icon on white. Where there's none, the icon looks the same in dark mode. macOS has had dark mode since 10.14, so every version from then on needs one. Where AppleDB has none, put that release's dark wallpaper inside the light icon's ring, cropped the same way, from `https://512pixels.net/projects/default-mac-wallpapers-in-5k/`.
- `features` is optional: the main things the version added, most important first, up to 12. A high-level list, not every change. Each has a `title`, a one-line `description`, an SF `symbol` and `evidence`, the same as a past event's `highlights`.
- Don't list devices. The app works them out from each device's `launchOS` and `latestOS`.

**When a new version comes out, add its file and update `latestOS` on every device that gets it.** Otherwise the device disappears from the new version's supported list. Check each platform's devices against Apple's compatibility list, such as `https://support.apple.com/en-au/guide/iphone/iphe3fa5df43/ios`, and report any device where the list and the data disagree.

## Events

Each Apple announcement since September 2017 is one file in `Assets/Data/Events/Past/`, checked against `Schemas/event.schema.json`. Officially confirmed upcoming or live events go in `Assets/Data/Events/Confirmed/`, checked against `Schemas/confirmedEvent.schema.json`. Predictions go in `Assets/Data/Events/Upcoming/`, checked against `Schemas/upcomingEvent.schema.json`.

### Past events

- One file for each keynote, live or recorded, including WWDC (`format` `keynote`), and for each launch by press release that announces hardware or something notable (`release`). Launches on consecutive days are one event, dated the first day.
- `id` is `event-` and the date, which is also the file name.
- `date` is the date in Australia. `name` is only Apple's own name, and is left out when Apple gives none.
- `devices` lists the catalogue devices announced there. Each device is in one event at most, `announced` on the event date or up to 4 days after, and every device announced since the first event is in one. So add a new device to its event too.
- `systems` lists the operating systems first shown there.
- `invite` is Apple's invitation artwork, left out when there was none or no copy is available. Put one still image at `Assets/Photos/Events/<event id>.<ext>`, no wider than 2000 px and never upscaled, and name it as `"invite": { "asset": "Events/<event id>" }`.
- `icon` is a square crop of the event's Apple logo or emblem from its invitation artwork, shown in a circle where the event appears in lists. Put it at `Assets/Photos/Events/Icons/<event id>.<ext>` (512×512, never upscaled) and name it as `"icon": { "asset": "Events/Icons/<event id>" }`.
- `highlights` are the few notable announcements that aren't a catalogue device or an operating system, such as Apple Intelligence or Apple Card, each with evidence and an SF Symbol.
- Sources and quotes work as for devices, using Apple Newsroom. Check them with `python3 Tools/check_quotes.py <id>`.
- `watch` links to Apple's own uploads of the presentation (`youtube`, `appleTV` and `podcasts`), with no evidence. Only when Apple published none of those, `youtubeUnofficial` can link to someone else's YouTube upload of the whole presentation, which the app labels as unofficial.

### Upcoming events

These are your own predictions, written by hand, so they have no sources or evidence. Only `kind`, `id`, `title` and `date` are required. To add one, save this as `Assets/Data/Events/Upcoming/upcoming-2027-09.json` and change it:

```json
{
	"$schema": "../../../../Schemas/upcomingEvent.schema.json",
	"kind": "upcomingEvent",
	"id": "upcoming-2027-09",
	"title": "September event",
	"date": "2027-09",
	"format": "keynote",
	"summary": "New iPhones and Apple Watches.",
	"products": [
		{
			"name": "iPhone 19 Pro",
			"category": "iphone",
			"replaces": "iphone-18-pro",
			"note": "A guess."
		}
	],
	"highlights": [
		{
			"title": "iOS 28 release date",
			"description": "A date for everyone to update.",
			"symbol": "calendar"
		}
	]
}
```

`date` is a month (`2027-09`), or a quarter (`2027-Q1`), half (`2027-H1`) or whole year (`2027`) when that's as close as the guess gets. The timeline puts a quarter, half or year at its last month. `id` is `upcoming-` and the date in lower case, such as `upcoming-2027-q1`, with a suffix such as `upcoming-2027-09-second` if a date has two. `replaces` is the id of a device in the catalogue.

## Beta timelines

Each update of each platform is one file in `Assets/Data/Betas/`, checked against `Schemas/betaTimeline.schema.json`, even when Apple ships the same build to several platforms. iOS 27.4 is `betas-ios-27-4.json`, and its `id` is the same without `.json`. The platforms are iOS, iPadOS, macOS, watchOS, tvOS, visionOS, HomePod Software and HomeView Software. The last two use `homepod` and `homeview` in ids, such as `betas-homepod-27-3`, and get timelines from 26.0 even for updates with no betas.

- `builds` lists every developer beta, public beta, release candidate and release, oldest first, with predictions after the real ones. A beta needs its `number`. A second build of the same beta, which Apple calls v2, adds `revision` 2.
- A real build needs `build`, Apple's build number, and `date`, the date in Australia. Apple posts betas at 10 am Pacific, which is the next day in Australia, so say so in `note`.
- Its evidence quotes the build's page on Apple's developer releases site, such as `https://developer.apple.com/news/releases/release-20261215f/`, for the title with the build number and for the date.
- `changes` lists what changed since the build before, a few words each with an SF Symbol and a `source`. Something Adon tells you uses the `owner` source. `devices` limits a change to the catalogue devices that get it. Leave `changes` out when nothing was reported. Never list generic changes, such as "Bug fixes", "Security fixes" or "Performance improvements", because every update has those. Name the specific bug, flaw or improvement, or leave it out. When a source only says a feature is in the update, not which build, put it on beta 1. Leave bug and security fixes, and anything that waits for new hardware or an announcement, on the release.
- A prediction has `"predicted": true` and no build number, evidence or changes. Its `date` can be a day, a month (`2027-01`), a quarter (`2027-Q1`), a half (`2027-H1`) or a year. `expected` says in a sentence what it should bring.
- `expected` on the timeline itself says what the whole update should bring. A timeline made only of predictions needs no sources.
- Timelines start at 26.0. Apple's releases site only lists betas back to 26.6, so older builds and their US dates come from The Apple Wiki's Beta Firmware and Firmware pages, and release dates from Apple's security releases page. Apart from HomePod and HomeView, an update with no betas, such as iOS 27.1, which only shipped on iPhone Duo, gets no timeline.
- AppleDB (`https://api.appledb.dev/ios/<osStr>;<build>.json`, publisher `AppleDB`) is trusted for a build Apple has no page for, with the date from Apple's security releases page where it lists one. Where the same version has another build only for particular hardware, the timelines list the main one, except HomePod Software.
- A point release's `note` starts with its version, such as `27.2.1.`.
- iOS, iPadOS, macOS, watchOS, tvOS and visionOS timelines that have a real build need their system, such as `ios-27`, in the catalogue.

## Lifecycle status

The app works out each device's status (Coming Soon, On Sale, Refurbished by Apple, Supported, No Longer Updated, Vintage, Obsolete) from `LifecycleStatus.swift`. Dates and `latestOS` give most of it. Two optional properties give the rest, and both are read on a date, so set the source's `checked` to the day you read the page.

- `store` is `New` or `Refurbished`, and is left out when Apple's Australian store sold the device neither way. Quote the model's name from the buy page, such as `https://www.apple.com/au/shop/buy-iphone`, or from the refurbished page, such as `https://www.apple.com/au/shop/refurbished/mac`. Match the chip and size. When Apple stops selling a device, add its `discontinued` date and change or remove `store`. The app only trusts `Refurbished` for 90 days after `checked`.
- `serviceStatus` is `Vintage` or `Obsolete`, copied from Apple's lists at `https://support.apple.com/en-au/102772`, and is left out when the device is on neither. Quote the list entry exactly.

## Services

One file per subscription, `Assets/Data/Services/service-<name>.json`, following `Schemas/service.schema.json`. Values are Australian; a feature's `us` holds what differs in the United States, and a price has both currencies in `amounts`. Leave a currency out when the plan isn't sold there, and use `null` with a `note` when it's unknown. Every feature answers for every plan.

Prices come from Apple's own pages first (`apple.com/au` and `apple.com`, then Apple Support), with a quote that includes the amount. To refresh them, run `python3 Tools/check_service_prices.py`: it downloads each price's page afresh and lists quotes that have gone. Update the amount, quote and the source's `checked` date, then set `pricesChecked` once every price in the file has been checked. A page it can't read has to be checked by hand.

`icon`, on a service or a feature, is an asset name such as `Services/Apple Music`, saved as `Assets/Photos/Services/Apple Music.heic` or `.png`, with an optional `~dark` version. It's shown instead of `symbol`, and keeps its own shape and colours. `symbol` is optional, and Adon picks every one, so don't add any.

## Environments

Every visionOS Environment is in `Assets/Data/Environments/environments-visionos.json`, following `Schemas/environmentCollection.schema.json`. `kind` is `landscape` for a place, or `light` for the ones that only tint the room.

`preview` is its one picture, saved as `Assets/Photos/Environments/<name>.heic`. `credit` names whoever recorded the video a picture comes from, and is left out when the picture is Apple's own.

## Writing

- `whatChanged`: what someone would care about compared with its predecessor, each with a fitting SF Symbol. There's no set length: a small update may have one or two bullets, and a big one as many as it needs. Leave out minor things, such as a slightly newer Bluetooth version or a few grams. Put the most important first. Check the symbols exist with `swift Tools/check_symbols.swift`. Every bullet must be supported by the file's sources. With no predecessor, describe what's new.
- `"breakthrough": true` on a `whatChanged` bullet marks a landmark, which the app puts at the top with a bright gradient. Most devices have none. Use one, or two at most, for something people still remember the device for, such as the first iPad without a Home button or the first M1 Macs.
- `finishes`: Apple's exact colour names plus the frame and back materials. `appearance` is measured from the photo (see Finish appearance).
- `wikipedia`: one short paragraph copied exactly from the article's introduction, with the article link and a permanent `oldid` link. If the model has no article of its own, use its product line's.
- Use Australian spelling, except inside quotes.

The repo is public. Link to Apple's pages and 3D models, but copy device photos into the repo (see Images).

## Report

When you finish, list:

- what you added
- what's still unknown
- any conflicts between sources
- the values you're least sure about
- anything the schema couldn't describe

## Repair prices

`Assets/Data/Repairs/repair-prices.json` holds what Apple estimates it charges for each repair, in Australia and the US, with and without AppleCare+. Don't edit it by hand. Run `python3 Tools/import_repair_prices.py` to refresh it, which takes about 15 seconds, and again after adding a device Apple prices. It stops if it can't match a product or a repair, and says what to add.

A `null` amount means Apple only gives a price after inspecting the device. A currency is left out when Apple doesn't list the repair there. Apple prices desktop Macs by line, not model, so those prices go on every one that isn't vintage or obsolete.

## Translations

`Assets/Data/Translations/translation-fr.json` and `translation-it.json` hold the French and Italian for the catalogue text the app shows, keyed by the whole English string. When you add or reword shown text or a spec value, add its translations in the same change, or it appears in English. Wikipedia text and sources stay in English.
