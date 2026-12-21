import SwiftUI

/// The checkable rows of a menu. Only redrawn when the ticked one changes, which is left until the menu has closed:
/// redrawing rows while it's closing makes them flash.
struct MenuChoices<Option: Hashable>: View, Equatable {
	let options: [Option]
	let checked: Option
	let title: (Option) -> String
	var symbol: ((Option) -> String)?
	let choose: (Option) -> Void

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.checked == rhs.checked && lhs.options == rhs.options
	}

	var body: some View {
		ForEach(options, id: \.self) { option in
			Toggle(isOn: Binding {
				option == checked
			} set: { _ in
				choose(option)
			}) {
				if let symbol {
					Label(title(option), systemImage: symbol(option))
				} else {
					Text(title(option))
				}
			}
		}
	}
}

extension View {
	/// Copies `value` across once a menu has had time to close.
	func followingAfterMenuCloses<Value: Equatable>(_ value: Value, into copy: Binding<Value>) -> some View {
		task(id: value) {
			try? await Task.sleep(for: .milliseconds(350))
			guard !Task.isCancelled else { return }
			copy.wrappedValue = value
		}
	}
}
