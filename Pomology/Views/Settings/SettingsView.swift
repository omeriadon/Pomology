import Defaults
import SwiftData
import SwiftUI
import UserNotifications

struct SettingsView: View {
	var body: some View {
		Form {
			GeneralSettingsSection()
			CatalogueSettingsSection()
			NotificationsSettingsSection()
			ListsSettingsSection()
			DevicePagesSettingsSection()
			#if os(iOS)
				HapticsSettingsSection()
			#endif
			ClearBookmarksSection()
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.formStyle(.grouped)
		.toolbarTitleView("Settings")
		.toolbarTitleDisplayMode(.inline)
	}
}

#if os(macOS)
	/// Has its own tab bar, as the system's colours the picked tab blue.
	struct MacSettingsView: View {
		@State private var tab = SettingsTab.general

		var body: some View {
			Form {
				switch tab {
					case .general:
						GeneralSettingsSection()
						CatalogueSettingsSection()
						NotificationsSettingsSection()
						ListsSettingsSection()
						ClearBookmarksSection()
					case .devicePages:
						DevicePagesSettingsSection()
				}
			}
			.formStyle(.grouped)
			.scrollContentBackground(.hidden)
			.scrollEdgeEffectStyle(.soft, for: .all)
			// A fresh form for each tab, so it starts at the top.
			.id(tab)
			.safeAreaBar(edge: .top) {
				HStack(spacing: 4) {
					ForEach(SettingsTab.allCases) { SettingsTabButton(tab: $0, selection: $tab) }
				}
				.padding(.bottom, 8)
			}
			// Names the window in the Window menu without drawing it.
			.navigationTitle(tab.title)
			.toolbar(removing: .title)
			.frame(width: 460, height: 560)
		}
	}

	private enum SettingsTab: CaseIterable, Identifiable {
		case general, devicePages

		var id: Self { self }
		var title: String {
			switch self {
				case .general: "General"
				case .devicePages: "Device Pages"
			}
		}

		var symbol: String {
			switch self {
				case .general: "gearshape"
				case .devicePages: "doc.text"
			}
		}
	}

	/// The picked tab sits on glass tinted with the accent, with its icon and title in the opposite colour.
	private struct SettingsTabButton: View {
		@Environment(\.colorScheme) private var colorScheme
		@Environment(\.appearsActive) private var appearsActive
		let tab: SettingsTab
		@Binding var selection: SettingsTab

		var body: some View {
			let isPicked = tab == selection
			Button {
				selection = tab
			} label: {
				VStack(spacing: 4) {
					Image(systemName: tab.symbol)
						.font(.title2)
						.frame(height: 22)
					Text(tab.title).font(.caption)
				}
				.frame(minWidth: 64)
				.padding(.horizontal, 10)
				.padding(.vertical, 6)
				// Glass loses its tint in a window that's in the background, so the text goes back to normal with it.
				.foregroundStyle(isPicked ? AnyShapeStyle(appearsActive ? colorScheme.opposite.ink : colorScheme.ink) : AnyShapeStyle(.secondary))
				.contentShape(.rect)
			}
			.buttonStyle(.plain)
			// Part see-through, or the tint hides the glass and it looks like paint.
			.glassEffect(
				isPicked ? .regular.tint(.appAccent.opacity(0.75)).interactive() : .identity,
				in: .rect(cornerRadius: 14, style: .continuous)
			)
			.accessibilityAddTraits(isPicked ? .isSelected : [])
		}
	}
#endif

private struct GeneralSettingsSection: View {
	@Default(.showsAdvanced) private var showsAdvanced
	@Default(.units) private var units

	var body: some View {
		Section("General") {
			SettingsToggle("Show Advanced Specs", isOn: $showsAdvanced)
			Picker("Units", selection: $units) {
				ForEach(UnitSystem.allCases) { Text($0.title).tag($0) }
			}
		}
	}
}

private struct ListsSettingsSection: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Default(.listImageSize) private var listImageSize
	/// Kept in `@State` so toggling animates the `Form` rows directly without an unanimated `Defaults` publisher tick snapping the cell height.
	@State private var showsCombined = Defaults[.combineVariants]

	var body: some View {
		let variants = previewVariants
		let currentID = catalogue.currentDevice?.id
		Section("Lists") {
			LabeledContent("Image Size") {
				Picker("Image Size", selection: $listImageSize) {
					ForEach(ListImageSize.allCases) { Text($0.title).tag($0) }
				}
				.labelsHidden()
				.pickerStyle(.segmented)
				.fixedSize()
			}
			SettingsToggle("Combine Variants", isOn: combineVariantsBinding)

			if let first = variants.first {
				let groupName = first.variantGroup?.name ?? first.name
				PreviewPrimaryRow(
					device: first,
					title: showsCombined ? groupName : first.name,
					detail: showsCombined
						? "\(variants.count) variants"
						: (first.id == currentID ? "This Device" : nil)
				)
				.animation(reduceMotion ? nil : .smooth(duration: 0.2), value: listImageSize)

				if !showsCombined {
					ForEach(variants.dropFirst()) { variant in
						CatalogueRow(
							title: variant.name,
							detail: variant.id == currentID ? "This Device" : nil
						) { _ in
							DeviceArt(device: variant)
						}
						.animation(reduceMotion ? nil : .smooth(duration: 0.2), value: listImageSize)
					}
				}
			}
			if let band = previewBand {
				CatalogueRow(title: band.name, detail: band.part.name) { _ in
					BandPhoto(asset: band.image)
				}
				.animation(reduceMotion ? nil : .smooth(duration: 0.2), value: listImageSize)
			}
		}
		.onAppear {
			showsCombined = Defaults[.combineVariants]
		}
	}

	private var combineVariantsBinding: Binding<Bool> {
		Binding {
			showsCombined
		} set: { newValue in
			Defaults[.combineVariants] = newValue
			withAnimation(reduceMotion ? nil : .snappy(duration: 0.28)) {
				showsCombined = newValue
			}
		}
	}

	private var previewVariants: [Device] {
		if let current = catalogue.currentDevice {
			let group = catalogue.variants(of: current)
			if group.count == 2 { return group }
		}
		let preferred = catalogue.variants(inGroup: "iphone-17-pro-group")
		if preferred.count > 1 { return preferred }
		if let device = catalogue.devices.first(where: { catalogue.variants(of: $0).count == 2 }) {
			return catalogue.variants(of: device)
		}
		return catalogue.currentDevice.map { [$0] } ?? Array(catalogue.devices.prefix(1))
	}

	private var previewBand: Band? {
		catalogue.parts(.band).lazy.flatMap(\.bands).first { $0.image != nil }
	}
}

/// Matches `CatalogueRow` while keeping the artwork and primary title view stable as the inline variant count appears and disappears.
private struct PreviewPrimaryRow: View {
	@Default(.listImageSize) private var imageSize
	let device: Device
	let title: String
	let detail: String?

	var body: some View {
		let side = imageSize.length
		HStack(spacing: 14) {
			DeviceArt(device: device)
				.padding(imageSize.artInset)
				.frame(width: side, height: side)
				.clipShape(.rect(cornerRadius: imageSize.cornerRadius, style: .continuous))
			HStack(alignment: .firstTextBaseline, spacing: 8) {
				Text(title)
					.font(.headline)
					.lineLimit(1)
				if let detail {
					Text(detail)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.transition(.opacity)
				}
			}
			Spacer(minLength: 0)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
	}
}

private struct DevicePagesSettingsSection: View {
	@Default(.showsRail) private var showsRail
	@Default(.showsWikipedia) private var showsWikipedia

	var body: some View {
		Section("Device Pages") {
			SettingsToggle("Section Shortcuts", isOn: $showsRail)
			SettingsToggle("Wikipedia Paragraph", isOn: $showsWikipedia)
		}
	}
}

#if os(iOS)
	private struct HapticsSettingsSection: View {
		@Default(.haptics) private var haptics

		var body: some View {
			Section("Feel") {
				SettingsToggle("Haptics", isOn: $haptics)
			}
		}
	}
#endif

private struct SettingsToggle: View {
	let title: String
	@Binding var isOn: Bool

	init(_ title: String, isOn: Binding<Bool>) {
		self.title = title
		_isOn = isOn
	}

	var body: some View {
		Toggle(title, isOn: $isOn)
			.toggleAccent()
	}
}

private struct ClearBookmarksSection: View {
	@Query private var saved: [SavedDevice]
	@State private var confirmsClearing = false

	var body: some View {
		Section {
			Button("Clear Bookmarks", role: .destructive) { confirmsClearing = true }
				.disabled(!saved.contains(where: \.isBookmarked))
				.confirmationDialog("Clear all bookmarks?", isPresented: $confirmsClearing) {
					Button("Clear Bookmarks", role: .destructive) {
						for device in saved where device.isBookmarked { device.isBookmarked = false }
					}
				}
		}
	}
}

private struct NotificationsSettingsSection: View {
	@Default(.notifyEventConfirmed) private var notifyConfirmed
	@Default(.notifyEventReminders) private var notifyReminders
	@Default(.notifyEventLive) private var notifyLive
	@Default(.liveActivitiesEnabled) private var liveActivitiesEnabled
	@Default(.pushServerURL) private var pushServerURL
	private var push: PushManager { PushManager.shared }

	var body: some View {
		Section {
			if push.authorizationStatus == .authorized || push.authorizationStatus == .provisional {
				SettingsToggle("Confirmed Events", isOn: $notifyConfirmed)
				SettingsToggle("Event Reminders", isOn: $notifyReminders)
				SettingsToggle("Live Event Updates", isOn: $notifyLive)
				#if os(iOS)
					SettingsToggle("Live Activities", isOn: $liveActivitiesEnabled)
				#endif
			} else if push.authorizationStatus == .denied {
				LabeledContent("Notifications", value: "Disabled in System Settings")
					.foregroundStyle(.secondary)
			} else {
				Button("Enable Event Notifications") {
					Task { await push.requestAuthorization() }
				}
			}

			TextField("Push Server URL", text: $pushServerURL, prompt: Text("https://push.example.com"))
				.autocorrectionDisabled()
			#if os(iOS)
				.textInputAutocapitalization(.never)
				.keyboardType(.URL)
			#endif
				.onSubmit {
					Task { await push.syncRegistration() }
				}

			#if DEBUG && os(iOS)
				Button("Preview Live Activity") {
					Task { await push.startSampleLiveActivity() }
				}
				if !push.activeEventIDs.isEmpty {
					Button("End Preview Live Activity", role: .destructive) {
						Task { await push.endAllSampleLiveActivities() }
					}
				}
			#endif
		} header: {
			Text("Event Notifications")
		} footer: {
			Text(push.registrationState.description)
		}
		.onChange(of: notifyConfirmed) { Task { await push.syncRegistration() } }
		.onChange(of: notifyReminders) { Task { await push.syncRegistration() } }
		.onChange(of: notifyLive) { Task { await push.syncRegistration() } }
		.onChange(of: liveActivitiesEnabled) { Task { await push.syncRegistration() } }
		.task { await push.refreshAuthorizationStatus() }
	}
}
