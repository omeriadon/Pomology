#if canImport(UIKit)
	import Portal
#endif
import SwiftUI

/// Confirms that you own a device, and which finish you have.
/// The image at the top of the device page flies into this sheet.
struct OwnDeviceView: View {
	@Environment(\.dismiss) private var dismiss
	@Environment(SavedLibrary.self) private var saved
	/// The finish the device page shows. Each choice here changes it too, so the page keeps it even if you cancel.
	@Binding var finishID: String?
	let device: Device
	let namespace: Namespace.ID

	private var selected: Finish? {
		device.finishes.first { $0.id == finishID } ?? device.finishes.first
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
		// Starts on the colour already owned.
		.onAppear {
			let owned = saved.colours(ownedOf: device)
			if let finish = device.finishes.first(where: { owned.contains($0.id) }) { finishID = finish.id }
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
	private var artwork: some View {
		FinishPhoto(device: device, finish: selected)
			.frame(width: 320, height: 320)
	}

	// MARK: Finishes

	private var finishes: some View {
		LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
			ForEach(device.finishes) { finish in
				FinishCapsule(finish: finish, isSelected: finish.id == selected?.id, fillsWidth: true) {
					finishID = finish.id
				}
			}
		}
		.frame(maxWidth: 520)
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
		if let selected { saved.own(device, in: selected) }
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
