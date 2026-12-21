import SwiftUI

/// Every iPhone, iPad and Mac with a Geekbench score, fastest first, one Geekbench version at a time.
struct BenchmarksView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var measure = ScoreKind.multi
	@State private var version = Version.six
	@State private var category: Category?
	@State private var search = ""

	/// The kinds of device that have scores.
	private enum Category: String, CaseIterable, Identifiable {
		case iphone, ipad, mac

		var id: Self { self }

		var title: String {
			switch self {
				case .iphone: "iPhone"
				case .ipad: "iPad"
				case .mac: "Mac"
			}
		}
	}

	/// Geekbench versions with scores in the catalogue. Scores can't be compared across versions, so the list shows one at a time.
	private enum Version: String, CaseIterable, Identifiable {
		case six, five, four, two

		var id: Self { self }

		var number: Int {
			switch self {
				case .six: 6
				case .five: 5
				case .four: 4
				case .two: 2
			}
		}

		var shortTitle: String { "GB \(number)" }

		var title: String { "Geekbench \(number)" }

		/// Geekbench 2 has one score, using every core.
		var hasSingleCore: Bool { self != .two }

		func key(for measure: ScoreKind) -> String {
			switch self {
				case .six:
					measure == .single ? "geekbenchSingleCore" : "geekbenchMultiCore"
				case .five:
					measure == .single ? "geekbench5SingleCore" : "geekbench5MultiCore"
				case .four:
					measure == .single ? "geekbench4SingleCore" : "geekbench4MultiCore"
				case .two:
					"geekbench2"
			}
		}

		var footer: String {
			switch self {
				case .six:
					"Geekbench 6, for each device's base configuration. Devices without a score aren't ranked, and the same chip can score differently in a thinner or fanless device."
				case .five, .four:
					"\(title), for iPhones that ran it. Most are EveryMac's averages, and the newest iPhones are medians of recent results. These scores can't be compared with other Geekbench versions."
				case .two:
					"Geekbench 2, using every core, for iPhones from the first iPhone to iPhone 7. Scores are EveryMac's averages and can't be compared with other Geekbench versions."
			}
		}
	}

	private struct Row: Identifiable {
		let device: Device
		let score: Double
		let rank: Int

		var id: String { device.id }
	}

	/// Devices ranked by the chosen measure. Devices that tie share a rank, and the rank doesn't change with the search.
	private var ranked: [Row] {
		let key = version.key(for: version.hasSingleCore ? measure : .multi)
		let scored = catalogue.devices
			.filter { device in
				if let category { return device.category == category.rawValue }
				return Category(rawValue: device.category) != nil
			}
			.compactMap { device in device.number(key).map { (device, $0) } }
			.sorted { ($0.1, $1.0.name) > ($1.1, $0.0.name) }
		var rows: [Row] = []
		for (index, pair) in scored.enumerated() {
			let rank = index > 0 && scored[index - 1].1 == pair.1 ? rows[index - 1].rank : index + 1
			rows.append(Row(device: pair.0, score: pair.1, rank: rank))
		}
		return rows
	}

	private func chipName(_ device: Device) -> String? {
		device.chipID.flatMap { catalogue.parts[$0]?.name }
	}

	private func matches(_ row: Row) -> Bool {
		let query = search.trimmingCharacters(in: .whitespaces)
		guard !query.isEmpty else { return true }
		return row.device.name.localizedStandardContains(query) || (chipName(row.device)?.localizedStandardContains(query) ?? false)
	}

	var body: some View {
		let all = ranked
		let rows = all.filter(matches)
		let kind = version.hasSingleCore ? measure : ScoreKind.multi
		let maximum: Double = switch version {
			case .six:
				kind == .single ? catalogue.performance.maxSingle : catalogue.performance.maxMulti
			default:
				all.map(\.score).max() ?? 0
		}
		List {
			Section {
				Picker("Geekbench Version", selection: $version) {
					ForEach(Version.allCases) { version in
						Text(version.shortTitle)
							.accessibilityLabel(version.title)
							.tag(version)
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
					ForEach(Category.allCases) { Text($0.title).tag(Category?.some($0)) }
				}
				.pickerStyle(.segmented)
				.labelsHidden()
			}
			.listRowBackground(Color.clear)
			.listRowSeparator(.hidden)

			Section {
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
				Text(rows.count == 1 ? "1 Device" : "\(rows.count) Devices")
			} footer: {
				Text(version.footer)
			}
		}
		.animation(.snappy, value: measure)
		.animation(.snappy, value: version)
		.animation(.snappy, value: category)
		.searchable(text: $search, prompt: Text("Name or chip"))
		.overlay {
			if rows.isEmpty, !search.isEmpty {
				ContentUnavailableView.search(text: search)
			}
		}
	}
}

private struct BenchmarkRow: View {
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
				GeometryReader { proxy in
					Capsule()
						.fill(.quaternary)
						.overlay(alignment: .leading) {
							Capsule()
								.fill((medal ?? kind.tint).gradient)
								.frame(width: max(6, proxy.size.width * (maximum > 0 ? min(score / maximum, 1) : 0)))
						}
				}
				.frame(height: 6)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
		.padding(.vertical, 4)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("\(rank). \(device.name), \(kind.title) \(score.scoreText)")
	}
}
