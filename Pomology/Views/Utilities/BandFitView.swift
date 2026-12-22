import SwiftUI

/// Pick a case size, or an Apple Watch, and see the band families Apple sells for it.
struct BandFitView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.replacesDetail) private var replacesDetail
	@State private var watch: Device?
	@State private var size: Int?

	private var watches: [Device] { catalogue.devices(in: .watch) }

	private var sizes: [Int] {
		Set(watches.compactMap { $0.number("caseSize").map { Int($0) } }).sorted()
	}

	/// Band families for the size, grouped by who makes them.
	private var fitting: [(maker: BandMaker, bands: [Part])] {
		guard let size else { return [] }
		let bands = catalogue.parts(.band).filter { $0.specs["bandCaseSizes"]?.value.numbers.contains(Double(size)) == true }
		return BandMaker.allCases.compactMap { maker in
			let group = bands.filter { ($0.chart?.maker ?? .apple) == maker }
			return group.isEmpty ? nil : (maker, group)
		}
	}

	var body: some View {
		Form {
			Section {
				DevicePickerRow(title: "Apple Watch", device: $watch, devices: watches)
					.onChange(of: watch) { _, new in
						if let value = new?.number("caseSize") { size = Int(value) }
					}
				Picker("Case size", selection: $size) {
					Text("Choose").tag(Int?.none)
					ForEach(sizes, id: \.self) { Text("\($0) mm").tag(Int?.some($0)) }
				}
			} footer: {
				Text("Sizes are the case sizes Apple sells each band for.")
			}

			if size == nil {
				Section {
					UtilityPrompt(title: "Choose a Case Size", symbol: "applewatch", message: "Pick a watch or a size to see the bands for it.")
				}
			} else if fitting.isEmpty {
				Section {
					UtilityPrompt(title: "No Bands Listed", symbol: "applewatch", message: "The catalogue has no band for that case size.")
				}
			} else {
				ForEach(fitting, id: \.maker) { group in
					Section(group.maker.title) {
						ForEach(group.bands) { band in
							RouteLink(route: .part(band.id)) {
								CatalogueRow(title: band.name, detail: band.specs["bandCaseSizes"].map { sizeText($0.value.numbers.map { Int($0) }) }, showsChevron: replacesDetail) { _ in
									PartArt(part: band)
								}
							}
						}
					}
				}
			}
		}
		.formStyle(.grouped)
	}
}
