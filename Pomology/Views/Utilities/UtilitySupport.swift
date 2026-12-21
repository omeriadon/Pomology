import Foundation

extension Device {
	/// A number from the device's own specs.
	func number(_ key: String) -> Double? { specs[key]?.value.number }

	/// A number from the first screen's specs.
	func screenNumber(_ key: String) -> Double? { screens.first?.specs[key]?.value.number }
}

extension Double {
	/// A whole number when it is one, otherwise up to `places` decimals.
	func trimmed(_ places: Int = 1) -> String {
		formatted(.number.precision(.fractionLength(0 ... places)).grouping(.never))
	}
}
