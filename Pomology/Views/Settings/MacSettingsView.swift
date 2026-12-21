import SwiftUI

#if os(macOS)
	/// Has its own tab bar, as the system's colours the picked tab blue.
	struct MacSettingsView: View {
		@State private var tab = SettingsTab.general
		@State private var showsSpecVisibility = false

		var body: some View {
			Form {
				switch tab {
					case .general:
						GeneralSettingsSection()
						CatalogueSettingsSection()
						NotificationsSettingsSection()
						ListsSettingsSection()
						ClearBookmarksSection()
						#if DEBUG
							SpotlightDebugSection()
						#endif
				case .devicePages:
						DevicePagesSettingsSection {
							showsSpecVisibility = true
						}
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
			.sheet(isPresented: $showsSpecVisibility) {
				NavigationStack {
					SpecVisibilityView(showsDismiss: true)
				}
				.frame(minWidth: 540, minHeight: 620)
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

		private var isPicked: Bool {
			tab == selection
		}

		private var foregroundStyle: AnyShapeStyle {
			guard isPicked else { return AnyShapeStyle(.secondary) }
			// Glass loses its tint in a window that's in the background, so the text goes back to normal with it.
			return AnyShapeStyle(appearsActive ? colorScheme.opposite.ink : colorScheme.ink)
		}

		var body: some View {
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
				.foregroundStyle(foregroundStyle)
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
