import SwiftUI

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

extension View {
	/// Bookmark and own, on an accessory's or legacy machine's row or card. Chips get no menu, and neither does a band family:
	/// bands are saved one at a time.
	func accessoryMenu(_ part: Part) -> some View {
		contextMenu {
			if part.isSavable, part.type != .band {
				BookmarkButton(item: part)
				OwnActions(item: part)
			}
		}
	}
}
