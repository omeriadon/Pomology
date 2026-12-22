import Combine
import CoreData
import Foundation
import SwiftData
import SwiftUI

/// What's bookmarked and owned, ready for any view to ask about.
///
/// SwiftData is read in one place and turned into plain values. A view that queried it itself would fetch again
/// each time it was made, and run again for changes it doesn't show.
@Observable
final class SavedLibrary {
	private(set) var bookmarked: Set<String> = []
	/// The colours owned of each device and accessory. Anything with none isn't listed.
	private(set) var ownedColours: [String: Set<String>] = [:]
	@ObservationIgnored private let context: ModelContext

	init(context: ModelContext) {
		self.context = context
		refresh()
	}

	func refresh() {
		update(to: Snapshot(
			(try? context.fetch(FetchDescriptor<SavedDevice>())) ?? [],
			owned: (try? context.fetch(FetchDescriptor<OwnedColour>())) ?? []
		))
	}

	/// What's saved at one moment. iCloud can leave two records for a device, so either one counts.
	struct Snapshot: Equatable {
		let bookmarked: Set<String>
		let ownedColours: [String: Set<String>]

		init(_ records: [SavedDevice], owned: [OwnedColour]) {
			bookmarked = Set(records.filter(\.isBookmarked).map(\.deviceID))
			ownedColours = owned.reduce(into: [:]) { result, record in
				guard !record.colourID.isEmpty else { return }
				result[record.itemID, default: []].insert(record.colourID)
			}
		}
	}

	func update(to snapshot: Snapshot) {
		if bookmarked != snapshot.bookmarked { bookmarked = snapshot.bookmarked }
		if ownedColours != snapshot.ownedColours { ownedColours = snapshot.ownedColours }
	}

	func isBookmarked(_ item: some Ownable) -> Bool { bookmarked.contains(item.id) }

	func colours(ownedOf item: some Ownable) -> Set<String> { ownedColours[item.id] ?? [] }

	/// This device is yours whether or not you've said which colour it is.
	func isOwned(_ device: Device, currentDeviceID: String?) -> Bool {
		device.id == currentDeviceID || ownedColours[device.id] != nil
	}

	func isOwned(_ part: Part) -> Bool { ownedColours[part.id] != nil }

	func isOwned(_ band: Band) -> Bool { colours(ownedOf: band.part).contains(band.colour.id) }

	func isBookmarked(_ band: Band) -> Bool { bookmarked.contains(band.id) }

	func contains(_ device: Device, in section: CollectionSection, currentDeviceID: String?) -> Bool {
		switch section {
			case .owned: isOwned(device, currentDeviceID: currentDeviceID)
			case .bookmarks: isBookmarked(device)
		}
	}

	/// Never true of a band family: its bands are listed one by one.
	func contains(_ part: Part, in section: CollectionSection) -> Bool {
		guard part.type != .band else { return false }
		return switch section {
			case .owned: isOwned(part)
			case .bookmarks: isBookmarked(part)
		}
	}

	func contains(_ band: Band, in section: CollectionSection) -> Bool {
		switch section {
			case .owned: isOwned(band)
			case .bookmarks: isBookmarked(band)
		}
	}

	func bands(in section: CollectionSection, of catalogue: Catalogue) -> [Band] {
		// Only families with something saved are opened out, rather than making every band there is.
		catalogue.parts(.band)
			.filter { part in
				switch section {
					case .owned: ownedColours[part.id] != nil
					case .bookmarks: bookmarked.contains { $0.hasPrefix("\(part.id)/") }
				}
			}
			.flatMap(\.bands)
			.filter { contains($0, in: section) }
	}

	func devices(in section: CollectionSection, of catalogue: Catalogue) -> [Device] {
		let currentDeviceID = catalogue.currentDevice?.id
		return catalogue.devices.filter { contains($0, in: section, currentDeviceID: currentDeviceID) }
	}

	func accessories(in section: CollectionSection, of catalogue: Catalogue) -> [Part] {
		catalogue.parts(in: Part.Kind.accessoryKinds + [.accessory]).filter { contains($0, in: section) }
	}

	func toggleBookmark(for item: some Ownable) {
		toggleBookmark(id: item.id)
	}

	func toggleBookmark(for band: Band) {
		toggleBookmark(id: band.id)
	}

	func toggleOwned(_ band: Band) {
		if isOwned(band) {
			disown(band.part, colour: band.colour)
		} else {
			own(band.part, in: band.colour)
		}
	}

	private func toggleBookmark(id: String) {
		let isOn = !bookmarked.contains(id)
		var records = (try? context.fetch(FetchDescriptor<SavedDevice>(predicate: #Predicate { $0.deviceID == id }))) ?? []
		if records.isEmpty {
			let record = SavedDevice(deviceID: id)
			context.insert(record)
			records = [record]
		}
		for record in records { record.isBookmarked = isOn }
		try? context.save()
		if isOn { bookmarked.insert(id) } else { bookmarked.remove(id) }
	}

	/// The one way to own something, and it takes a colour. Where only one can be owned, it replaces the last.
	func own(_ item: some Ownable, in colour: Finish) {
		var owned = colours(ownedOf: item)
		if !item.ownsSeveralColours {
			for record in records(of: item.id) where record.colourID != colour.id { context.delete(record) }
			owned.formIntersection([colour.id])
		}
		if !owned.contains(colour.id) {
			context.insert(OwnedColour(itemID: item.id, colour: colour))
			owned.insert(colour.id)
		}
		ownedColours[item.id] = owned
		try? context.save()
	}

	/// Stops owning one colour, or with no colour, all of it.
	func disown(_ item: some Ownable, colour: Finish? = nil) {
		for record in records(of: item.id) where colour == nil || record.colourID == colour?.id {
			context.delete(record)
		}
		var owned = colours(ownedOf: item)
		if let colour { owned.remove(colour.id) } else { owned = [] }
		ownedColours[item.id] = owned.isEmpty ? nil : owned
		try? context.save()
	}

	private func records(of id: String) -> [OwnedColour] {
		(try? context.fetch(FetchDescriptor<OwnedColour>(predicate: #Predicate { $0.itemID == id }))) ?? []
	}
}

extension View {
	/// Keeps the saved devices up to date with SwiftData, including what arrives from iCloud. Goes on each window once.
	func followsSavedDevices() -> some View {
		background { SavedDevicesFollower() }
	}
}

/// Draws nothing. It's a view of its own so a change in SwiftData runs only this, not the window.
private struct SavedDevicesFollower: View {
	@Environment(SavedLibrary.self) private var library
	@Query private var records: [SavedDevice]
	@Query private var owned: [OwnedColour]

	var body: some View {
		Color.clear
			.onChange(of: SavedLibrary.Snapshot(records, owned: owned), initial: true) { _, snapshot in
				library.update(to: snapshot)
			}
			.onReceive(
				NotificationCenter.default.publisher(for: .NSPersistentStoreRemoteChange)
					.receive(on: RunLoop.main)
			) { _ in
				library.refresh()
			}
			.accessibilityHidden(true)
	}
}
