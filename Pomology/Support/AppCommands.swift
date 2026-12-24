import Defaults
import SwiftUI

/// What a window tells the menu bar, so a command acts on the window that's in front.
extension FocusedValues {
	/// Puts the cursor in the window's search field.
	@Entry var searchFocus: FocusState<Bool>.Binding?
	/// The device a window is showing.
	@Entry var openDevice: Device?
	/// Set by a window that shows the devices list, table or comparison.
	@Entry var showsDevices: Bool?
	/// Set by a main window, the only kind that moves around the sidebar and has back and forward.
	@Entry var mainCatalogue: Catalogue?
	/// Set by a comparison that can be saved.
	@Entry var saveComparison: SaveComparisonCommand?
}

/// Saving the comparison on screen, or editing it if it's already saved.
struct SaveComparisonCommand {
	let isSaved: Bool
	let perform: () -> Void
}

private struct SearchFocusModifier: ViewModifier {
	@FocusState private var isFocused: Bool

	func body(content: Content) -> some View {
		content
			.searchFocused($isFocused)
			.focusedSceneValue(\.searchFocus, $isFocused)
	}
}

extension View {
	/// Lets Find in the menu bar focus this view's search field. Goes after `searchable`.
	func commandsSearchFocus() -> some View {
		modifier(SearchFocusModifier())
	}

	/// Tells the menu bar which device this window is showing.
	func showsDeviceForCommands(_ device: Device) -> some View {
		focusedSceneValue(\.openDevice, device)
	}

	/// Tells the menu bar this window has the list, table and comparison to switch between.
	func showsDevicesForCommands() -> some View {
		focusedSceneValue(\.showsDevices, true)
	}
}

/// The menu bar. On iPad it shows when a keyboard is attached or the menu is held down.
struct AppCommands: Commands {
	let browser: Browser
	let library: SavedLibrary
	@Environment(\.openWindow) private var openWindow
	@Environment(\.supportsMultipleWindows) private var supportsMultipleWindows
	@Default(.devicesMode) private var mode
	@Default(.specVisibilityMode) private var specVisibilityMode
	@Default(.differencesOnly) private var differencesOnly
	@FocusedValue(\.searchFocus) private var searchFocus
	@FocusedValue(\.openDevice) private var device
	@FocusedValue(\.showsDevices) private var showsDevices
	@FocusedValue(\.mainCatalogue) private var mainCatalogue
	@FocusedValue(\.saveComparison) private var saveComparison

	var body: some Commands {
		saveCommands
		windowCommands
		findCommands
		viewCommands
		goMenu
		utilitiesCommand
		#if DEBUG
			debugMenu
		#endif
	}

	#if DEBUG
		/// The Mac has no page listing the debug screens, so the tuning panel is turned on from here.
		private var debugMenu: some Commands {
			CommandMenu(Text(verbatim: "Debug")) {
				Toggle(isOn: Binding { TuningStore.shared.isShown } set: { TuningStore.shared.isShown = $0 }) {
					Text(verbatim: "Tuning Panel")
				}
				.keyboardShortcut("t", modifiers: [.control, .option, .command])
			}
		}
	#endif

	@CommandsBuilder private var saveCommands: some Commands {
		CommandGroup(after: .saveItem) {
			Button(saveComparison?.isSaved == true ? "Edit Saved Comparison" : "Save Comparison") {
				saveComparison?.perform()
			}
			.keyboardShortcut("s")
			.disabled(saveComparison == nil)
		}
	}

	@CommandsBuilder private var windowCommands: some Commands {
		CommandGroup(after: .newItem) {
			Button("Open in New Window") {
				if let device { openWindow(id: "page", value: Route.device(device.id)) }
			}
			.keyboardShortcut("o")
			.disabled(device == nil || !supportsMultipleWindows)

			Button(bookmarkTitle) {
				if let device { library.toggleBookmark(for: device) }
			}
			.keyboardShortcut("d")
			.disabled(device == nil)
		}
	}

	@CommandsBuilder private var findCommands: some Commands {
		CommandGroup(after: .textEditing) {
			Button("Find…") {
				searchFocus?.wrappedValue = true
			}
			.keyboardShortcut("f")
			.disabled(searchFocus == nil)

			Button("Spec Finder") { openUtility(.specFinder) }
				.keyboardShortcut("f", modifiers: [.shift, .command])
				.disabled(!canOpenUtilities)
		}
	}

	@CommandsBuilder private var viewCommands: some Commands {
		CommandGroup(before: .toolbar) {
			modeToggle(.list, key: "1")
			modeToggle(.table, key: "2")
			modeToggle(.compare, key: "3")
			Divider()
			Toggle("Show Advanced Specs", isOn: $specVisibilityMode.isAdvanced)
				.keyboardShortcut("a", modifiers: [.shift, .command])
				.disabled(showsDevices == nil && device == nil)
			Toggle("Only Show Differences", isOn: $differencesOnly)
				.keyboardShortcut("d", modifiers: [.shift, .command])
				.disabled(showsDevices == nil || mode != .compare)
			Divider()
		}
	}

	@CommandsBuilder private var goMenu: some Commands {
		CommandMenu("Go") {
			Group {
				goHistoryButtons
				Divider()
				// Everything in the sidebar, in the same groups and order.
				ForEach(MenuGroup.all(in: mainCatalogue ?? .bundled)) { group in
					goSection(group)
				}
			}
			// Menus leave the symbols out unless they're asked for.
			.labelStyle(.titleAndIcon)
		}
	}

	@CommandsBuilder private var utilitiesCommand: some Commands {
		CommandGroup(after: .windowArrangement) {
			Button("Utilities") { openUtilities() }
				.keyboardShortcut("u", modifiers: [.shift, .command])
				.disabled(!canOpenUtilities)
		}
	}

	@ViewBuilder private var goHistoryButtons: some View {
		Button("Back", systemImage: "chevron.backward") { browser.goBack() }
			.keyboardShortcut("[")
			.disabled(mainCatalogue == nil || !browser.canGoBack)
		Button("Forward", systemImage: "chevron.forward") { browser.goForward() }
			.keyboardShortcut("]")
			.disabled(mainCatalogue == nil || !browser.canGoForward)
	}

	private func goSection(_ group: MenuGroup) -> some View {
		Section(group.title) {
			if group.kind == .utilities {
				Menu(AppTab.utilities.title, systemImage: "wrench.and.screwdriver") {
					ForEach(UtilityKind.allCases) { kind in
						Button(kind.title, systemImage: kind.symbol) { openUtility(kind) }
					}
					.labelStyle(.titleAndIcon)
				}
				.disabled(!canOpenUtilities)
			} else {
				ForEach(group.places) { place in
					goItem(place)
				}
			}
		}
	}

	@ViewBuilder private func goItem(_ place: MenuPlace) -> some View {
		switch place {
			case let .item(.devices(category)):
				go(place.title, Image(systemName: category.symbol)) { browser.showDevices(category) }
			case let .item(.chips(kind)):
				go(place.title, Image(systemName: kind.symbol)) { browser.showChips(kind) }
			case let .item(.collection(section)):
				go(place.title, Image(systemName: section.symbol)) { browser.showCollection(section) }
			#if os(macOS)
				// These have windows of their own on the Mac.
				case .item(.tab(.settings)):
					SettingsLink { Label(place.title, systemImage: "gearshape") }
				case .item(.tab(.about)):
					Button(place.title, systemImage: "info.circle") { openWindow(id: "about") }
			#endif
			case let .item(.tab(tab)):
				if case let .accessory(kind) = tab {
					go(place.title, kind.menuImage, to: tab)
				} else {
					go(place.title, tab.icon(in: mainCatalogue ?? .bundled), to: tab)
				}
			case .utility, .utilities:
				EmptyView()
		}
	}

	private var bookmarkTitle: String {
		guard let device else { return "Bookmark" }
		return library.isBookmarked(device) ? "Remove Bookmark" : "Bookmark"
	}

	/// The Mac has a window of its own for utilities. Elsewhere they're a page of the main window.
	private var canOpenUtilities: Bool {
		#if os(macOS)
			true
		#else
			mainCatalogue != nil
		#endif
	}

	private func modeToggle(_ option: DevicesMode, key: KeyEquivalent) -> some View {
		Toggle(option.title, isOn: Binding { mode == option } set: { _ in mode = option })
			.keyboardShortcut(key, modifiers: [.control, .command])
			.disabled(showsDevices == nil)
	}

	private func go(_ title: String, _ icon: some View, to tab: AppTab) -> some View {
		go(title, icon) { browser.reveal(tab) }
	}

	private func go(_ title: String, _ icon: some View, open: @escaping () -> Void) -> some View {
		Button(action: open) {
			Label { Text(title) } icon: { icon }
		}
		.disabled(mainCatalogue == nil)
	}

	private func openUtilities() {
		#if os(macOS)
			openWindow(id: "utilities")
		#else
			browser.reveal(.utilities)
		#endif
	}

	private func openUtility(_ kind: UtilityKind) {
		#if os(macOS)
			browser.requestedUtility = kind
			openWindow(id: "utilities")
		#else
			guard let mainCatalogue else { return }
			browser.reveal(.utilities)
			browser.path(for: .utilities).wrappedValue = [.utility(kind)]
			browser.open(Route.utility(kind), in: mainCatalogue)
		#endif
	}
}
