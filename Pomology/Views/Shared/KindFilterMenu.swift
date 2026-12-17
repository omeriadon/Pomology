import SwiftUI

/// Picks which kinds a list shows. Several can be picked at once, and none picked shows them all.
/// Give it a toolbar item of its own, with a spacer between it and its neighbours, so the fill has a whole circle.
struct KindFilterMenu<Kind: Hashable>: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	/// The heading over the choices, such as "Kind" or "Platform".
	let heading: String
	let kinds: [Kind]
	let title: (Kind) -> String
	@Binding var selection: Set<Kind>

	private var isFiltering: Bool { !selection.isEmpty }

	var body: some View {
		#if os(iOS)
			Menu { choices } label: { label }
				.menuActionDismissBehavior(.disabled)
				.buttonBorderShape(.circle)
		#else
			// The Mac closes the menu on every pick, so the style is free to change.
			if isFiltering {
				Menu { choices } label: { Label("Filter", systemImage: Self.symbol) }
					.buttonStyle(.glassProminent)
					.buttonBorderShape(.circle)
					.accessibilityValue("On")
			} else {
				Menu { choices } label: { Label("Filter", systemImage: Self.symbol) }
					.buttonBorderShape(.circle)
			}
		#endif
	}

	private static var symbol: String { "line.3.horizontal.decrease" }

	@ViewBuilder private var choices: some View {
		Section(heading) {
			ForEach(kinds, id: \.self) { kind in
				Toggle(title(kind), isOn: membership(of: kind))
			}
		}
		// Always here, so the first pick doesn't change the shape of the open menu.
		Section {
			Button("Clear Filters", systemImage: "xmark", role: .destructive) { selection = [] }
				.disabled(!isFiltering)
		}
	}

	#if os(iOS)
		/// The VStack keeps this one view to the toolbar. Changing a plain symbol or the button's style makes the
		/// toolbar replace the button, which shuts the menu while it's open.
		private var label: some View {
			VStack {
				Image(systemName: Self.symbol)
					.foregroundStyle(isFiltering ? Color(uiColor: .systemBackground) : Color.primary)
			}
			// The symbol is wider than most, which would stretch the toolbar's circle. It draws past this frame instead.
			.frame(width: 20, height: 20)
			.background {
				// As big as the toolbar's own glass circle, without making the button any bigger.
				Circle()
					.fill(Color.primary)
					.frame(width: 44, height: 44)
					.opacity(isFiltering ? 1 : 0)
			}
			.animation(reduceMotion ? nil : .smooth(duration: 0.25), value: isFiltering)
			.accessibilityElement()
			.accessibilityLabel("Filter")
			.accessibilityValue(isFiltering ? "On" : "Off")
		}
	#endif

	private func membership(of kind: Kind) -> Binding<Bool> {
		Binding {
			selection.contains(kind)
		} set: { isOn in
			if isOn { selection.insert(kind) } else { selection.remove(kind) }
		}
	}
}
