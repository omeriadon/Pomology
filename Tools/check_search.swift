import Foundation

/// Minimal stubs for app-only symbols referenced by `Catalogue.swift` and `GlobalSearch.swift`.
final nonisolated class LiveCatalogue: @unchecked Sendable {
	static let shared = LiveCatalogue()
	var catalogue: Catalogue!
}

nonisolated enum CatalogueDates {
	static func title(_ text: String) -> String {
		BetaDate.text(text)
	}
}

extension UpcomingEvent {
	var expected: Expected? { nil }
	struct Expected {
		let last: MonthIndex
	}

	struct MonthIndex {
		let index: Int
	}
}

@main
struct SearchChecker {
	static func main() async {
		let verbose = CommandLine.arguments.contains("--verbose") || CommandLine.arguments.contains("-v")
		let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
			.appendingPathComponent("Assets/Data")
		let files = collectJSONFiles(in: root)
		let catalogue = Catalogue(files: files)
		LiveCatalogue.shared.catalogue = catalogue

		print("Loaded catalogue: \(catalogue.devices.count) devices, \(catalogue.parts.count) parts, \(catalogue.systems.count) systems, \(catalogue.events.count + catalogue.confirmedEvents.count + catalogue.upcomingEvents.count) events, \(catalogue.betaTimelines.count) betas, \(catalogue.glossary.flatMap(\.terms).count) terms\n")

		var passed = 0
		var failed = 0

		func run(_ query: String) async -> SearchResults {
			var latest = SearchResults()
			for await snapshot in GlobalSearch.stream(query: query, in: catalogue, limit: 20) {
				latest = snapshot
			}
			return latest
		}

		func expect(_ name: String, _ condition: Bool, detail: @autoclosure () -> String = "") {
			if condition {
				passed += 1
				if verbose { print("  PASS  \(name)") }
			} else {
				failed += 1
				let extra = detail()
				print("  FAIL  \(name)\(extra.isEmpty ? "" : " — \(extra)")")
			}
		}

		func dump(_ query: String, _ results: SearchResults) {
			guard verbose else { return }
			print("--- Query: \"\(query)\" (sections: \(results.sectionOrder.map(\.rawValue).joined(separator: ", "))) ---")
			if results.showsTopResults {
				print("  Top Results: \(results.topResults.map { "\($0.item.debugLabel) (\(String(format: "%.2f", $0.score)))" }.joined(separator: ", "))")
			}
			if !results.devices.isEmpty { print("  Devices (\(results.devices.count)): \(results.devices.prefix(6).map(\.name).joined(separator: ", "))") }
			if !results.parts.isEmpty { print("  Parts (\(results.parts.count)): \(results.parts.prefix(6).map(\.name).joined(separator: ", "))") }
			if !results.systems.isEmpty { print("  Systems (\(results.systems.count)): \(results.systems.prefix(6).map(\.title).joined(separator: ", "))") }
			if !results.events.isEmpty { print("  Events (\(results.events.count)): \(results.events.prefix(6).map(\.title).joined(separator: ", "))") }
			if !results.betas.isEmpty { print("  Betas (\(results.betas.count)): \(results.betas.prefix(6).map(\.title).joined(separator: ", "))") }
			if !results.terms.isEmpty { print("  Glossary (\(results.terms.count)): \(results.terms.prefix(6).map(\.term).joined(separator: ", "))") }
		}

		// MARK: 1. "neo" — precision for short product name

		do {
			let r = await run("neo")
			dump("neo", r)
			expect("neo: matches MacBook Neo", r.devices.contains { $0.name.localizedStandardContains("Neo") }, detail: "devices=\(r.devices.map(\.name))")
			expect("neo: MacBook Neo is #1 device", r.devices.first?.name.localizedStandardContains("Neo") == true, detail: "first=\(r.devices.first?.name ?? "nil")")
			expect("neo: does NOT match old MacBook Pro / Air", !r.devices.contains { $0.name.localizedStandardContains("MacBook Pro") || $0.name.localizedStandardContains("MacBook Air") }, detail: "devices=\(r.devices.map(\.name))")
			expect("neo: does NOT match Single Tour band", !r.parts.contains { $0.name.localizedStandardContains("Single Tour") }, detail: "parts=\(r.parts.map(\.name))")
			expect("neo: does NOT match IMEI glossary", !r.terms.contains { $0.term == "IMEI" }, detail: "terms=\(r.terms.map(\.term))")
			expect("neo: total noise stays small (<= 8 total)", r.totalCount <= 8, detail: "total=\(r.totalCount)")
			expect("neo: Devices section comes first", r.sectionOrder.first == .devices, detail: "order=\(r.sectionOrder)")
		}

		// MARK: 2. "18 pro max" — numeric + modifier coherence

		do {
			let r = await run("18 pro max")
			dump("18 pro max", r)
			expect("18 pro max: top device is iPhone 18 Pro Max", r.devices.first?.name == "iPhone 18 Pro Max", detail: "devices=\(r.devices.prefix(5).map(\.name))")
			expect("18 pro max: does NOT match iPhone 11/16/17 Pro Max", !r.devices.contains { ["iPhone 11 Pro Max", "iPhone 16 Pro Max", "iPhone 17 Pro Max"].contains($0.name) }, detail: "devices=\(r.devices.map(\.name))")
			expect("18 pro max: does NOT match any MacBook Pro", !r.devices.contains { $0.name.localizedStandardContains("MacBook Pro") }, detail: "devices=\(r.devices.map(\.name))")
			expect("18 pro max: does NOT match iOS 26.4 beta", !r.betas.contains { $0.title == "iOS 26.4" }, detail: "betas=\(r.betas.map(\.title))")
		}

		// MARK: 3. "promax" — compound word without space

		do {
			let r = await run("promax")
			dump("promax", r)
			let allProMax = catalogue.devices.filter { $0.name.localizedStandardContains("Pro Max") }
			let matchedProMax = r.devices.filter { $0.name.localizedStandardContains("Pro Max") }
			expect("promax: returns Pro Max iPhones (at least min(limit, count))", matchedProMax.count >= min(allProMax.count, 10), detail: "matched \(matchedProMax.count) of \(allProMax.count): \(r.devices.prefix(6).map(\.name))")
			expect("promax: top device is a Pro Max", r.devices.first?.name.localizedStandardContains("Pro Max") == true, detail: "first=\(r.devices.first?.name ?? "nil")")
			expect("promax: Devices section comes first", r.sectionOrder.first == .devices, detail: "order=\(r.sectionOrder)")
		}

		// MARK: 4. "max" — chips should rank ahead of MacBook Pros

		do {
			let r = await run("max")
			dump("max", r)
			expect("max: returns Max chips", r.parts.contains { $0.name.localizedStandardContains("Max") && $0.type == .chip }, detail: "parts=\(r.parts.prefix(6).map(\.name))")
			expect("max: Chips/Parts section ranks before Devices", {
				guard let partsIdx = r.sectionOrder.firstIndex(of: .parts),
				      let devicesIdx = r.sectionOrder.firstIndex(of: .devices)
				else { return false }
				return partsIdx < devicesIdx
			}(), detail: "order=\(r.sectionOrder)")
		}

		// MARK: 5. "wwdc" & "wwdc26" & "wwdc 26" — events with taglines & compound numbers

		do {
			let r = await run("wwdc")
			dump("wwdc", r)
			expect("wwdc: matches multiple WWDC events (>= 5)", r.events.count >= 5, detail: "events=\(r.events.map(\.title))")
			expect("wwdc: Events section ranks first", r.sectionOrder.first == .events, detail: "order=\(r.sectionOrder)")
		}
		do {
			let r = await run("wwdc26")
			dump("wwdc26", r)
			expect("wwdc26: matches WWDC26 event (event-2026-06-09)", r.events.contains { $0.id == "event-2026-06-09" }, detail: "events=\(r.events.map { "\($0.id):\($0.title)" })")
			expect("wwdc26: Events section ranks first", r.sectionOrder.first == .events, detail: "order=\(r.sectionOrder)")
		}
		do {
			let r = await run("wwdc 26")
			dump("wwdc 26", r)
			expect("wwdc 26: also matches WWDC26 event", r.events.contains { $0.id == "event-2026-06-09" }, detail: "events=\(r.events.map { "\($0.id):\($0.title)" })")
		}

		// MARK: 6. "A17" vs "A16" — numeric exactness + smart chip-to-device relation

		do {
			let r = await run("A17")
			dump("A17", r)
			expect("A17: matches A17 Pro chip", r.parts.contains { $0.name.localizedStandardContains("A17") }, detail: "parts=\(r.parts.map(\.name))")
			expect("A17: does NOT match A16 chip", !r.parts.contains { $0.name.localizedStandardContains("A16") }, detail: "parts=\(r.parts.map(\.name))")
			expect("A17: surfaces iPhone 15 Pro (uses A17 Pro)", r.devices.contains { $0.name == "iPhone 15 Pro" }, detail: "devices=\(r.devices.map(\.name))")
			expect("A17: does NOT surface iPhone 14 Pro (uses A16)", !r.devices.contains { $0.name == "iPhone 14 Pro" }, detail: "devices=\(r.devices.map(\.name))")
		}

		// MARK: 7. "M4" vs "M3" — chip exactness

		do {
			let r = await run("M4")
			dump("M4", r)
			expect("M4: matches M4 family chips", r.parts.contains { $0.name == "M4" }, detail: "parts=\(r.parts.prefix(6).map(\.name))")
			expect("M4: does NOT match M3 chip", !r.parts.contains { $0.name == "M3" }, detail: "parts=\(r.parts.map(\.name))")
			expect("M4: does NOT match M2 chip", !r.parts.contains { $0.name == "M2" }, detail: "parts=\(r.parts.map(\.name))")
		}

		// MARK: 8. Typo tolerance on real words (4+ chars)

		do {
			let r = await run("titnaium")
			dump("titnaium", r)
			expect("titnaium (typo): matches Titanium devices", r.devices.contains { $0.finishes.contains { $0.name.localizedStandardContains("Titanium") } }, detail: "devices=\(r.devices.prefix(5).map(\.name))")
		}
		do {
			let r = await run("seqoia")
			dump("seqoia", r)
			expect("seqoia (typo): matches macOS Sequoia", r.systems.contains { $0.title.localizedStandardContains("Sequoia") }, detail: "systems=\(r.systems.map(\.title))")
			expect("seqoia (typo): Software section ranks first", r.sectionOrder.first == .systems, detail: "order=\(r.sectionOrder)")
		}
		do {
			let r = await run("promoton")
			dump("promoton", r)
			expect("promoton (typo): matches ProMotion glossary term", r.terms.contains { $0.term == "ProMotion" }, detail: "terms=\(r.terms.map(\.term))")
		}
		do {
			let r = await run("airpdos")
			dump("airpdos", r)
			expect("airpdos (typo): matches AirPods devices", r.devices.contains { $0.name.localizedStandardContains("AirPods") }, detail: "devices=\(r.devices.prefix(5).map(\.name))")
		}

		// MARK: 9. Multi-word cross-field queries

		do {
			let r = await run("iphone titanium")
			dump("iphone titanium", r)
			expect("iphone titanium: matches iPhone 15/16 Pro", r.devices.contains { $0.name.localizedStandardContains("iPhone 15 Pro") || $0.name.localizedStandardContains("iPhone 16 Pro") }, detail: "devices=\(r.devices.prefix(6).map(\.name))")
			expect("iphone titanium: top 6 devices are all iPhones", r.devices.prefix(6).allSatisfy { $0.category == "iphone" }, detail: "devices=\(r.devices.prefix(6).map(\.name))")
		}
		do {
			let r = await run("ipad m4")
			dump("ipad m4", r)
			expect("ipad m4: matches iPad Pro M4", r.devices.contains { $0.category == "ipad" }, detail: "devices=\(r.devices.prefix(6).map(\.name))")
			expect("ipad m4: does NOT match Mac", !r.devices.contains { $0.category == "mac" }, detail: "devices=\(r.devices.map(\.name))")
		}

		// MARK: 10. Operating systems & betas & section ordering

		do {
			let r = await run("ios 18")
			dump("ios 18", r)
			expect("ios 18: matches iOS 18 system", r.systems.contains { $0.title == "iOS 18" }, detail: "systems=\(r.systems.map(\.title))")
			expect("ios 18: Software section ranks first", r.sectionOrder.first == .systems, detail: "order=\(r.sectionOrder)")
		}
		do {
			let r = await run("ios 18 beta")
			dump("ios 18 beta", r)
			expect("ios 18 beta: matches iOS 18 betas", !r.betas.isEmpty, detail: "betas=\(r.betas.map(\.title))")
			expect("ios 18 beta: Beta Timelines section ranks first", r.sectionOrder.first == .betas, detail: "order=\(r.sectionOrder)")
		}
		do {
			let r = await run("air pods")
			dump("air pods", r)
			expect("air pods (spaced): matches AirPods devices", r.devices.contains { $0.name.localizedStandardContains("AirPods") }, detail: "devices=\(r.devices.prefix(5).map(\.name))")
		}
		do {
			let r = await run("dynamic island")
			dump("dynamic island", r)
			expect("dynamic island: matches Dynamic Island glossary term", r.terms.contains { $0.term == "Dynamic Island" }, detail: "terms=\(r.terms.map(\.term))")
			expect("dynamic island: Glossary ranks first or top 2", r.sectionOrder.prefix(2).contains(.terms), detail: "order=\(r.sectionOrder)")
		}

		// MARK: 11. Model number & identifier lookups

		do {
			let r = await run("A3287")
			dump("A3287", r)
			expect("A3287: matches iPhone 16 by model number", r.devices.contains { $0.name == "iPhone 16" }, detail: "devices=\(r.devices.map(\.name))")
		}

		// MARK: 12. Top Results threshold rule (3+ sections & 15+ total)

		do {
			let r = await run("pro")
			dump("pro", r)
			expect("pro: triggers Top Results (>= 3 sections & >= 15 total)", r.showsTopResults, detail: "sections=\(r.populatedSectionCount) total=\(r.totalCount)")
			expect("pro: top results are NOT removed from their typed sections", r.topResults.allSatisfy { hit in
				switch hit.item {
					case let .device(d): r.devices.contains(d)
					case let .part(p): r.parts.contains(p)
					case let .system(s): r.systems.contains(s)
					case let .event(e): r.events.contains(e)
					case let .beta(b): r.betas.contains(b)
					case let .term(t): r.terms.contains(t)
				}
			})
		}

		// MARK: 13. Compound word without space ("macbookair", "applewatch", "visionpro")

		do {
			let r = await run("macbookair")
			dump("macbookair", r)
			expect("macbookair: matches MacBook Air devices", r.devices.contains { $0.name.localizedStandardContains("MacBook Air") }, detail: "devices=\(r.devices.prefix(5).map(\.name))")
		}
		do {
			let r = await run("visionpro")
			dump("visionpro", r)
			expect("visionpro: matches Apple Vision Pro", r.devices.contains { $0.name.localizedStandardContains("Vision Pro") }, detail: "devices=\(r.devices.prefix(5).map(\.name))")
		}

		print("\nSummary: \(passed) passed, \(failed) failed")
		if failed > 0 { exit(1) }
	}

	private static func collectJSONFiles(in root: URL) -> [URL] {
		guard let enumerator = FileManager.default.enumerator(
			at: root,
			includingPropertiesForKeys: [.isRegularFileKey],
			options: [.skipsHiddenFiles]
		) else { return [] }
		var urls: [URL] = []
		for case let url as URL in enumerator where url.pathExtension == "json" {
			urls.append(url)
		}
		return urls
	}
}

private extension TopSearchItem {
	var debugLabel: String {
		switch self {
			case let .device(d): "Device:\(d.name)"
			case let .part(p): "Part:\(p.name)"
			case let .system(s): "OS:\(s.title)"
			case let .event(e): "Event:\(e.title)"
			case let .beta(b): "Beta:\(b.title)"
			case let .term(t): "Term:\(t.term)"
		}
	}
}
