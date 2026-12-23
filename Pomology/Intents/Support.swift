import AppIntents
import Defaults
import Foundation

/// Said when Siri asks for something the catalogue can't answer.
nonisolated struct PomologyError: Error, CustomLocalizedStringResourceConvertible {
	let message: String
	var localizedStringResource: LocalizedStringResource { LocalizedStringResource(stringLiteral: message) }
	init(_ message: String) { self.message = message }
}

nonisolated extension IntentDialog {
	/// A dialog from text worked out at run time.
	init(text: String) {
		self.init(LocalizedStringResource(stringLiteral: text))
	}
}

/// Formats specs the way the app does, in the units the person chose in Settings.
enum Answer {
	static var formatter: SpecFormatter {
		SpecFormatter(units: Defaults[.units], catalogue: .bundled)
	}

	static func text(_ row: SpecRow) -> String {
		formatter.plain(row).replacingOccurrences(of: "\u{00A0}", with: " ")
	}

	/// Where a spec's value comes from, such as "Source: Apple".
	static func source(of rows: [SpecRow]) -> String? {
		rows.first { $0.isKnown && $0.source != nil }?.source.map { "Source: \($0.publisher)." }
	}
}
