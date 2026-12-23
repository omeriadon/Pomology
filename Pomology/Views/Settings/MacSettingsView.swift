import SwiftUI

#if os(macOS)
	/// Has its own tab bar, as the system's colours the picked tab blue.
	struct MacSettingsView: View {
		@State private var tab = SettingsTab.general

		var body: some View {
			Group {
				switch tab {
					case .general:
						Form {
							GeneralSettingsSection()
							ClearBookmarksSection()
							#if DEBUG
								SpotlightDebugSection()
							#endif
						}
						.formStyle(.grouped)
						.scrollContentBackground(.hidden)
						.scrollEdgeEffectStyle(.soft, for: .all)
				case .notifications:
						NotificationsSettingsView()
				case .downloads:
						CatalogueDownloadsView()
				case .visibleSpecs:
						SpecVisibilityView()
				case .lists:
						Form {
							ListsSettingsSection()
						}
						.formStyle(.grouped)
						.scrollContentBackground(.hidden)
						.scrollEdgeEffectStyle(.soft, for: .all)
				}
			}
			// A fresh view for each tab, so it starts at the top.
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
			.frame(width: 560, height: 600)
		}
	}

	private enum SettingsTab: CaseIterable, Identifiable {
		case general, notifications, downloads, visibleSpecs, lists

		var id: Self { self }
		var title: String {
			switch self {
				case .general: String(localized: "General")
				case .notifications: String(localized: "Notifications")
				case .downloads: String(localized: "Downloads")
				case .visibleSpecs: String(localized: "Visible Specs")
				case .lists: String(localized: "Lists")
			}
		}

		var symbol: String {
			switch self {
				case .general: "gearshape"
				case .notifications: "bell"
				case .downloads: "square.and.arrow.down"
				case .visibleSpecs: "eye"
				case .lists: "list.bullet"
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
