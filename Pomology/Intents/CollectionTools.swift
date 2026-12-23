import AppIntents
import Foundation
import SwiftData

@available(iOS 27.3, macOS 27.3, *)
nonisolated enum CollectionList: String, AppEnum, CaseIterable {
	case owned, bookmarks

	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Collection List"
	static let caseDisplayRepresentations: [CollectionList: DisplayRepresentation] = [
		.owned: "My Devices",
		.bookmarks: "Bookmarks",
	]
}

/// The colours a device comes in, for Siri to offer when it asks which one someone owns.
@available(iOS 27.3, macOS 27.3, *)
nonisolated struct ColourOptions: DynamicOptionsProvider {
	@IntentParameterDependency<AddToCollectionIntent>(\.$device)
	var addIntent

	func results() async throws -> [String] {
		guard let addIntent, let device = Catalogue.bundled.device(addIntent.device.id) else { return [] }
		return device.colours.map(\.name)
	}
}

@available(iOS 27.3, macOS 27.3, *)
@AppIntent(.tool)
struct ListMyDevicesIntent: AppIntent {
	static let title: LocalizedStringResource = "List My Devices"
	static let description = IntentDescription("Lists the Apple devices the person owns, or the ones they've bookmarked, in their Pomology collection.")

	@Parameter(title: "List", description: "Which list to read: the devices they own, or the ones they've bookmarked.", default: .owned)
	var list: CollectionList

	@MainActor
	func perform() async throws -> some IntentResult & ReturnsValue<[DeviceEntity]> & ProvidesDialog {
		let catalogue = Catalogue.bundled
		let library = SavedLibrary(context: PomologyStore.container.mainContext)
		let devices = library.devices(in: list == .owned ? .owned : .bookmarks, of: catalogue)
		let name = list == .owned ? "devices you own" : "bookmarked devices"
		let text = devices.isEmpty
			? "You have no \(name) in Pomology yet."
			: "Your \(name): " + devices.map(\.name).joined(separator: ", ") + "."
		return .result(value: devices.map(DeviceEntity.init), dialog: IntentDialog(text: text))
	}
}

@available(iOS 27.3, macOS 27.3, *)
@AppIntent(.tool)
struct AddToCollectionIntent: AppIntent {
	static let title: LocalizedStringResource = "Add to My Devices"
	static let description = IntentDescription("Records that the person owns an Apple device, in one colour, in their Pomology collection. Ask which colour if they haven't said.")

	@Parameter(title: "Device", description: "The Apple device they own, such as iPhone 16 Pro.", requestValueDialog: "Which device?")
	var device: DeviceEntity

	@Parameter(
		title: "Colour",
		description: "The colour of the device, using Apple's name for it, such as Space Black or Natural Titanium. Needed whenever the device comes in more than one colour.",
		requestValueDialog: "Which colour is it?",
		optionsProvider: ColourOptions()
	)
	var colour: String?

	@MainActor
	func perform() async throws -> some IntentResult & ProvidesDialog {
		let catalogue = Catalogue.bundled
		guard let found = catalogue.device(device.id) else { throw PomologyError("I couldn't find that device in the catalogue.") }
		let options = found.colours
		let finish: Finish
		if let colour, let match = options.first(where: { $0.name.localizedCaseInsensitiveCompare(colour) == .orderedSame })
			?? options.first(where: { $0.name.localizedCaseInsensitiveContains(colour) })
		{
			finish = match
		} else if options.count == 1, let only = options.first {
			finish = only
		} else {
			let names = options.map(\.name).joined(separator: ", ")
			let prompt = colour.map { "\($0) isn't a colour of the \(found.name). It comes in \(names). Which is yours?" } ?? "Which colour is your \(found.name)? It comes in \(names)."
			throw $colour.needsValueError(IntentDialog(text: prompt))
		}
		SavedLibrary(context: PomologyStore.container.mainContext).own(found, in: finish)
		let colourText = finish.id == Finish.standard.id ? "" : " in \(finish.name)"
		return .result(dialog: IntentDialog(text: "Added the \(found.name)\(colourText) to My Devices."))
	}
}

@available(iOS 27.3, macOS 27.3, *)
@AppIntent(.tool)
struct BookmarkDeviceIntent: AppIntent {
	static let title: LocalizedStringResource = "Bookmark Device"
	static let description = IntentDescription("Bookmarks an Apple device in the person's Pomology collection so they can find it later, or removes its bookmark.")

	@Parameter(title: "Device", description: "The Apple device to bookmark, such as iPad Pro 13-inch (M5).", requestValueDialog: "Which device?")
	var device: DeviceEntity

	@Parameter(title: "Bookmarked", description: "True to add the bookmark, false to remove it.", default: true)
	var bookmarked: Bool

	@MainActor
	func perform() async throws -> some IntentResult & ProvidesDialog {
		guard let found = Catalogue.bundled.device(device.id) else { throw PomologyError("I couldn't find that device in the catalogue.") }
		let library = SavedLibrary(context: PomologyStore.container.mainContext)
		if library.isBookmarked(found) != bookmarked { library.toggleBookmark(for: found) }
		let text = bookmarked ? "Bookmarked the \(found.name)." : "Removed the bookmark from the \(found.name)."
		return .result(dialog: IntentDialog(text: text))
	}
}
