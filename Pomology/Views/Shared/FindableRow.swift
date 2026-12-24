import SwiftUI

extension EnvironmentValues {
	/// The row search has just gone to, lit for a moment.
	@Entry var highlightedRow: AppRow?
}

extension View {
	/// A row that search can scroll to and highlight.
	func findable(_ row: AppRow) -> some View {
		modifier(FindableRowModifier(row: row))
	}

	/// Scrolls this form or list to a row asked for by search. `screen` is `nil` for About.
	/// `prepare` runs first, to open anything the row is folded inside.
	func revealsRows(on screen: SettingsScreen?, prepare: @escaping (AppRow) -> Void = { _ in }) -> some View {
		modifier(RevealsRowsModifier(screen: screen, prepare: prepare))
	}
}

private struct FindableRowModifier: ViewModifier {
	@Environment(\.highlightedRow) private var highlightedRow
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	let row: AppRow

	func body(content: Content) -> some View {
		let isLit = highlightedRow == row
		content
			.frame(maxWidth: .infinity, alignment: .leading)
			.background {
				RoundedRectangle(cornerRadius: 8, style: .continuous)
					.fill(Color.appAccent.opacity(isLit ? Tuning.rowHighlightOpacity : 0))
					.padding(.horizontal, -Tuning.rowHighlightWidth)
					.padding(.vertical, -Tuning.rowHighlightHeight)
			}
			.animation(reduceMotion ? nil : .smooth(duration: Tuning.rowHighlightFade), value: isLit)
			.id(row)
	}
}

private struct RevealsRowsModifier: ViewModifier {
	/// Optional, as Downloads is also shown in places with no navigation.
	@Environment(Browser.self) private var browser: Browser?
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var highlighted: AppRow?
	@State private var task: Task<Void, Never>?
	let screen: SettingsScreen?
	let prepare: (AppRow) -> Void

	func body(content: Content) -> some View {
		ScrollViewReader { proxy in
			content
				.environment(\.highlightedRow, highlighted)
				.onChange(of: browser?.requestedRow, initial: true) {
					reveal(with: proxy)
				}
				.onDisappear {
					task?.cancel()
					highlighted = nil
				}
		}
	}

	private func reveal(with proxy: ScrollViewProxy) {
		guard let browser, let row = browser.requestedRow, row.screen == screen else { return }
		browser.requestedRow = nil
		prepare(row)
		task?.cancel()
		task = Task {
			// The page has to finish arriving, and anything folded has to open, before the row can be scrolled to.
			try? await Task.sleep(for: .seconds(Tuning.rowHighlightDelay))
			guard !Task.isCancelled else { return }
			withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
				proxy.scrollTo(row, anchor: .center)
			}
			highlighted = row
			try? await Task.sleep(for: .seconds(Tuning.rowHighlightHold))
			guard !Task.isCancelled else { return }
			highlighted = nil
		}
	}
}
