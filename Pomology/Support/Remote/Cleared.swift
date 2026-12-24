import Foundation

/// What Pomology has the right to show, from `Special/Cleared.json`. Anything not listed there is hidden:
/// photos give way to symbols, and pages that are only pictures aren't offered.
/// The data comes from `main`, which still publishes everything, so hiding it is up to the app.
/// `Docs/withheld-content.md` says how to bring each thing back.
nonisolated enum Cleared {
	/// A page or shelf that's only pictures.
	enum Section: String, Decodable, Sendable {
		case wallpapers, environments
	}

	private struct Entry: Decodable {
		/// A photo, or a folder of them, by asset name, such as `Devices/iPhone/iPhone 17 Pro`.
		let path: String
		/// Who made it and why we can use it. An entry without one makes the whole list unreadable, so nothing is shown.
		let rights: String
	}

	private struct SectionEntry: Decodable {
		let section: Section
		let rights: String
	}

	private struct BandChartEntry: Decodable {
		let rights: String
	}

	private struct List: Decodable {
		var photos: [Entry] = []
		var models: [Entry] = []
		var sections: [SectionEntry] = []
		var bandChart: BandChartEntry?
	}

	/// Nothing is cleared when the file can't be read, so a mistake in it hides pictures rather than showing them.
	private static let list: List = {
		// A widget is inside the app that has the file.
		var bundle = Bundle.main.bundleURL
		while bundle.pathExtension != "app", bundle.path != "/" {
			bundle.deleteLastPathComponent()
		}
		guard let url = Bundle(url: bundle)?.url(forResource: "Cleared", withExtension: "json") ?? Bundle.main.url(forResource: "Cleared", withExtension: "json"),
		      let data = try? Data(contentsOf: url)
		else { return List() }
		return (try? JSONDecoder().decode(List.self, from: data)) ?? List()
	}()

	static func photo(_ asset: String) -> Bool { covers(list.photos, asset) }
	static func model(_ asset: String) -> Bool { covers(list.models, asset) }
	static func section(_ section: Section) -> Bool { list.sections.contains { $0.section == section } }
	/// The Bandbreite chart: its band families, colours, descriptions and photos.
	static var bandChart: Bool { list.bandChart != nil }
	static var anyPhotos: Bool { !list.photos.isEmpty }
	static var anyModels: Bool { !list.models.isEmpty }

	/// Whether a collection is worth offering in Downloads.
	static func collection(_ id: String) -> Bool {
		if id == "models" { return anyModels }
		if id.hasPrefix("wallpapers") { return section(.wallpapers) }
		return true
	}

	private static func covers(_ entries: [Entry], _ asset: String) -> Bool {
		entries.contains { asset == $0.path || asset.hasPrefix($0.path + "/") }
	}
}
