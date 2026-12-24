#if os(iOS)
	import Haze
	import SwiftUI

	/// Every screen on one page, in the glass sheet under the tab bar. Tap a screen to open it. Customise swaps the
	/// page for a hint: tap a tab in the bar to edit it.
	struct AllPanel: View {
		@Environment(Browser.self) private var browser
		/// Room for the tab bar at the end of the list.
		let bottomSpace: CGFloat
		let close: () -> Void

		var body: some View {
			let isCustomising = browser.customisesAll
			Group {
				if isCustomising {
					Text("Tap a tab below to edit it.")
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
						.frame(maxWidth: .infinity, maxHeight: .infinity)
						.padding(.bottom, bottomSpace)
						.opacity(browser.editingTab == nil ? 1 : 0)
						.transition(.opacity)
				} else {
					AllPage(bottomSpace: bottomSpace, close: close)
						.transition(.opacity)
				}
			}
			.animation(.smooth(duration: 0.18), value: isCustomising)
			.overlay {
				if let slot = browser.editingSlot {
					TabEditor(slot: slot, bottomSpace: bottomSpace)
						.transition(.opacity)
				}
			}
			.animation(.smooth(duration: 0.3), value: browser.editingTab)
			.safeAreaBar(edge: .top, spacing: 0) {
				PanelBar(close: close)
			}
			.overlay(alignment: .bottom) {
				// Blurs the rows as they pass under the tab bar, fading in towards it.
				HazeEffect(
					maskProvider: LinearGradientMaskProvider(
						startPoint: .top,
						endPoint: .bottom,
						startOpacity: 0,
						endOpacity: 1
					),
					maxBlurRadius: 6,
					scale: 0.25
				)
				.frame(height: bottomSpace + 24)
				.ignoresSafeArea(edges: .bottom)
				.allowsHitTesting(false)
				.accessibilityHidden(true)
			}
			.windowStyle()
		}
	}

	/// The All sheet's own top bar: Customise (or Done) on the left, Close on the right.
	///
	/// Customise and Done are two separate buttons in one glass container, so the glass morphs from one to the other.
	private struct PanelBar: View {
		@Environment(Browser.self) private var browser
		@Namespace private var glass
		let close: () -> Void

		var body: some View {
			let isCustomising = browser.customisesAll
			HStack {
				GlassEffectContainer(spacing: 8) {
					if isCustomising {
						PanelButton(title: "Done", symbol: "checkmark", isFilled: true) {
							withAnimation(.smooth(duration: 0.3)) { browser.customisesAll = false }
						}
						.glassEffectID("toggle", in: glass)
					} else {
						PanelButton(title: "Customise", symbol: "pencil", isFilled: false) {
							withAnimation(.smooth(duration: 0.3)) { browser.customisesAll = true }
						}
						.glassEffectID("toggle", in: glass)
					}
				}
				Spacer()
				PanelButton(title: "Close", symbol: "xmark", isFilled: false, action: close)
			}
			.padding(16)
		}
	}

	/// The editor for one bar slot, straight on the sheet. The slot's tab is shown inverted. Picking another fills the
	/// slot and the editor stays open. The recent tab can't be edited.
	private struct TabEditor: View {
		@Environment(\.catalogue) private var catalogue
		@Environment(Browser.self) private var browser
		let slot: Int
		let bottomSpace: CGFloat

		private var tab: AppTab? { browser.barTabs.indices.contains(slot) ? browser.barTabs[slot] : nil }

		var body: some View {
			if let tab, slot < browser.pinnedTabs.count {
				List {
					ForEach(MenuGroup.all(in: catalogue)) { group in
						let choices = group.tabs.filter { $0 == tab || !browser.pinnedTabs.contains($0) }
						if !choices.isEmpty {
							Section {
								ForEach(choices) { choice in
									row(for: choice, current: tab)
								}
							} header: {
								Text(group.title)
									.monospaced()
							}
						}
					}
				}
				.scrollContentBackground(.hidden)
				.scrollEdgeEffectStyle(.soft, for: .all)
				// Each slot's list is its own view, so switching slots cross-fades the whole list instead of
				// blending its rows into the last one's.
				.id(slot)
			} else if tab != nil {
				Text("This tab shows your most recent tab. You can't edit this.")
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
					.padding(.horizontal, 20)
					.padding(.bottom, bottomSpace)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
		}

		/// The slot's current tab is shown inverted. Picking another puts it in the slot and keeps the editor open.
		private func row(for choice: AppTab, current: AppTab) -> some View {
			let isSelected = choice == current
			return Button {
				browser.replacePin(at: slot, with: choice)
				browser.editingTab = choice
			} label: {
				// One label view whose colour changes, so the outgoing row animates too.
				label(for: choice)
					.foregroundStyle(isSelected ? Color(uiColor: .systemBackground) : Color.primary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.contentShape(.rect)
					.animation(.easeInOut(duration: 0.1), value: isSelected)
			}
			.buttonStyle(StillButtonStyle())
			.accessibilityAddTraits(isSelected ? .isSelected : [])
			.listRowBackground(
				// Material always sits underneath; the solid fill fades in and out over it.
				ZStack {
					Rectangle().fill(.ultraThinMaterial)
					Rectangle().fill(Color.primary).opacity(isSelected ? 1 : 0)
				}
				.animation(.easeInOut(duration: 0.1), value: isSelected)
			)
		}

		private func label(for choice: AppTab) -> some View {
			Label {
				Text(choice.title)
			} icon: {
				choice.icon(in: catalogue)
			}
		}
	}
#endif
