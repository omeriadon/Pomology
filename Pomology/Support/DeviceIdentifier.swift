import Foundation

/// Finds the devices behind a model number such as A2848, or a model identifier such as iPhone15,2.
/// The Identify screen and Siri both use this, so they always agree.
nonisolated enum DeviceIdentifier {
	/// The devices a model number or identifier belongs to, in the catalogue's order. Empty when nothing matches.
	/// Matching is exact once case and spaces are set aside, so "a2848" finds A2848 but "A28" finds nothing.
	static func matches(_ query: String, in catalogue: Catalogue) -> [Device] {
		let wanted = normalised(query)
		guard !wanted.isEmpty else { return [] }
		return catalogue.devices.filter { identifiers(of: $0).contains(wanted) }
	}

	/// Every model number and identifier a device is known by, ready to compare.
	static func identifiers(of device: Device) -> Set<String> {
		var found: [String] = []
		for key in ["modelNumbers", "modelIdentifier"] {
			found += device.specs[key]?.value.strings ?? []
		}
		for chargingCase in device.chargingCases ?? [] {
			found += chargingCase.specs["chargingCaseModelNumbers"]?.value.strings ?? []
		}
		return Set(found.map(normalised).filter { !$0.isEmpty })
	}

	private static func normalised(_ text: String) -> String {
		text.filter { !$0.isWhitespace }.uppercased()
	}
}
