import SwiftUI

/// Bookmarking, for menus and toolbars. It never asks about colour.
struct BookmarkButton<Item: Ownable>: View {
	@Environment(SavedLibrary.self) private var saved
	let item: Item

	var body: some View {
		let isBookmarked = saved.isBookmarked(item)
		Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.slash" : "bookmark") {
			saved.toggleBookmark(for: item)
		}
	}
}

/// Owning, for menus and toolbars. Every way of saying you own something here picks a colour.
struct OwnActions<Item: Ownable>: View {
	@Environment(SavedLibrary.self) private var saved
	let item: Item
	var isCurrentDevice = false

	var body: some View {
		let colours = item.colours
		let owned = saved.colours(ownedOf: item)
		if isCurrentDevice {
			Button("This Device", systemImage: "checkmark.seal.fill") {}
				.disabled(true)
			if colours.count > 1 {
				Menu("Colour", systemImage: "paintpalette") {
					ForEach(colours) { colour in
						toggle(colour, owned: owned)
					}
				}
			}
		} else if !owned.isEmpty {
			Button("I Don't Own This", systemImage: "checkmark.seal.fill") { saved.disown(item) }
		} else if colours.count == 1 {
			// Nothing to choose between.
			Button("I Own This", systemImage: "checkmark.seal") { saved.own(item, in: colours[0]) }
		} else {
			Menu("I Own This", systemImage: "checkmark.seal") {
				ForEach(colours) { colour in
					Button(colour.name) { saved.own(item, in: colour) }
				}
			}
		}
	}

	/// Picks a colour. It can't be cleared here: this device is yours in some colour.
	private func toggle(_ colour: Finish, owned: Set<String>) -> some View {
		Toggle(colour.name, isOn: Binding {
			owned.contains(colour.id)
		} set: { isOn in
			if isOn { saved.own(item, in: colour) }
		})
	}
}

/// The small marks beside a name in a list.
struct SavedMarks: View {
	var isOwned = false
	var isBookmarked = false

	var body: some View {
		if isOwned {
			Image(systemName: "checkmark.seal.fill")
				.font(.caption)
				.foregroundStyle(.tint)
				.accessibilityLabel("Owned")
		}
		if isBookmarked {
			Image(systemName: "bookmark.fill")
				.font(.caption)
				.foregroundStyle(.orange)
				.accessibilityLabel("Bookmarked")
		}
	}
}

/// Own and bookmark for one band, for its menus and its sheet.
struct BandActions: View {
	@Environment(SavedLibrary.self) private var saved
	let band: Band

	var body: some View {
		let isOwned = saved.isOwned(band)
		let isBookmarked = saved.isBookmarked(band)
		Button(isOwned ? "I Don't Own This" : "I Own This", systemImage: isOwned ? "checkmark.seal.fill" : "checkmark.seal") {
			saved.toggleOwned(band)
		}
		Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.fill" : "bookmark") {
			saved.toggleBookmark(for: band)
		}
	}
}

/// The marks in the corner of a band you own or have bookmarked.
struct BandMarks: View {
	@Environment(SavedLibrary.self) private var saved
	let band: Band

	var body: some View {
		let isOwned = saved.isOwned(band)
		let isBookmarked = saved.isBookmarked(band)
		if isOwned || isBookmarked {
			HStack(spacing: 4) {
				SavedMarks(isOwned: isOwned, isBookmarked: isBookmarked)
			}
			.padding(5)
			.background(.background, in: .capsule)
			.padding(6)
		}
	}
}

extension View {
	/// Bookmark and own, on an accessory's row or card. Chips get no menu, and neither does a band family:
	/// bands are saved one at a time.
	func accessoryMenu(_ part: Part) -> some View {
		contextMenu {
			if part.isAccessory, part.type != .band {
				BookmarkButton(item: part)
				OwnActions(item: part)
			}
		}
	}
}
