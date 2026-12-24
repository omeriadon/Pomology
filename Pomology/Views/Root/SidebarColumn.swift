import SwiftUI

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
	private var selection: Binding<SidebarDestination?> {
		Binding {
			browser.sidebarSelection
		} set: { destination in
			guard let destination else { return }
			browser.select(destination, in: catalogue, library: library)
		}
	}

	var body: some View {
		PromptList(selection: selection) {
			Section {
				SidebarItem(title: "Search", destination: .search) { Image(systemName: "magnifyingglass") }
			}
			devicesSection
			catalogueSection
			accessoriesSection
			librarySection
			SidebarMoreSection()
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		#if os(iOS)
			.toolbarTitleView("Pomology")
		#endif
			.navigationSplitViewColumnWidth(Self.width)
	}

	private var devicesSection: some View {
		Section("Devices") {
			ForEach(DeviceCategory.allCases) { category in
				SidebarItem(title: category.title, destination: .category(category)) {
					Image(systemName: category.symbol)
				}
			}
		}
	}

	private var catalogueSection: some View {
		Section("Catalogue") {
			SidebarItem(title: "Software", destination: .software) { Image(systemName: "square.stack.3d.up") }
			SidebarItem(title: "Chips", destination: .chips) { Image(systemName: "cpu") }
			SidebarItem(title: Part.Kind.legacy.title, destination: .accessory(.legacy)) { Part.Kind.legacy.icon }
		}
	}

	private var accessoriesSection: some View {
		Section("Accessories") {
			ForEach(Part.Kind.visibleAccessoryKinds(in: catalogue)) { kind in
				SidebarItem(title: kind.title, destination: .accessory(kind)) { kind.icon }
			}
		}
	}

	private var librarySection: some View {
		Section("Library") {
			ForEach(CollectionSection.allCases) { section in
				SidebarItem(title: section.title, destination: .collection(section)) {
					Image(systemName: section.symbol)
				}
			}
		}
	}
}

private struct SidebarMoreSection: View {
	#if os(macOS)
		@Environment(\.openWindow) private var openWindow
	#endif

	var body: some View {
		// The Mac has Settings and About in its menu bar, so its More section has only these.
		#if os(macOS)
			Section("More") {
				SidebarItem(title: "Apple Events", destination: .events) { Image(custom: AppTab.eventsSymbol) }
				SidebarItem(title: "Beta Timelines", destination: .betas) { Image(systemName: AppTab.betasSymbol) }
				SidebarItem(title: "Glossary", destination: .glossary) { Image(systemName: "character.book.closed") }
				SidebarItem(title: "Apple Leadership", destination: .leadership) { Image(systemName: "person.3") }
				SidebarItem(title: "Services", destination: .services) { Image(systemName: AppTab.servicesSymbol) }
				if AppTab.wallpapers.isOffered {
					SidebarItem(title: "Wallpapers", destination: .wallpapers) { Image(systemName: "photo.on.rectangle.angled") }
				}
				if AppTab.environments.isOffered {
					SidebarItem(title: "Environments", destination: .environments) { Image(systemName: AppTab.environmentsSymbol) }
				}
				// Utilities live in a window of their own, not in this one.
				Button {
					openWindow(id: "utilities")
				} label: {
					Label {
						Text("Utilities")
					} icon: {
						// The sidebar greys a plain button's icon, unlike its rows'.
						Image(systemName: "wrench.and.screwdriver").foregroundStyle(Color.primary)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.contentShape(.rect)
				}
				.buttonStyle(.plain)
			}
		#else
			Section("More") {
				SidebarItem(title: "More", destination: .more) { Image(systemName: "ellipsis") }
			}
		#endif
	}
}

private struct SidebarItem<Icon: View>: View {
	let title: String
	let destination: SidebarDestination
	@ViewBuilder let icon: () -> Icon

	var body: some View {
		SidebarRow(title: title, destination: destination, icon: icon())
			.pickable(destination)
	}
}

/// A sidebar item. The system tints the icons, so the open one sets its colours itself to stay readable on the accent.
private struct SidebarRow<Icon: View>: View {
	@Environment(\.pickedRow) private var pickedRow
	/// The opposite of the window's for the open item.
	@Environment(\.colorScheme) private var scheme
	let title: String
	let destination: SidebarDestination
	let icon: Icon

	var body: some View {
		let ink = pickedRow == AnyHashable(destination) ? AnyShapeStyle(scheme.ink) : AnyShapeStyle(.foreground)
		Label {
			Text(title).foregroundStyle(ink)
		} icon: {
			icon.foregroundStyle(ink)
		}
	}
}
