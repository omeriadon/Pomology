import SwiftData
import SwiftUI

/// One row of the sidebar. The classes of chip are lists of the one Chips destination, so each is a row of its own.
nonisolated enum SidebarRowID: Hashable {
	case destination(SidebarDestination)
	case chips(Part.Kind)

	var destination: SidebarDestination {
		switch self {
			case let .destination(destination): destination
			case .chips: .chips
		}
	}
}

struct SidebarColumn: View {
	// Back and forward have to fit above it. When they don't, the Mac moves them to the next column.
	#if os(macOS)
		static let width: CGFloat = 182
	#else
		static let width: CGFloat = 225
	#endif

	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Environment(SavedLibrary.self) private var library

	/// Picks the page beside the list at the same time, so a click draws the window once.
	private var selection: Binding<SidebarRowID?> {
		Binding {
			switch browser.sidebarSelection {
				// With every class shown, or several, it's the first row.
				case .chips: .chips(browser.chipKinds.count == 1 ? browser.chipKinds.first ?? .chip : .chip)
				case let destination?: .destination(destination)
				case nil: nil
			}
		} set: { row in
			guard let row else { return }
			if case let .chips(kind) = row { browser.chipKinds = [kind] }
			browser.select(row.destination, in: catalogue, library: library)
		}
	}

	var body: some View {
		PromptList(selection: selection) {
			Section {
				SidebarItem(title: "Search", id: .destination(.search)) { Image(systemName: "magnifyingglass") }
				// The Mac turns the tuning panel on from its menu bar, and has no page of debug screens.
				#if DEBUG && !os(macOS)
					SidebarItem(title: "Debug", id: .destination(.debug)) { Image(systemName: "ladybug") }
				#endif
			}
			ForEach(MenuGroup.all(in: catalogue)) { group in
				Section(group.title) {
					ForEach(group.places) { place in
						row(for: place)
					}
				}
			}
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		#if os(iOS)
			.toolbarTitleView("Pomology")
		#endif
			.navigationSplitViewColumnWidth(Self.width)
	}

	@ViewBuilder private func row(for place: MenuPlace) -> some View {
		switch place {
			// Utilities are one row, not one for each.
			case .utility:
				EmptyView()
			case .utilities:
				#if os(macOS)
					// Utilities live in a window of their own, not in this one.
					SidebarUtilitiesButton(title: place.title)
				#else
					item(for: place, id: .destination(.utilities))
				#endif
			case let .item(recent):
				switch recent {
					case let .devices(category):
						item(for: place, id: .destination(.category(category)))
					case let .chips(kind):
						item(for: place, id: .chips(kind))
					case let .collection(section):
						item(for: place, id: .destination(.collection(section)))
					case let .tab(tab):
						if let destination = destination(for: tab) {
							item(for: place, id: .destination(destination))
						}
				}
		}
	}

	private func item(for place: MenuPlace, id: SidebarRowID) -> some View {
		SidebarItem(title: place.title, id: id) { place.icon(in: catalogue) }
	}

	private func destination(for tab: AppTab) -> SidebarDestination? {
		switch tab {
			case .software: .software
			case let .accessory(kind): .accessory(kind)
			case .events: .events
			case .betas: .betas
			case .glossary: .glossary
			case .leadership: .leadership
			case .services: .services
			case .wallpapers: .wallpapers
			case .environments: .environments
			#if os(macOS)
				// The Mac has these in its menu bar.
				case .settings, .about: nil
			#else
				case .settings: .settings
				case .about: .about
			#endif
			case .devices, .chips, .collection, .utilities, .search: nil
		}
	}
}

#if os(macOS)
	private struct SidebarUtilitiesButton: View {
		@Environment(\.openWindow) private var openWindow
		let title: String

		var body: some View {
			Button {
				openWindow(id: "utilities")
			} label: {
				Label {
					Text(title)
				} icon: {
					// The sidebar greys a plain button's icon, unlike its rows'.
					Image(systemName: "wrench.and.screwdriver").foregroundStyle(Color.primary)
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				.contentShape(.rect)
			}
			.buttonStyle(.plain)
		}
	}
#endif

private struct SidebarItem<Icon: View>: View {
	let title: String
	let id: SidebarRowID
	@ViewBuilder let icon: () -> Icon

	var body: some View {
		SidebarRow(title: title, id: id, icon: icon())
			.pickable(id)
	}
}

/// A sidebar item. The system tints the icons, so the open one sets its colours itself to stay readable on the accent.
private struct SidebarRow<Icon: View>: View {
	@Environment(\.pickedRow) private var pickedRow
	/// The opposite of the window's for the open item.
	@Environment(\.colorScheme) private var scheme
	let title: String
	let id: SidebarRowID
	let icon: Icon

	var body: some View {
		let ink = pickedRow == AnyHashable(id) ? AnyShapeStyle(scheme.ink) : AnyShapeStyle(.foreground)
		Label {
			Text(title).foregroundStyle(ink)
		} icon: {
			icon.foregroundStyle(ink)
		}
	}
}

#Preview("Sidebar", traits: .fixedLayout(width: 250, height: 1900)) {
	SidebarColumnPreview()
}

#Preview("Sidebar, dark", traits: .fixedLayout(width: 250, height: 1900)) {
	SidebarColumnPreview()
		.preferredColorScheme(.dark)
}

private struct SidebarColumnPreview: View {
	@State private var browser = Browser()
	@State private var library = SavedLibrary(context: PomologyStore.container.mainContext)

	var body: some View {
		SidebarColumn()
			.windowStyle()
			.environment(browser)
			.environment(library)
	}
}
