import Foundation

/// The CPU benchmarks in the catalogue: Pomology Score, which every screen uses by default, and the Geekbench versions it's worked out from.
nonisolated enum Benchmark {
	/// One score that's comparable across every iPhone, iPad and Mac. `Tools/unify_geekbench.py` works it out.
	static let scoreKey = "pomologyScore"
	private static let geekbenchPrefix = "geekbench"

	/// Geekbench versions with scores in the catalogue, newest first. Scores can't be compared across versions.
	static let versions = [7, 6, 5, 4, 3, 2]

	static func includes(_ property: Property) -> Bool {
		property.key == scoreKey || isGeekbench(property)
	}

	static func isGeekbench(_ property: Property) -> Bool {
		property.key.hasPrefix(geekbenchPrefix)
	}

	/// Geekbench 6 came first in the catalogue, so its keys have no number.
	private static func prefix(_ version: Int) -> String {
		version == 6 ? geekbenchPrefix : "\(geekbenchPrefix)\(version)"
	}

	/// Geekbench 2 has one score, using every core.
	static func hasSingleCore(_ version: Int) -> Bool { version != 2 }

	static func singleKey(_ version: Int) -> String? {
		hasSingleCore(version) ? prefix(version) + "SingleCore" : nil
	}

	static func multiKey(_ version: Int) -> String {
		hasSingleCore(version) ? prefix(version) + "MultiCore" : prefix(version)
	}
}

/// One Geekbench version's scores, for a device or for the middle of several. Never empty.
nonisolated struct GeekbenchScores: Identifiable, Hashable, Sendable {
	let version: Int
	let single: Double?
	/// Geekbench 2's one score is here, because it uses every core.
	let multi: Double?

	var id: Int { version }
	var title: String { "Geekbench \(version)" }

	init?(version: Int, single: Double?, multi: Double?) {
		guard single != nil || multi != nil else { return nil }
		self.version = version
		self.single = single
		self.multi = multi
	}

	init?(version: Int, device: Device) {
		self.init(
			version: version,
			single: Benchmark.singleKey(version).flatMap { device.specs[$0]?.value.number },
			multi: device.specs[Benchmark.multiKey(version)]?.value.number
		)
	}
}
