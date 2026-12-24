import SwiftUI

/// A list that highlights a row the moment it's picked, and opens its page just after.
///
/// Making a page takes longer than a frame. If both happened at once, the highlight would wait for the page and the
/// click would feel stuck. Moving through rows quickly, as when holding an arrow key, only opens the one you stop on.
struct PromptList<Value: Hashable, Rows: View>: View {
	/// The highlighted row. Ahead of `selection` until the page opens.
	@State private var picked: Value?
	@State private var opening: Task<Void, Never>?
	@State private var lastPick: ContinuousClock.Instant?
	private let selection: Binding<Value?>
	private let rows: Rows

	/// Rows take part by calling `pickable(_:)`.
	init(selection: Binding<Value?>, @ViewBuilder rows: () -> Rows) {
		self.selection = selection
		self.rows = rows()
		_picked = State(initialValue: selection.wrappedValue)
	}

	var body: some View {
		List(selection: Binding { picked } set: { pick($0) }) {
			rows
		}
		.environment(\.pickedRow, picked.map { AnyHashable($0) })
		// Back, forward and links change the page without touching the list.
		.onChange(of: selection.wrappedValue) { _, opened in
			if opening == nil, picked != opened { picked = opened }
		}
		.onDisappear {
			opening?.cancel()
			opening = nil
		}
	}

	private func pick(_ value: Value?) {
		// Clicking the empty space under the rows picks nothing. Keep the page that's open.
		guard let value, value != picked else { return }
		let now = ContinuousClock.now
		let isHurrying = lastPick.map { now - $0 < .milliseconds(150) } ?? false
		lastPick = now
		picked = value
		opening?.cancel()
		opening = Task {
			// One frame, to get the highlight on screen. Longer mid-flurry, to see whether another pick follows.
			try? await Task.sleep(for: .milliseconds(isHurrying ? 120 : 16))
			guard !Task.isCancelled else { return }
			opening = nil
			selection.wrappedValue = value
		}
	}
}

extension EnvironmentValues {
	/// The highlighted row of the list this is in.
	@Entry var pickedRow: AnyHashable?
	/// The window's own appearance, on a picked row that's showing the opposite. Nil everywhere else.
	@Entry var windowColorScheme: ColorScheme?
}

extension View {
	/// Makes this a row of a `PromptList` that opens `value`.
	func pickable(_ value: some Hashable) -> some View {
		modifier(OpensInNewWindowModifier(route: value as? Route, section: value as? SidebarDestination ?? (value as? SidebarRowID)?.destination))
			.modifier(PickedRowModifier(value: AnyHashable(value)))
			.tag(value)
	}

	/// The same, for rows that are only sometimes in a `PromptList`.
	@ViewBuilder func pickable(_ value: some Hashable, enabled: Bool) -> some View {
		if enabled { pickable(value) } else { self }
	}
}

/// Double-clicking a device, part or system opens it in a window of its own, where there can be more than one.
private struct OpensInNewWindowModifier: ViewModifier {
	@Environment(\.openWindow) private var openWindow
	@Environment(\.supportsMultipleWindows) private var supportsMultipleWindows
	let route: Route?
	/// A sidebar item. On the Mac, double-clicking it opens that section in a window of its own.
	let section: SidebarDestination?

	func body(content: Content) -> some View {
		if let route, supportsMultipleWindows {
			switch route {
				case .device, .part, .system:
					content
						.frame(maxWidth: .infinity, alignment: .leading)
						.contentShape(.rect)
						.simultaneousGesture(TapGesture(count: 2).onEnded {
							openWindow(id: "page", value: route)
						})
				default:
					content
			}
		} else if let section, Self.opensSections {
			content
				.frame(maxWidth: .infinity, alignment: .leading)
				.contentShape(.rect)
				.simultaneousGesture(TapGesture(count: 2).onEnded {
					openWindow(id: "section", value: section)
				})
		} else {
			content
		}
	}

	private static var opensSections: Bool {
		#if os(macOS)
			true
		#else
			false
		#endif
	}
}

/// Fills the picked row with the accent, and shows what's on it in the opposite appearance. White in dark mode is a
/// little piece of light mode, so the text and symbols on it match. `SystemIcon` keeps to the window's appearance.
///
/// It's drawn here because the system's highlight turns grey once another column has the focus.
private struct PickedRowModifier: ViewModifier {
	@Environment(\.pickedRow) private var pickedRow
	@Environment(\.colorScheme) private var scheme
	@Environment(\.backgroundMaterial) private var material
	let value: AnyHashable

	func body(content: Content) -> some View {
		let isPicked = pickedRow == value
		content
			// The focused column's highlight turns text white whatever the appearance, so this sets the colour itself.
			.foregroundStyle(isPicked ? AnyShapeStyle(scheme.opposite.ink) : AnyShapeStyle(.foreground))
			// Solid, so nothing on it should blend with the window's material.
			.environment(\.backgroundMaterial, isPicked ? nil : material)
			.environment(\.windowColorScheme, isPicked ? scheme : nil)
			.environment(\.colorScheme, isPicked ? scheme.opposite : scheme)
			.listRowBackground(
				RoundedRectangle(cornerRadius: 8, style: .continuous)
					.fill(isPicked ? Color.appAccent : .clear)
				#if os(macOS)
					.padding(.horizontal, 10)
				#endif
			)
	}
}

extension ColorScheme {
	var opposite: ColorScheme { self == .dark ? .light : .dark }
	/// The colour of plain text in this appearance.
	var ink: Color { self == .dark ? .white : .black }
}
