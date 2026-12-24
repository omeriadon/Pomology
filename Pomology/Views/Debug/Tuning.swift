import SwiftUI

/// The numbers that are tuned by eye, in the order the panel lists them. Each is one declaration here, and is read with
/// `Tuning.name`. Once the final values are given, write them into the code and remove their entries.
struct Tunables {
	let liftBlur = Tunable("liftCard.blur", "Lift card blur", 2, in: 0 ... 12, step: 0.5)
	let liftSpread = Tunable("liftCard.spread", "Lift card blur spread", 60, in: 10 ... 160, step: 2)
	let liftResponse = Tunable("liftCard.openResponse", "Lift card open response", 0.48, in: 0.15 ... 1.2, step: 0.01)
	let rowHighlightOpacity = Tunable("rowHighlight.opacity", "Search row highlight opacity", 0.14, in: 0.04 ... 0.4, step: 0.01)
	let rowHighlightWidth = Tunable("rowHighlight.width", "Search row highlight side padding", 8, in: 0 ... 20, step: 1)
	let rowHighlightHeight = Tunable("rowHighlight.height", "Search row highlight top and bottom padding", 6, in: 0 ... 16, step: 1)
	let rowHighlightDelay = Tunable("rowHighlight.delay", "Search row highlight delay", 0.45, in: 0 ... 1.5, step: 0.05)
	let rowHighlightHold = Tunable("rowHighlight.hold", "Search row highlight hold", 1.4, in: 0.4 ... 4, step: 0.1)
	let rowHighlightFade = Tunable("rowHighlight.fade", "Search row highlight fade", 0.35, in: 0.1 ... 1, step: 0.05)

	let allBlur = Tunable("all.blur", "All: Everything blur at the bottom", 7, in: 0 ... 20, step: 0.5)
	let allClearDistance = Tunable("all.clearDistance", "All: scroll to clear the blur", 200, in: 40 ... 500, step: 10)
	let allTileHeight = Tunable("all.tileHeight", "All: tile height", 84, in: 56 ... 110, step: 2)

	let tableTintLight = Tunable("table.tintLight", "Table highlight opacity, light", 0.4, in: 0.1 ... 1, step: 0.02)
	let tableTintDark = Tunable("table.tintDark", "Table highlight opacity, dark", 0.42, in: 0.1 ... 1, step: 0.02)
	let tableNameBlur = Tunable("table.nameBlur", "Table: blur under the names", 9, in: 0 ... 40, step: 1)
	let tableNameFade = Tunable("table.nameFade", "Table: how gradually the blur builds up", 96, in: 0 ... 140, step: 2)

	static let all = Tunables()
}

/// One number that can be tuned.
struct Tunable {
	/// Stays the same, because saved adjustments and copied lines go by it.
	let key: String
	let title: String
	let defaultValue: Double
	let range: ClosedRange<Double>
	let step: Double

	init(_ key: String, _ title: String, _ defaultValue: Double, in range: ClosedRange<Double>, step: Double) {
		self.key = key
		self.title = title
		self.defaultValue = defaultValue
		self.range = range
		self.step = step
	}
}

/// Reads a tunable number, as in `Tuning.liftBlur`. In a view's body it's observed, so the view follows the slider.
/// Release builds always get the default.
@dynamicMemberLookup
enum Tuning {
	static subscript(dynamicMember member: KeyPath<Tunables, Tunable>) -> Double {
		let tunable = Tunables.all[keyPath: member]
		#if DEBUG
			return TuningStore.shared.value(of: tunable)
		#else
			return tunable.defaultValue
		#endif
	}
}

#if DEBUG
	#if os(macOS)
		import AppKit
	#else
		import UIKit
	#endif

	extension Tunables {
		/// Every declaration above, found by reflection so that none has to be listed twice.
		static var list: [Tunable] {
			Mirror(reflecting: all).children.compactMap { $0.value as? Tunable }
		}
	}

	/// The adjusted numbers, and whether the panel is up.
	@Observable final class TuningStore {
		static let shared = TuningStore()

		/// An adjustment, with the default it was made against. A new default in the code drops it.
		private struct Adjustment: Codable {
			let value: Double
			let defaultValue: Double
		}

		private static let storageKey = "debug.tuning"

		/// Off at every launch.
		var isShown = false {
			didSet {
				if isShown != oldValue { TuningHost.shared.show(isShown) }
			}
		}

		var isCollapsed = false
		/// Where the floating panel's top right corner has been dragged to.
		var corner: CGPoint?
		/// Where the panel is in its window, so that every other touch can go through to the app.
		@ObservationIgnored var panelFrame = CGRect.zero
		private var adjustments: [String: Adjustment]

		private init() {
			let data = UserDefaults.standard.data(forKey: Self.storageKey)
			adjustments = data.flatMap { try? JSONDecoder().decode([String: Adjustment].self, from: $0) } ?? [:]
		}

		func value(of tunable: Tunable) -> Double {
			guard let adjustment = adjustments[tunable.key], adjustment.defaultValue == tunable.defaultValue else {
				return tunable.defaultValue
			}
			return adjustment.value
		}

		/// Snaps to whole steps from the default, so the default can always be reached again.
		func set(_ value: Double, for tunable: Tunable) {
			let steps = ((value - tunable.defaultValue) / tunable.step).rounded()
			let stepped = ((tunable.defaultValue + steps * tunable.step) * 1_000_000).rounded() / 1_000_000
			let snapped = min(max(stepped, tunable.range.lowerBound), tunable.range.upperBound)
			guard snapped != self.value(of: tunable) else { return }
			adjustments[tunable.key] = snapped == tunable.defaultValue ? nil : Adjustment(value: snapped, defaultValue: tunable.defaultValue)
			save()
		}

		func reset(_ tunable: Tunable) {
			adjustments[tunable.key] = nil
			save()
		}

		func resetAll() {
			adjustments = [:]
			save()
		}

		/// A line for each changed value, or nil when nothing has changed.
		func changes(in tunables: [Tunable]) -> String? {
			let lines = tunables.compactMap { tunable -> String? in
				let value = value(of: tunable)
				guard value != tunable.defaultValue else { return nil }
				return "\(tunable.key): \(Self.text(tunable.defaultValue)) -> \(Self.text(value))"
			}
			return lines.isEmpty ? nil : lines.joined(separator: "\n")
		}

		static func text(_ value: Double) -> String {
			String(format: "%g", value)
		}

		private func save() {
			UserDefaults.standard.set(try? JSONEncoder().encode(adjustments), forKey: Self.storageKey)
		}
	}

	/// The row in the debug section that turns the panel on and off.
	struct TuningPanelButton: View {
		/// Run after the panel is turned on or off.
		var action: () -> Void = {}

		var body: some View {
			Button {
				TuningStore.shared.isShown.toggle()
				action()
			} label: {
				HStack {
					Label {
						Text(verbatim: "Tuning Panel")
					} icon: {
						Image(systemName: "slider.horizontal.3")
					}
					Spacer()
					if TuningStore.shared.isShown {
						Image(systemName: "checkmark")
					}
				}
				.contentShape(.rect)
			}
			.buttonStyle(.plain)
		}
	}

	// MARK: The panel

	/// The panel, or the small button it collapses to. `drag` moves it, from its header or from the button.
	private struct TuningContent<Drag: Gesture>: View {
		let tunables: [Tunable]
		let width: CGFloat
		let maxListHeight: CGFloat
		let drag: Drag
		private let store = TuningStore.shared

		var body: some View {
			if store.isCollapsed {
				Image(systemName: "slider.horizontal.3")
					.font(.title3)
					.frame(width: 48, height: 48)
					.background(.regularMaterial, in: .circle)
					.overlay { Circle().strokeBorder(.primary.opacity(0.15)) }
					.contentShape(.circle)
					.onTapGesture { store.isCollapsed = false }
					.gesture(drag)
					.accessibilityLabel(Text(verbatim: "Show tuning panel"))
					.accessibilityAddTraits(.isButton)
			} else {
				TuningCard(tunables: tunables, maxListHeight: maxListHeight, drag: drag)
					.frame(width: width)
			}
		}
	}

	private struct TuningCard<Drag: Gesture>: View {
		let tunables: [Tunable]
		let maxListHeight: CGFloat
		let drag: Drag
		@State private var listHeight: CGFloat = 0
		/// What Copy last did.
		@State private var message: String?
		private let store = TuningStore.shared

		var body: some View {
			VStack(spacing: 0) {
				header
				Divider()
				if tunables.isEmpty {
					Text(verbatim: "Nothing is declared in Tunables.")
						.font(.footnote)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity)
						.padding(16)
				} else {
					ScrollView {
						VStack(spacing: 10) {
							ForEach(tunables, id: \.key) { TuningRow(tunable: $0) }
						}
						.padding(12)
						.onGeometryChange(for: CGFloat.self, of: \.size.height) { listHeight = $0 }
					}
					.scrollBounceBehavior(.basedOnSize)
					.frame(height: min(listHeight, maxListHeight))
					Divider()
					footer
				}
			}
			.background(.regularMaterial, in: .rect(cornerRadius: 20, style: .continuous))
			.overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.primary.opacity(0.15)) }
			.clipShape(.rect(cornerRadius: 20, style: .continuous))
		}

		private var header: some View {
			HStack(spacing: 4) {
				HStack {
					Text(verbatim: "Tuning")
						.font(.headline)
					Spacer()
				}
				.frame(height: 36)
				.contentShape(.rect)
				.gesture(drag)
				button("Collapse", symbol: "minus") { store.isCollapsed = true }
				button("Close", symbol: "xmark") { store.isShown = false }
			}
			.padding(.leading, 14)
			.padding(.trailing, 6)
			.padding(.vertical, 4)
		}

		private var footer: some View {
			VStack(spacing: 6) {
				HStack {
					Button {
						copy()
					} label: {
						Text(verbatim: "Copy")
							.frame(maxWidth: .infinity)
					}
					Button {
						store.resetAll()
						message = nil
					} label: {
						Text(verbatim: "Reset all")
							.frame(maxWidth: .infinity)
					}
				}
				.buttonStyle(.bordered)
				if let message {
					Text(verbatim: message)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			.padding(10)
		}

		private func button(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
			Button(action: action) {
				Image(systemName: symbol)
					.frame(width: 36, height: 36)
					.contentShape(.rect)
			}
			.buttonStyle(.plain)
			.accessibilityLabel(Text(verbatim: title))
		}

		private func copy() {
			guard let changes = store.changes(in: tunables) else {
				message = "Nothing has changed, so nothing was copied."
				return
			}
			#if os(macOS)
				NSPasteboard.general.clearContents()
				NSPasteboard.general.setString(changes, forType: .string)
			#else
				UIPasteboard.general.string = changes
			#endif
			message = "Copied the changed values."
		}
	}

	private struct TuningRow: View {
		let tunable: Tunable
		private let store = TuningStore.shared

		var body: some View {
			let value = store.value(of: tunable)
			VStack(spacing: 2) {
				HStack(alignment: .firstTextBaseline) {
					Text(verbatim: tunable.title)
						.font(.footnote)
					Spacer()
					Text(verbatim: TuningStore.text(value))
						.font(.footnote.monospacedDigit().bold())
				}
				HStack(spacing: 6) {
					button("Less", symbol: "minus") { store.set(value - tunable.step, for: tunable) }
						.disabled(value <= tunable.range.lowerBound)
					Slider(value: Binding { value } set: { store.set($0, for: tunable) }, in: tunable.range) {
						Text(verbatim: tunable.title)
					}
					.labelsHidden()
					button("More", symbol: "plus") { store.set(value + tunable.step, for: tunable) }
						.disabled(value >= tunable.range.upperBound)
					button("Reset", symbol: "arrow.counterclockwise") { store.reset(tunable) }
						.disabled(value == tunable.defaultValue)
				}
			}
		}

		private func button(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
			Button(action: action) {
				Image(systemName: symbol)
					.frame(width: 30, height: 30)
					.contentShape(.rect)
			}
			.buttonStyle(.borderless)
			.accessibilityLabel(Text(verbatim: "\(title), \(tunable.title)"))
		}
	}

	/// Places the panel over the whole window, at its top right until it's dragged elsewhere.
	private struct TuningFloat: View {
		var tunables = Tunables.list
		@State private var size = CGSize.zero
		@State private var dragStart: CGPoint?
		private let store = TuningStore.shared

		var body: some View {
			GeometryReader { proxy in
				let area = proxy.size
				// A narrow window has the tab bar along the bottom.
				let bottom: CGFloat = area.width < 670 ? 80 : 8
				let wanted = store.corner ?? CGPoint(x: area.width - 12, y: 56)
				let corner = CGPoint(
					x: max(min(wanted.x, area.width - 8), size.width + 8),
					y: max(min(wanted.y, area.height - bottom - size.height), 8)
				)
				TuningContent(
					tunables: tunables,
					width: max(0, min(320, area.width - 24)),
					maxListHeight: max(96, min(360, area.height * 0.4)),
					drag: DragGesture(minimumDistance: 4, coordinateSpace: .global)
						.onChanged { drag in
							let start = dragStart ?? corner
							dragStart = start
							store.corner = CGPoint(x: start.x + drag.translation.width, y: start.y + drag.translation.height)
						}
						.onEnded { _ in dragStart = nil }
				)
				.fixedSize()
				.onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
				.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { store.panelFrame = $0 }
				.offset(x: corner.x - size.width, y: corner.y)
			}
			.tint(.appAccent)
			.fontDesign(.monospaced)
		}
	}

	// MARK: Windows

	#if os(macOS)
		/// A small floating panel of its own, so it stays above every window's sheets.
		private final class TuningHost {
			static let shared = TuningHost()
			private var panel: NSPanel?

			func show(_ isShown: Bool) {
				guard isShown else {
					panel?.close()
					panel = nil
					return
				}
				let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
				panel.isReleasedWhenClosed = false
				panel.isFloatingPanel = true
				panel.hidesOnDeactivate = true
				panel.backgroundColor = .clear
				panel.isOpaque = false
				panel.hasShadow = true
				let controller = NSHostingController(rootView: TuningWindowContent())
				controller.sizingOptions = .preferredContentSize
				panel.contentViewController = controller
				panel.setContentSize(controller.view.fittingSize)
				if let window = NSApp.mainWindow ?? NSApp.keyWindow {
					panel.setFrameTopLeftPoint(NSPoint(x: window.frame.maxX - 336, y: window.frame.maxY - 64))
				} else {
					panel.center()
				}
				panel.orderFront(nil)
				self.panel = panel
			}
		}

		private struct TuningWindowContent: View {
			var body: some View {
				TuningContent(tunables: Tunables.list, width: 320, maxListHeight: 360, drag: WindowDragGesture())
					.allowsWindowActivationEvents(true)
					.fixedSize()
					.tint(.appAccent)
					.fontDesign(.monospaced)
			}
		}
	#else
		/// A window above the pages, their sheets and the tab bar's own window. Touches outside the panel go through it.
		private final class TuningHost {
			static let shared = TuningHost()
			private var window: TuningWindow?

			func show(_ isShown: Bool) {
				guard isShown else {
					window?.isHidden = true
					window = nil
					return
				}
				let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
				guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
				let window = TuningWindow(windowScene: scene)
				window.windowLevel = .normal + 2
				window.backgroundColor = .clear
				let controller = UIHostingController(rootView: TuningFloat())
				controller.view.backgroundColor = .clear
				window.rootViewController = controller
				window.isHidden = false
				self.window = window
			}
		}

		private final class TuningWindow: UIWindow {
			override func point(inside point: CGPoint, with _: UIEvent?) -> Bool {
				TuningStore.shared.panelFrame.contains(point)
			}
		}
	#endif

	// MARK: Previews

	private struct TuningPreviewPage: View {
		var tunables = Tunables.list

		var body: some View {
			List(1 ... 16, id: \.self) { row in
				Label {
					Text(verbatim: "Sample row \(row)")
				} icon: {
					Image(systemName: "iphone")
				}
			}
			.overlay { TuningFloat(tunables: tunables) }
		}
	}

	#Preview("Phone, light", traits: .fixedLayout(width: 393, height: 750)) {
		TuningPreviewPage()
			.preferredColorScheme(.light)
	}

	#Preview("Phone, dark", traits: .fixedLayout(width: 393, height: 750)) {
		TuningPreviewPage()
			.preferredColorScheme(.dark)
	}

	#Preview("Mac, light", traits: .fixedLayout(width: 1100, height: 720)) {
		TuningPreviewPage()
			.preferredColorScheme(.light)
	}

	#Preview("Mac, dark", traits: .fixedLayout(width: 1100, height: 720)) {
		TuningPreviewPage()
			.preferredColorScheme(.dark)
	}

	#Preview("Nothing declared", traits: .fixedLayout(width: 393, height: 400)) {
		TuningPreviewPage(tunables: [])
	}
#endif
