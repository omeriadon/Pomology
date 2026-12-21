import SwiftUI

/// Every iPhone, iPad and Mac with a Geekbench 6 score, fastest first.
struct BenchmarksView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var measure = ScoreKind.multi
	@State private var category: Category?
	@State private var search = ""
	@State private var ranked: [Row] = []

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

	private struct Row: Identifiable {
		let device: Device
		let score: Double
		let rank: Int

		var id: String { device.id }
	}

	private struct RankKey: Equatable {
		let measure: ScoreKind
		let category: Category?
		let deviceCount: Int
	}

	private var rankKey: RankKey {
		RankKey(measure: measure, category: category, deviceCount: catalogue.devices.count)
	}

	/// Devices ranked by the chosen measure. Devices that tie share a rank, and the rank doesn't change with the search.
	private func computeRanked() -> [Row] {
		let key = measure == .single ? "geekbenchSingleCore" : "geekbenchMultiCore"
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
		let maximum = measure == .single ? catalogue.performance.maxSingle : catalogue.performance.maxMulti
		List {
			controlsSection
			resultsSection(rows: rows, maximum: maximum)
		}
		.animation(.snappy, value: measure)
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
			Picker("Measure", selection: $measure) {
				Text("Multi-Core").tag(ScoreKind.multi)
				Text("Single-Core").tag(ScoreKind.single)
			}
			.pickerStyle(.segmented)
			.labelsHidden()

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
						kind: measure
					)
				}
			}
		} header: {
			Text(headerText)
		} footer: {
			Text("Geekbench 6, for each device's base configuration. Devices without a score aren't ranked, and the same chip can score differently in a thinner or fanless device.")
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
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
		.padding(.vertical, 4)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("\(rank). \(device.name), \(kind.title) \(score.scoreText)")
	}
}
