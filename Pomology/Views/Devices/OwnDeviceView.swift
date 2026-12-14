#if canImport(UIKit)
	import Portal
#endif
import SwiftData
import SwiftUI

/// Confirms that you own a device, and which finish you have.
/// The image at the top of the device page flies into this sheet.
struct OwnDeviceView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.dismiss) private var dismiss
	@Environment(\.modelContext) private var context
	@Query private var saved: [SavedDevice]
	/// Two photos trade places. The hidden one takes the new finish, then the
	/// two fade past each other, so only the photos change.
	@State private var photoA: Finish?
	@State private var photoB: Finish?
	@State private var selectedID: String?
	@State private var showsA = true
	let device: Device
	let namespace: Namespace.ID

	init(device: Device, namespace: Namespace.ID) {
		self.device = device
		self.namespace = namespace
		_selectedID = State(initialValue: device.finishes.first?.id)
		_photoA = State(initialValue: device.finishes.first)
		_photoB = State(initialValue: device.finishes.first)
	}

	private var selected: Finish? {
		device.finishes.first { $0.id == selectedID } ?? device.finishes.first
	}

	/// The same name the device page gives its own image.
	private var artID: String {
		"art-\(device.id)"
	}

	var body: some View {
		VStack(spacing: 26) {
			preview
			finishes
			Spacer(minLength: 0)
		}
		.padding(.top, 24)
		.padding(.horizontal, 20)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.toolbar { toolbar }
		.toolbarTitleDisplayMode(.inline)
	}

	// MARK: Preview

	private var preview: some View {
		#if canImport(UIKit)
			artwork
				.sharedElementDestination(id: artID, in: namespace)
		#else
			artwork
		#endif
	}

	/// The same square box the device page uses, so the flight only changes size.
	/// Both layers always hold a photo, so a swap never replaces a view.
	private var artwork: some View {
		ZStack {
			layer(photoA, visible: showsA)
			layer(photoB, visible: !showsA)
		}
		.frame(width: 320, height: 320)
		.animation(.easeInOut(duration: 0.25), value: showsA)
	}

	private func layer(_ finish: Finish?, visible: Bool) -> some View {
		DevicePhoto(device: device, finish: finish)
			.frame(width: 320, height: 320)
			.opacity(visible ? 1 : 0)
	}

	// MARK: Finishes

	private var finishes: some View {
		LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
			ForEach(device.finishes) { finish in
				let isSelected = finish.id == selected?.id
				let tint = tint(for: finish)
				Button {
					choose(finish)
				} label: {
					Text(finish.name)
						.font(.subheadline)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 10)
						.padding(.horizontal, 6)
						.foregroundStyle(tint.text)
						.contentShape(.capsule)
				}
				.buttonStyle(.plain)
				.glassEffect(.regular.tint(tint.colour), in: .capsule)
				.overlay {
					Capsule()
						.strokeBorder(.white, lineWidth: 3)
						.opacity(isSelected ? 1 : 0)
						.animation(.easeInOut(duration: 0.2), value: isSelected)
						.allowsHitTesting(false)
				}
				.accessibilityAddTraits(isSelected ? [.isSelected] : [])
			}
		}
		.frame(maxWidth: 520)
	}

	/// Puts the new photo in the hidden layer, then fades the two past each other.
	/// The buttons are not inside the animation, so only the photos fade.
	private func choose(_ finish: Finish) {
		guard finish.id != selected?.id else { return }
		selectedID = finish.id
		if showsA {
			photoB = finish
		} else {
			photoA = finish
		}
		showsA.toggle()
	}

	/// A tint from the finish name. The catalogue has no colour values yet,
	/// so the name decides the colour here.
	private func tint(for finish: Finish) -> (colour: Color, text: Color) {
		let name = finish.name.lowercased()
		let table: [(word: String, colour: Color, lightText: Bool)] = [
			("black", Color(white: 0.32), true),
			("midnight", .indigo, true),
			("white", Color(white: 0.88), false),
			("silver", Color(white: 0.74), false),
			("starlight", Color(white: 0.8), false),
			("natural", Color(white: 0.62), false),
			("grey", .gray, false),
			("gray", .gray, false),
			("graphite", Color(white: 0.42), true),
			("ultramarine", .blue, true),
			("sky", .cyan, false),
			("blue", .blue, true),
			("teal", .teal, true),
			("mint", .mint, false),
			("sage", .green, true),
			("alpine", .green, true),
			("green", .green, true),
			("lavender", .purple, true),
			("purple", .purple, true),
			("indigo", .indigo, true),
			("pink", .pink, false),
			("rose", .pink, false),
			("coral", .orange, true),
			("orange", .orange, true),
			("desert", .orange, true),
			("gold", .yellow, false),
			("yellow", .yellow, false),
			("bronze", .brown, true),
			("red", .red, true),
		]
		for entry in table where name.contains(entry.word) {
			return (entry.colour, entry.lightText ? .white : .black)
		}
		return (.gray, .primary)
	}

	// MARK: Toolbar

	@ToolbarContentBuilder private var toolbar: some ToolbarContent {
		ToolbarItem(placement: .cancellationAction) {
			Button(role: .cancel) { dismiss() } label: {
				Image(systemName: "xmark")
			}
			.accessibilityLabel("Cancel")
		}
		ToolbarItem(placement: .confirmationAction) {
			Button("Own This Device", systemImage: "checkmark") { confirm() }
				.labelStyle(.iconOnly)
				.buttonStyle(.glassProminent)
		}
	}

	private func confirm() {
		let currentDeviceID = catalogue.currentDevice?.id
		if !saved.isOwned(device, currentDeviceID: currentDeviceID) {
			saved.toggleOwned(for: device, currentDeviceID: currentDeviceID, in: context)
		}
		dismiss()
	}
}

extension View {
	/// Names the image that flies into the ownership sheet.
	/// Portal's transitions need UIKit, so other platforms keep the image where it is.
	func deviceArtSource(_ id: String, in namespace: Namespace.ID) -> some View {
		#if canImport(UIKit)
			sharedElementSource(id: id, in: namespace)
		#else
			self
		#endif
	}
}
