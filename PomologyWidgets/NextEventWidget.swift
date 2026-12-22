import SwiftUI
import WidgetKit

// MARK: - Entry

struct ProductPhoto: Identifiable {
	let id: String
	let name: String
	let image: Image
}

struct NextEventEntry: TimelineEntry {
	let date: Date
	let moment: EventMoment?
	let art: Image?
	let photos: [ProductPhoto]
}

// MARK: - Provider

struct NextEventProvider: TimelineProvider {
	/// Days of midnights to schedule ahead. The timeline asks again after the last.
	private static let daysAhead = 14

	func placeholder(in _: Context) -> NextEventEntry {
		NextEventEntry(date: .now, moment: Self.sample, art: nil, photos: [])
	}

	func getSnapshot(in context: Context, completion: @escaping (NextEventEntry) -> Void) {
		Task { @MainActor in
			let entries = Self.entries(from: .now, count: 0)
			completion(entries.first ?? NextEventEntry(date: .now, moment: context.isPreview ? Self.sample : nil, art: nil, photos: []))
		}
	}

	func getTimeline(in _: Context, completion: @escaping (Timeline<NextEventEntry>) -> Void) {
		Task { @MainActor in
			let now = Date.now
			let entries = Self.entries(from: now, count: Self.daysAhead)
			let last = EventSchedule.midnights(after: now, count: Self.daysAhead).last ?? now.addingTimeInterval(86400)
			completion(Timeline(entries: entries, policy: .after(last)))
		}
	}

	/// One entry now and one at each midnight, so the countdown turns over on time and "Just announced" ends when it should.
	@MainActor
	private static func entries(from now: Date, count: Int) -> [NextEventEntry] {
		let files = WidgetData.files()
		let events = WidgetData.pastEvents(in: files).compactMap(EventSummary.init)
			+ WidgetData.confirmedEvents(in: files).compactMap(EventSummary.init)
			+ WidgetData.upcomingEvents(in: files).compactMap(EventSummary.init)
		var loaded: [String: (art: Image?, photos: [ProductPhoto])] = [:]
		let dates = [now] + EventSchedule.midnights(after: now, count: count)
		return dates.map { date in
			guard let moment = EventSchedule.moment(in: events, at: date) else {
				return NextEventEntry(date: date, moment: nil, art: nil, photos: [])
			}
			if loaded[moment.event.id] == nil { loaded[moment.event.id] = artwork(for: moment.event, files: files) }
			let artwork = loaded[moment.event.id]
			return NextEventEntry(date: date, moment: moment, art: artwork?.art, photos: artwork?.photos ?? [])
		}
	}

	@MainActor
	private static func artwork(for event: EventSummary, files: [URL]) -> (art: Image?, photos: [ProductPhoto]) {
		let art = event.inviteAsset.flatMap { WidgetImages.image(named: $0, maxPixels: 700) }
		var photos: [ProductPhoto] = []
		var candidates: [(product: EventSummary.Product, category: String, asset: String)] = []
		for product in event.products where candidates.count < 12 {
			guard let id = product.deviceID, let device = WidgetData.device(id, in: files),
			      let asset = device.images?.compactMap(\.asset).first
			else { continue }
			candidates.append((product, device.category, asset))
		}
		// One photo for each kind of product first, so an iPhone event doesn't show three iPhones.
		var categories: Set<String> = []
		let firstOfEach = candidates.filter { categories.insert($0.category).inserted }
		let rest = candidates.filter { candidate in !firstOfEach.contains { $0.asset == candidate.asset } }
		var used: Set<String> = []
		for candidate in firstOfEach + rest where photos.count < 3 {
			guard used.insert(candidate.asset).inserted,
			      let image = WidgetImages.image(named: candidate.asset, maxPixels: 260)
			else { continue }
			photos.append(ProductPhoto(id: candidate.asset, name: candidate.product.name, image: image))
		}
		return (art, photos)
	}

	/// What the gallery and placeholders show, which isn't real catalogue data.
	private static var sample: EventMoment? {
		EventDate("2027-09").map { date in
			EventMoment(
				event: EventSummary(placeholder: "September event", date: date),
				phase: .expected(date.expectedText(now: .now))
			)
		}
	}
}

// MARK: - Widget

struct NextEventWidget: Widget {
	static let kind = "NextEventWidget"

	var body: some WidgetConfiguration {
		StaticConfiguration(kind: Self.kind, provider: NextEventProvider()) { entry in
			NextEventView(entry: entry)
				.widgetURL(entry.moment.flatMap { URL(string: "pomology://event/\($0.event.id)") } ?? URL(string: "pomology://events"))
		}
		.configurationDisplayName("Next Event")
		.description("Counts down to Apple's next event, and shows what was just announced.")
		.contentMarginsDisabled()
		.supportedFamilies(Self.families)
	}

	private static var families: [WidgetFamily] {
		#if os(iOS)
			[.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline]
		#else
			[.systemSmall, .systemMedium, .systemLarge]
		#endif
	}
}
