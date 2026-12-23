import SwiftUI

/// Every iPhone, iPad and Mac with a Geekbench score, fastest first, one Geekbench version at a time.
struct BenchmarksView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var measure = ScoreKind.multi
	@State private var version = Version.six
	@State private var category: Category?
	@State private var search = ""
	@State private var ranked: [Row] = []

	/// The kinds of device that have scores.
	private enum Category: String, CaseIterable, Identifiable {
		case iphone, ipad, mac

		var id: Self { self }

		var title: String {
			switch self {
				case .iphone: String(localized: "iPhone")
				case .ipad: String(localized: "iPad")
				case .mac: String(localized: "Mac")
			}
		}
	}

	/// Geekbench versions with scores in the catalogue. Scores can't be compared across versions, so the list shows one at a time.
	private enum Version: String, CaseIterable, Identifiable {
		case seven, six, five, four, three, two

		var id: Self { self }

		var number: Int {
			switch self {
				case .seven: 7
				case .six: 6
				case .five: 5
				case .four: 4
				case .three: 3
				case .two: 2
			}
		}

		var shortTitle: String { "GB \(number)" }

		var title: String { "Geekbench \(number)" }

		/// Geekbench 2 has one score, using every core.
		var hasSingleCore: Bool { self != .two }

		func key(for measure: ScoreKind) -> String {
			switch self {
				case .seven:
					measure == .single ? "geekbench7SingleCore" : "geekbench7MultiCore"
				case .six:
					measure == .single ? "geekbenchSingleCore" : "geekbenchMultiCore"
				case .five:
					measure == .single ? "geekbench5SingleCore" : "geekbench5MultiCore"
				case .four:
					measure == .single ? "geekbench4SingleCore" : "geekbench4MultiCore"
				case .three:
					measure == .single ? "geekbench3SingleCore" : "geekbench3MultiCore"
				case .two:
					"geekbench2"
			}
		}

		var footer: String {
			switch self {
				case .seven:
					"Geekbench 7, from Geekbench's own benchmark charts, for each device's base configuration. Devices with too few results aren't ranked. These scores can't be compared with other Geekbench versions."
				case .six:
					"Geekbench 6, for each device's base configuration. Most are EveryMac's averages. Devices without a score aren't ranked, and the same chip can score differently in a thinner or fanless device."
				case .five, .four:
					"\(title), for devices that ran it. Most are EveryMac's averages, and the newest iPhones are medians of recent results. These scores can't be compared with other Geekbench versions."
				case .three:
					"Geekbench 3, 64-bit, for devices that ran it. Scores are EveryMac's averages and can't be compared with other Geekbench versions."
				case .two:
					"Geekbench 2, 32-bit, using every core, for the oldest iPhones, iPads and Intel Macs. Scores are EveryMac's averages and can't be compared with other Geekbench versions."
			}
		}
	}

	private struct Row: Identifiable {
		let device: Device
		let score: Double
		let rank: Int

		var id: String { device.id }
	}

	private struct RankKey: Equatable {
		let measure: ScoreKind
		let version: Version
		let category: Category?
		let deviceCount: Int
	}

	private var rankKey: RankKey {
		RankKey(measure: measure, version: version, category: category, deviceCount: catalogue.devices.count)
	}

	/// Devices ranked by the chosen measure. Devices that tie share a rank, and the rank doesn't change with the search.
	private func computeRanked() -> [Row] {
		let key = version.key(for: kind)
		let scored = catalogue.devices
			.filter { device in
				if let category { return device.category == category.rawValue }
				return Category(rawValue: device.category) != nil
			}
			.compactMap { device in device.number(key).map { (device, $0) } }
			.sorted { ($0.1, $1.0.name) > ($1.1, $0.0.name) }
		var rows: [Row] = []
		rows.reserveCapacity(scored.count)
		for (index, pair) in scored.enumerated() {
			let rank = index > 0 && scored[index - 1].1 == pair.1 ? rows[index - 1].rank : index + 1
			rows.append(Row(device: pair.0, score: pair.1, rank: rank))
		}
		return rows
	}

	/// The measure in use. Geekbench 2 only has an all-core score.
	private var kind: ScoreKind {
		version.hasSingleCore ? measure : .multi
	}

	private func chipName(_ device: Device) -> String? {
		device.chipID.flatMap { catalogue.parts[$0]?.name }
	}

	private var filteredRows: [Row] {
		FuzzyTextSearch.filter(ranked, query: search) { row in
			[row.device.name, chipName(row.device) ?? "", row.device.year.map(String.init) ?? ""]
		}
	}

	var body: some View {
		let rows = filteredRows
		let maximum: Double = switch version {
			case .six:
				kind == .single ? catalogue.performance.maxSingle : catalogue.performance.maxMulti
			default:
				ranked.map(\.score).max() ?? 0
		}
		List {
			controlsSection
			resultsSection(rows: rows, maximum: maximum)
		}
		.animation(.snappy, value: measure)
		.animation(.snappy, value: version)
		.animation(.snappy, value: category)
		.searchable(text: $search, prompt: Text("Name or chip"))
		.task(id: rankKey) {
			ranked = computeRanked()
		}
		.overlay {
			if rows.isEmpty, !search.isEmpty {
				ContentUnavailableView.search(text: search)
			}
		}
	}

	private var controlsSection: some View {
		Section {
			Picker("Geekbench Version", selection: $version) {
				ForEach(Version.allCases) { item in
					Text(item.shortTitle)
						.accessibilityLabel(item.title)
						.tag(item)
				}
			}
			.pickerStyle(.segmented)
			.labelsHidden()
			.accessibilityIdentifier("benchmarks.version")

			Picker("Measure", selection: $measure) {
				Text("Multi-Core").tag(ScoreKind.multi)
				Text("Single-Core").tag(ScoreKind.single)
			}
			.pickerStyle(.segmented)
			.labelsHidden()
			.disabled(!version.hasSingleCore)
			.accessibilityHint(version.hasSingleCore ? "" : "Geekbench 2 has one score, using every core.")

			Picker("Devices", selection: $category) {
				Text("All").tag(Category?.none)
				ForEach(Category.allCases) { item in
					Text(item.title).tag(Category?.some(item))
				}
			}
			.pickerStyle(.segmented)
			.labelsHidden()
		}
		.listRowBackground(Color.clear)
		.listRowSeparator(.hidden)
	}

	private func resultsSection(rows: [Row], maximum: Double) -> some View {
		let headerText = rows.count == 1 ? "1 Device" : "\(rows.count) Devices"
		return Section {
			ForEach(rows) { row in
				RouteLink(route: .device(row.device.id)) {
					BenchmarkRow(
						device: row.device,
						chip: chipName(row.device),
						rank: row.rank,
						score: row.score,
						maximum: maximum,
						kind: kind
					)
				}
			}
		} header: {
			Text(headerText)
		} footer: {
			Text(version.footer)
		}
	}
}

private struct BenchmarkRow: View {
	@Environment(\.replacesDetail) private var replacesDetail
	let device: Device
	let chip: String?
	let rank: Int
	let score: Double
	let maximum: Double
	let kind: ScoreKind

	/// Gold, silver and bronze for the podium. Everyone else gets a plain number.
	private var medal: Color? {
		switch rank {
			case 1: Color(red: 0.95, green: 0.74, blue: 0.16)
			case 2: Color(red: 0.62, green: 0.65, blue: 0.70)
			case 3: Color(red: 0.80, green: 0.50, blue: 0.25)
			default: nil
		}
	}

	private var subtitle: String {
		[chip, device.year.map { String($0) }].compactMap(\.self).joined(separator: " · ")
	}

	private var fraction: Double {
		maximum > 0 ? min(score / maximum, 1) : 0
	}

	var body: some View {
		HStack(spacing: 12) {
			ZStack {
				if let medal {
					Circle().fill(medal.gradient)
					Text("\(rank)").foregroundStyle(.white)
				} else {
					Text("\(rank)").foregroundStyle(.secondary)
				}
			}
			.font(.footnote.weight(.bold))
			.monospacedDigit()
			.frame(width: 28, height: 28)
			DeviceArt(device: device)
				.padding(2)
				.frame(width: 48, height: 48)
			VStack(alignment: .leading, spacing: 5) {
				HStack(alignment: .firstTextBaseline) {
					Text(device.name)
						.font(.headline)
						.lineLimit(2)
					Spacer(minLength: 8)
					Text(score.scoreText)
						.font(.headline.monospacedDigit())
						.contentTransition(.numericText())
				}
				if !subtitle.isEmpty {
					Text(subtitle)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				Capsule()
					.fill(.quaternary)
					.overlay {
						BarFillShape(fraction: fraction, minimumWidth: 6)
							.fill((medal ?? kind.tint).gradient)
					}
					.frame(height: 6)
			}
			if replacesDetail {
				Image(systemName: "chevron.right")
					.font(.footnote.weight(.semibold))
					.foregroundStyle(.tertiary)
					.accessibilityHidden(true)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
		.padding(.vertical, 4)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("\(rank). \(device.name), \(kind.title) \(score.scoreText)")
	}
}
