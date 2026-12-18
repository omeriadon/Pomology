#if os(macOS)
	import AppKit
	import SwiftUI

	extension View {
		/// Folds away the split view column this is in, leaving its toolbar buttons where they are.
		///
		/// SwiftUI can't hide a middle column. The alternative, a second split view with one column fewer, means making
		/// the whole window again on every switch, which takes seconds.
		func foldsColumn(_ isFolded: Bool, minimumWidth: CGFloat) -> some View {
			background { ColumnFold(isFolded: isFolded, minimumWidth: minimumWidth).accessibilityHidden(true) }
		}

		/// Keeps the sidebar this is in open, at exactly this width. Without this, taking away its toggle still leaves
		/// dragging it shut, and then there's no way to get it back.
		func staysOpen(width: CGFloat) -> some View {
			background { SidebarLock(width: width).accessibilityHidden(true) }
		}

		/// Takes away the glass panel AppKit puts the sidebar in, so the sidebar sits straight on the window's material.
		func removesSidebarBackground() -> some View {
			background { SidebarBackgroundRemover().accessibilityHidden(true) }
		}
	}

	private struct SidebarBackgroundRemover: NSViewRepresentable {
		func makeNSView(context _: Context) -> SidebarBackgroundRemoverView { SidebarBackgroundRemoverView() }

		func updateNSView(_ view: SidebarBackgroundRemoverView, context _: Context) {
			view.scheduleRemoval()
		}
	}

	private final class SidebarBackgroundRemoverView: NSView {
		private let afterLayout = AfterLayout()

		override func viewDidMoveToWindow() {
			super.viewDidMoveToWindow()
			scheduleRemoval()
		}

		func scheduleRemoval() {
			afterLayout.schedule { [weak self] in self?.removeBackground() }
		}

		private func removeBackground() {
			guard window != nil, let (controller, index) = splitColumn else { return }
			PlainSidebar.apply(to: controller.splitViewItems[index], wrapper: controller.splitView.arrangedSubviews[index])
		}
	}

	/// AppKit wraps a sidebar in an `NSGlassEffectView`, or a sidebar material when it has no glass, and has no public way
	/// to turn either off. Its split view item decides with two private methods, so this answers no to both for the
	/// items it's given, then has AppKit build the column again. If a future macOS drops the methods, every sidebar
	/// stays as it is.
	private nonisolated enum PlainSidebar {
		/// Marks the items that go without. Answers stay AppKit's own for every other item.
		private nonisolated(unsafe) static var key: UInt8 = 0

		private static let isInstalled = installNo(for: "_wantsGlass") && installNo(for: "_wantsMaterialBackground")

		@MainActor static func apply(to item: NSSplitViewItem, wrapper: NSView) {
			let rebuild = NSSelectorFromString("_resetFloatingAppearance")
			guard isInstalled, !isPlain(item), wrapper.responds(to: rebuild) else { return }
			objc_setAssociatedObject(item, &key, true, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
			wrapper.perform(rebuild)
		}

		private static func isPlain(_ item: NSSplitViewItem) -> Bool {
			objc_getAssociatedObject(item, &key) != nil
		}

		/// Replaces a getter on `NSSplitViewItem` with one that answers no for marked items.
		private static func installNo(for name: String) -> Bool {
			let selector = NSSelectorFromString(name)
			guard let method = class_getInstanceMethod(NSSplitViewItem.self, selector) else { return false }
			typealias Getter = @convention(c) (NSSplitViewItem, Selector) -> Bool
			let original = unsafeBitCast(method_getImplementation(method), to: Getter.self)
			let replacement: @convention(block) (NSSplitViewItem) -> Bool = { item in
				isPlain(item) ? false : original(item, selector)
			}
			method_setImplementation(method, imp_implementationWithBlock(replacement))
			return true
		}
	}

	private struct ColumnFold: NSViewRepresentable {
		let isFolded: Bool
		let minimumWidth: CGFloat

		func makeNSView(context _: Context) -> ColumnFoldView { ColumnFoldView() }

		func updateNSView(_ view: ColumnFoldView, context _: Context) {
			view.isFolded = isFolded
			view.minimumWidth = minimumWidth
			view.afterLayout.schedule { [weak view] in view?.apply() }
		}
	}

	/// Runs a change to the split view once SwiftUI has finished what it's doing. Changing it from inside an update lays
	/// the window out while it's already being laid out, which AppKit and SwiftUI both complain about and then skip.
	private final class AfterLayout {
		private var isScheduled = false

		func schedule(_ change: @escaping () -> Void) {
			guard !isScheduled else { return }
			isScheduled = true
			RunLoop.main.perform(inModes: [.common]) {
				MainActor.assumeIsolated {
					self.isScheduled = false
					change()
				}
			}
		}
	}

	private final class ColumnFoldView: NSView {
		let afterLayout = AfterLayout()
		var isFolded = false
		var minimumWidth: CGFloat = 0
		/// How wide the column was before it was folded.
		private var openWidth: CGFloat = 0

		override func viewDidMoveToWindow() {
			super.viewDidMoveToWindow()
			afterLayout.schedule { [weak self] in
				self?.apply()
				// A restored window can open with the column still at the width it was folded to.
				self?.widenIfNeeded()
			}
		}

		func apply() {
			guard let window, let content = window.contentView, let (controller, index) = column else { return }
			let item = controller.splitViewItems[index]
			guard item.isCollapsed != isFolded else { return }
			if isFolded {
				openWidth = width(of: index, in: controller)
				item.isCollapsed = true
				// In time for the next frame, so the page is never drawn at its old width.
				controller.splitView.layoutSubtreeIfNeeded()
			} else {
				// AppKit widens the window to make room for the column. With the window's content held at its width, the
				// room comes from the page instead. Holding the split view isn't enough: the window grows around it.
				let hold = content.widthAnchor.constraint(equalToConstant: content.frame.width)
				hold.isActive = true
				item.isCollapsed = false
				setWidth(max(openWidth, minimumWidth), of: index, in: controller)
				window.layoutIfNeeded()
				hold.isActive = false
			}
		}

		private func widenIfNeeded() {
			guard !isFolded, let (controller, index) = column, !controller.splitViewItems[index].isCollapsed,
			      width(of: index, in: controller) < minimumWidth else { return }
			setWidth(minimumWidth, of: index, in: controller)
		}

		/// The split view this is in, and which of its columns.
		private var column: (controller: NSSplitViewController, index: Int)? {
			guard let (controller, index) = splitColumn, index > 0, index + 1 < controller.splitViewItems.count else { return nil }
			return (controller, index)
		}

		/// Columns can run on under the sidebar, so this measures from the sidebar's edge, not the column's.
		private func leadingEdge(of index: Int, in controller: NSSplitViewController) -> CGFloat {
			guard !controller.splitViewItems[index - 1].isCollapsed else { return 0 }
			return controller.splitView.arrangedSubviews[index - 1].frame.maxX
		}

		private func width(of index: Int, in controller: NSSplitViewController) -> CGFloat {
			controller.splitView.arrangedSubviews[index].frame.maxX - leadingEdge(of: index, in: controller)
		}

		private func setWidth(_ width: CGFloat, of index: Int, in controller: NSSplitViewController) {
			controller.splitView.setPosition(leadingEdge(of: index, in: controller) + width, ofDividerAt: index)
		}
	}

	private struct SidebarLock: NSViewRepresentable {
		let width: CGFloat

		func makeNSView(context _: Context) -> SidebarLockView { SidebarLockView() }
		func updateNSView(_ view: SidebarLockView, context _: Context) {
			view.width = width
			view.scheduleLock()
		}
	}

	private final class SidebarLockView: NSView {
		var width: CGFloat?
		private let afterLayout = AfterLayout()
		private weak var item: NSSplitViewItem?
		private var observation: NSKeyValueObservation?
		private var pin: NSLayoutConstraint?

		override func viewDidMoveToWindow() {
			super.viewDidMoveToWindow()
			scheduleLock()
		}

		func scheduleLock() {
			afterLayout.schedule { [weak self] in self?.lock() }
		}

		private func lock() {
			guard window != nil, let width, let (controller, index) = splitColumn else { return }
			let item = controller.splitViewItems[index]
			// A window can be restored with the sidebar hidden.
			if item.isCollapsed { item.isCollapsed = false }

			// Not the item's own minimum and maximum: SwiftUI resets those on every update, and the sidebar would
			// change width and back each time.
			let column = controller.splitView.arrangedSubviews[index]
			if pin?.firstItem !== column {
				pin?.isActive = false
				pin = column.widthAnchor.constraint(equalToConstant: width)
				pin?.isActive = true
			}
			if pin?.constant != width { pin?.constant = width }

			guard item !== self.item else { return }
			self.item = item
			Self.keepOpen(item)
			// SwiftUI allows collapsing again on every update. Undone at once, as this doesn't lay anything out.
			observation = item.observe(\.canCollapse) { item, _ in
				MainActor.assumeIsolated { Self.keepOpen(item) }
			}
		}

		private static func keepOpen(_ item: NSSplitViewItem) {
			if item.canCollapse { item.canCollapse = false }
			if item.canCollapseFromWindowResize { item.canCollapseFromWindowResize = false }
		}
	}

	private extension NSView {
		/// The split view this is in, and which of its columns.
		var splitColumn: (controller: NSSplitViewController, index: Int)? {
			var ancestor = superview
			while let view = ancestor {
				if let controller = (view as? NSSplitView)?.delegate as? NSSplitViewController,
				   let index = controller.splitViewItems.firstIndex(where: { isDescendant(of: $0.viewController.view) })
				{
					return (controller, index)
				}
				ancestor = view.superview
			}
			return nil
		}
	}
#endif
