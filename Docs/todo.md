# To do

Things to add to Pomology later. Not urgent, not in any order.

## Planned

1. **Owning and bookmarking**
   - Let the user mark any device as owned or bookmarked.
   - Make the collection view work well with both: filters, counts, sorting, and a clear empty state.
   - Store the state locally first. Decide later whether it syncs.

2. **Chip benchmarks**
   - Add benchmark data for every chip (Apple silicon and A-series).
   - Add the benchmark values as properties in `Pomology/Data/properties.json`, not in Swift.
   - Leave unknown values as `null`, never `false` or a guess.

3. **Consistent images**
   - Make sure every device has its photo, added as an imageset (see Images in `Docs/collecting-data.md` for which catalogue).
   - Use the same angle, background and lighting for every device so the catalogue looks consistent.
   - Check for missing or mismatched images with a script, not by eye.

## Ideas

- **Saved compares**: add two or more devices to a compare, then save that compare to come back to later.
- **Per-compare field hiding**: in a saved compare, hide the specs you don't care about. The hiding applies only to that compare, not to the app as a whole.
- **Better settings**: a proper advanced-specs control instead of a plain toggle.
- **Release timeline**: a view that shows devices by release year, so you can see what came out when.
- **Widgets**: a small widget showing a random device or a device of the day.
- **Share cards** (definitely): turn a device or a comparison into a good-looking image to share.
- **Spec Finder** (utility): set limits such as under 200g, 120Hz and USB-C, and watch the list of devices shrink.
- **Case Swap** (utility): see which iPhones share the same body size. Camera bumps and buttons need checking too, so it says "same size", not "will fit".
- **Wallpapers** (definitely): the wallpapers that shipped with each device and system. Before building it, find a very reliable source with the original files at full quality for all of them.
- **Colour browser** (maybe): every finish Apple has used, grouped by shade, showing which devices came in it.
- **Accessibility pass**: VoiceOver labels on every spec row, and Dynamic Type checked across the app.
- **Localisation**: keep the UI in Australian English now, and set up string catalogues so other languages are easy later.
- **Price history**: track launch price and later price changes for each device.
- **Catalogue validation in CI**: run `Tools/check_catalogue.sh` and the data tests automatically on every push.

## Notes

- Specs are data. New specs are a new property in `properties.json`, not a Swift change.
- One interface across iPhone, iPad and Mac. Adapt to window width only.
