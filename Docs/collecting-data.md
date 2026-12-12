# Collecting data

Pomology is a native app for iPhone, iPad and Mac that catalogues Apple hardware. People filter, sort and compare devices with this data, so **a wrong value is much worse than a missing one**.

Scope: iPhones released in 2022 or later.

## Where things are

- `Pomology/Data/properties.json` lists every property, with its type, unit and allowed options. Read it first.
- `Pomology/Data/Devices/iphone-17-pro.json` is a finished example. Copy its structure.
- `Pomology/Data/Parts/` holds chips, modems, wireless chips, Ultra Wideband chips, thermal systems and accessories. Devices link to these by ID.
- `Schemas/` holds the JSON Schemas.

Check your work with `cd Tools && bun install && bun run validate`. It has to finish with 0 errors. It can't tell whether a value is true, only whether it makes sense.

Then run `python3 Tools/check_quotes.py <id>` for each file you made. It checks that every quote really appears on the page it cites. Fix anything it can't find. If it can't read a page, check that quote by hand and say so in your report. Use one evidence entry per quote, rather than joining phrases together.

Only change files in `Pomology/Data/Devices` and `Pomology/Data/Parts`. If the schema can't describe something real, don't force the value in and don't change the schema. Say so in your report.

## Values

- Every known value needs evidence: a source from the file's `sources` list and the short, exact text that supports it. Don't reword quotes.
- Unknown is `null` with a short `note` saying why. Never fill a gap from memory, or because a similar model has it.
- `false` means a source shows the device doesn't have the feature. There's one shortcut: if a yes/no feature has its own row on Apple's compare page and this device's cell is blank, use `false` and quote it as `(blank) LiDAR Scanner`. A blank cell for anything other than a yes/no feature is unknown.
- For links, `"none"` means a source shows the device doesn't have that part. Otherwise use `null`.
- Each model gets its own file. Pro and Pro Max are separate, even where Apple describes them on one page.
- Use Australian models, prices and dates. If something differs by region, say so in `note`.
- `1TB` is `1024` GB. "USB 2" is `0.48` Gbps and "USB 3 (up to 10 Gbps)" is `10`.
- If the same chip ships with different GPU core counts, give it `variants` and name the right one in the device's `chip` value. Otherwise put `gpuCores` in the chip's own `specs`.
- For a part Apple introduced after this phone, `"none"` can cite the announcement that introduced the part. Apple's N1 wireless chip arrived in September 2025, for example. `thermal` stays unknown unless a source describes the system.
- `launchOS` is the version Apple says it shipped with. `latestOS` is the major version only.
- Accessories are things that work with the phone, such as Apple Pencil. Leave out cases and chargers.
- Links only go one way, from device to part. The app works out the reverse.
- `announced` is the date in Australia, which is usually a day after the US event. Some Australian releases keep the US date by mistake.
- Apple's spec pages sometimes list the model numbers of two phones together. Use `https://support.apple.com/en-au/108044` to get the right one.
- If Apple's compare page and tech specs page disagree, use the compare page, because it covers every iPhone in one table. Say what the other page says in `note`.
- `predecessor` is the previous phone in the same line. Leave it out if there isn't a real one.

## Sources

Use Apple first:

1. `python3 Tools/compare_column.py "iPhone 14"` prints that phone's whole column from Apple's compare page. Cite it as `https://www.apple.com/au/iphone/compare/`.
2. The phone's tech specs page on `support.apple.com/en-au`. Fetch slowly, because that site blocks rapid requests.
3. Apple Newsroom (`apple.com/au/newsroom`) for dates, the starting price and what changed.

Other useful Apple pages:

- Battery capacity: search for the phone's EU product information sheet on `regulatoryinfo.apple.com`. The iPhone Duo's is cited in `iphone-duo.json`. Older phones may not have one.
- Model numbers: `https://support.apple.com/en-au/108044`
- Latest iOS: `https://support.apple.com/en-au/guide/iphone/iphe3fa5df43/ios`

Apple doesn't publish memory, model identifiers or most modem names. Those, and any battery capacity without an Apple sheet, need **two independent sources that agree**. Sites that copy each other count as one. Regulatory filings and real teardowns are the strongest. If you can't find two, leave the value unknown. If sources disagree, leave it unknown and report the conflict. Don't spend long on these.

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
