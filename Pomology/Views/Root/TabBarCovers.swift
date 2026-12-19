import SwiftUI
#if os(iOS)
	import UIKit
#endif

extension View {
	/// For the content of a sheet or cover. The tab bar slides down out of sight while it's up, and back as it leaves.
	func hidesTabBar() -> some View {
		#if os(iOS)
			background { TabBarCoverProbe().allowsHitTesting(false).accessibilityHidden(true) }
		#else
			self
		#endif
	}
}

#if os(iOS)
	/// What's covering each window, so its tab bar knows when to be out of the way.
	///
	/// The bar has a window of its own above the pages, so without this it would sit on top of every sheet.
	@MainActor final class TabBarCovers {
		static let shared = TabBarCovers()

		private var covers: [String: Set<ObjectIdentifier>] = [:]
		private var bars: [String: (Bool) -> Void] = [:]

		func isCovered(_ scene: UIScene) -> Bool {
			covers[scene.session.persistentIdentifier]?.isEmpty == false
		}

		/// Calls `changed` when the first cover arrives and when the last one leaves.
		func watch(_ scene: UIScene, changed: ((Bool) -> Void)?) {
			bars[scene.session.persistentIdentifier] = changed
		}

		func add(_ cover: UIViewController, to scene: UIScene) {
			update(scene.session.persistentIdentifier) { $0.insert(ObjectIdentifier(cover)) }
		}

		func remove(_ cover: UIViewController, from scene: UIScene) {
			update(scene.session.persistentIdentifier) { $0.remove(ObjectIdentifier(cover)) }
		}

		private func update(_ scene: String, change: (inout Set<ObjectIdentifier>) -> Void) {
			var current = covers[scene] ?? []
			let wasCovered = !current.isEmpty
			change(&current)
			covers[scene] = current.isEmpty ? nil : current
			if wasCovered == current.isEmpty { bars[scene]?(!current.isEmpty) }
		}
	}

	/// Follows one presented screen on and off.
	@MainActor final class TabBarCover {
		private weak var scene: UIScene?

		func appeared(_ controller: UIViewController) {
			guard let scene = controller.viewIfLoaded?.window?.windowScene ?? scene else { return }
			self.scene = scene
			TabBarCovers.shared.add(controller, to: scene)
		}

		/// Being covered by another screen isn't leaving. A swipe counts once the finger lifts, unless it springs back.
		func disappearing(_ controller: UIViewController) {
			guard Self.isLeaving(controller) else { return }
			if let transition = controller.transitionCoordinator, transition.isInteractive {
				transition.notifyWhenInteractionChanges { [weak self, weak controller] context in
					guard !context.isCancelled, let controller else { return }
					self?.gone(controller)
				}
			} else {
				gone(controller)
			}
		}

		func gone(_ controller: UIViewController) {
			guard let scene else { return }
			TabBarCovers.shared.remove(controller, from: scene)
		}

		private static func isLeaving(_ controller: UIViewController) -> Bool {
			var next: UIViewController? = controller
			while let current = next {
				if current.isBeingDismissed { return true }
				next = current.parent ?? current.presentingViewController
			}
			return false
		}
	}

	private struct TabBarCoverProbe: UIViewControllerRepresentable {
		func makeUIViewController(context _: Context) -> Controller { Controller() }
		func updateUIViewController(_: Controller, context _: Context) {}

		static func dismantleUIViewController(_ controller: Controller, coordinator _: ()) {
			controller.cover.gone(controller)
		}

		final class Controller: UIViewController {
			let cover = TabBarCover()

			override func viewDidLoad() {
				super.viewDidLoad()
				view.backgroundColor = .clear
				view.isUserInteractionEnabled = false
			}

			/// Also called when a swipe to dismiss springs back.
			override func viewWillAppear(_ animated: Bool) {
				super.viewWillAppear(animated)
				cover.appeared(self)
			}

			/// The first time, only now is there a window to find the scene from.
			override func viewIsAppearing(_ animated: Bool) {
				super.viewIsAppearing(animated)
				cover.appeared(self)
			}

			override func viewWillDisappear(_ animated: Bool) {
				super.viewWillDisappear(animated)
				cover.disappearing(self)
			}
		}
	}
#endif
