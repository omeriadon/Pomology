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
		if item.ownsSeveralColours, colours.count > 1 {
			Menu("I Own This", systemImage: owned.isEmpty ? "checkmark.seal" : "checkmark.seal.fill") {
				ForEach(colours) { colour in
					toggle(colour, owned: owned)
				}
			}
		} else if isCurrentDevice {
			Button("This Device", systemImage: "checkmark.seal.fill") {}
				.disabled(true)
			if colours.count > 1 {
				Menu("Colour", systemImage: "paintpalette") {
					ForEach(colours) { colour in
						toggle(colour, owned: owned, canRemove: false)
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

	private func toggle(_ colour: Finish, owned: Set<String>, canRemove: Bool = true) -> some View {
		Toggle(colour.name, isOn: Binding {
			owned.contains(colour.id)
		} set: { isOn in
			if isOn {
				saved.own(item, in: colour)
			} else if canRemove {
				saved.disown(item, colour: colour)
			}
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

/// Owning the one colour it's on, such as a band's card.
struct ColourOwnButton: View {
	@Environment(SavedLibrary.self) private var saved
	let part: Part
	let colour: Finish

	var body: some View {
		let isOwned = saved.colours(ownedOf: part).contains(colour.id)
		Button(isOwned ? "I Don't Own This" : "I Own This", systemImage: isOwned ? "checkmark.seal.fill" : "checkmark.seal") {
			if isOwned {
				saved.disown(part, colour: colour)
			} else {
				saved.own(part, in: colour)
			}
		}
	}
}

/// The seal in the corner of a colour you own.
struct OwnedColourMark: View {
	@Environment(SavedLibrary.self) private var saved
	let part: Part
	let colour: Finish

	var body: some View {
		if saved.colours(ownedOf: part).contains(colour.id) {
			SavedMarks(isOwned: true)
				.padding(5)
				.background(.background, in: .circle)
				.padding(6)
		}
	}
}

extension View {
	/// Bookmark and own, on an accessory's row or card. Chips and modems get no menu.
	func accessoryMenu(_ part: Part) -> some View {
		contextMenu {
			if part.isAccessory {
				BookmarkButton(item: part)
				OwnActions(item: part)
			}
		}
	}
}
