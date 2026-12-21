import SwiftUI

/// The actions every device offers, for context menus.
struct DeviceActions: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.openWindow) private var openWindow
	@Environment(\.supportsMultipleWindows) private var supportsMultipleWindows
	@Environment(Browser.self) private var browser
	let device: Device
	var variants: [Device] = []

	var body: some View {
		BookmarkButton(item: device)
		OwnActions(item: device, isCurrentDevice: device.id == catalogue.currentDevice?.id)
		compareButton()
		if supportsMultipleWindows {
			Button("Open in New Window", systemImage: "macwindow.badge.plus") {
				openWindow(id: "page", value: Route.device(device.id))
			}
		}
		if variants.count > 1 {
			Section("Variants") {
				ForEach(variants) { variant in
					Text(variant.variantGroup?.label ?? variant.name)
				}
			}
		}
	}

	@ViewBuilder private func compareButton() -> some View {
		let isCompared = browser.isCompared(device)
		let title = isCompared ? "Remove from Compare" : "Add to Compare"
		Button(title, systemImage: "square.split.2x1") {
			browser.toggleCompared(device)
		}
		.disabled(!isCompared && !browser.canCompareMore(for: device))
	}
}
