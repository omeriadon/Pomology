import SwiftUI

/// Every iPhone, iPad and Mac with a Geekbench 6 score, fastest first.
struct BenchmarksView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var measure = ScoreKind.multi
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

	private struct Row: Identifiable {
		let device: Device
		let score: Double
		let rank: Int

		var id: String { device.id }
	}

	/// Devices ranked by the chosen measure. Devices that tie share a rank, and the rank doesn't change with the search.
	private var ranked: [Row] {
		let key = measure == .single ? "geekbenchSingleCore" : "geekbenchMultiCore"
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
		let maximum = measure == .single ? catalogue.performance.maxSingle : catalogue.performance.maxMulti
		List {
			Section {
				Picker("Measure", selection: $measure) {
					Text("Multi-Core").tag(ScoreKind.multi)
					Text("Single-Core").tag(ScoreKind.single)
				}
				.pickerStyle(.segmented)
				.labelsHidden()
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
							kind: measure
						)
					}
				}
			} header: {
				Text(rows.count == 1 ? "1 Device" : "\(rows.count) Devices")
			} footer: {
				Text("Geekbench 6, for each device's base configuration. Devices without a score aren't ranked, and the same chip can score differently in a thinner or fanless device.")
			}
		}
		.animation(.snappy, value: measure)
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
