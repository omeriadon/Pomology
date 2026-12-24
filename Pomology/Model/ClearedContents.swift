import Foundation

/// Takes pictures that aren't cleared out of each record as it's read, so every screen takes its usual path for something with no photo.
nonisolated extension [DeviceImage] {
	/// Only copies of our own can be cleared, so a link to someone else's picture never is.
	var cleared: [DeviceImage]? {
		let kept = filter { $0.asset.map(Cleared.photo) ?? false }
		return kept.isEmpty ? nil : kept
	}
}

nonisolated extension Device {
	var cleared: Device {
		var copy = self
		copy.images = images?.cleared
		return copy
	}
}

nonisolated extension Part {
	/// `nil` for a band family that only the chart knows, while the chart isn't cleared.
	var cleared: Part? {
		var copy = self
		copy.images = images?.cleared
		if !Cleared.bandChart, chart != nil {
			if Set(sources.keys) == ["bandbreite"] { return nil }
			copy.chart = nil
			copy.sources["bandbreite"] = nil
		}
		return copy
	}
}

nonisolated extension PastEvent.Invite {
	var cleared: Self? { Cleared.photo(asset) ? self : nil }
}

nonisolated extension PastEvent {
	var cleared: PastEvent {
		var copy = self
		copy.invite = invite?.cleared
		copy.icon = icon?.cleared
		return copy
	}
}

nonisolated extension ConfirmedEvent {
	var cleared: ConfirmedEvent {
		var copy = self
		copy.invite = invite?.cleared
		copy.icon = icon?.cleared
		return copy
	}
}

nonisolated extension OperatingSystem {
	var cleared: OperatingSystem {
		var copy = self
		if icon.asset.map(Cleared.photo) != true {
			copy.icon = Icon(value: nil, asset: nil, darkVariant: nil)
		}
		// Sign in with Apple's symbol is the Apple logo.
		copy.features = features?.map { feature in
			var feature = feature
			if feature.symbol == "apple.logo" { feature.symbol = "person.badge.key" }
			return feature
		}
		return copy
	}
}

nonisolated extension Service {
	/// Symbols for the services and apps whose data has only a real icon.
	private static let standIns = [
		"Services/Apple Arcade": "gamecontroller",
		"Services/Apple Fitness+": "figure.run",
		"Services/Apple Music": "music.note",
		"Services/Apple Music Classical": "music.quarternote.3",
		"Services/Apple News+": "newspaper",
		"Services/Apple TV": "play.tv",
		"Services/AppleCare": "cross.case",
		"Services/Compressor": "arrow.down.right.and.arrow.up.left",
		"Services/Final Cut Pro": "film",
		"Services/Logic Pro": "waveform",
		"Services/MainStage": "pianokeys",
		"Services/Motion": "square.on.square.dashed",
		"Services/Pixelmator Pro": "paintbrush",
		"Services/iCloud+": "icloud",
	]

	fileprivate static func mark(icon: String?, symbol: String?) -> (icon: String?, symbol: String?) {
		guard let icon, !Cleared.photo(icon) else { return (icon, symbol) }
		return (nil, symbol ?? standIns[icon] ?? "app")
	}

	var cleared: Service {
		var copy = self
		(copy.icon, copy.symbol) = Self.mark(icon: icon, symbol: symbol)
		copy.groups = groups.map { group in
			var group = group
			group.features = group.features.map { feature in
				var feature = feature
				(feature.icon, feature.symbol) = Self.mark(icon: feature.icon, symbol: feature.symbol)
				return feature
			}
			return group
		}
		return copy
	}
}
