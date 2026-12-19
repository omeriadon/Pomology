#if os(iOS)
	import QuickLook
	import SwiftUI
	import UIKit

	/// Shows a 3D model in Quick Look in its own window above the floating tab bar (`windowLevel = .normal + 2`), so the bar never covers it.
	/// However it's dismissed, its window is released and the key window gets back the focus.
	struct ModelQuickLookHost: UIViewRepresentable {
		/// The file to show, or nil when nothing is up.
		let url: URL?
		/// Called once Quick Look has gone, so the caller can clear its URL.
		let onDismiss: () -> Void

		func makeCoordinator() -> Coordinator {
			Coordinator()
		}

		func makeUIView(context: Context) -> WindowAnchorView {
			let view = WindowAnchorView()
			view.onWindowChange = { [weak coordinator = context.coordinator] window in
				coordinator?.hostWindow = window
				coordinator?.sync()
			}
			return view
		}

		func updateUIView(_ uiView: WindowAnchorView, context: Context) {
			context.coordinator.url = url
			context.coordinator.onDismiss = onDismiss
			context.coordinator.hostWindow = uiView.window
			context.coordinator.sync()
		}

		static func dismantleUIView(_: WindowAnchorView, coordinator: Coordinator) {
			coordinator.stop()
		}

		final class WindowAnchorView: UIView {
			var onWindowChange: ((UIWindow?) -> Void)?

			override func didMoveToWindow() {
				super.didMoveToWindow()
				onWindowChange?(window)
			}
		}

		@MainActor
		final class Coordinator: NSObject, QLPreviewControllerDataSource, QLPreviewControllerDelegate, UIAdaptivePresentationControllerDelegate {
			var url: URL?
			var onDismiss: () -> Void = {}
			weak var hostWindow: UIWindow?
			private var window: UIWindow?
			private weak var preview: QLPreviewController?
			private var items: [NSURL] = []

			func sync() {
				guard let url else {
					takeDown()
					return
				}
				guard window == nil, let scene = hostWindow?.windowScene else { return }

				// Lets touches through to the pages underneath whenever Quick Look itself isn't up.
				let window = PassthroughWindow(windowScene: scene)
				window.windowLevel = .normal + 2
				window.backgroundColor = .clear
				let root = UIViewController()
				root.view.backgroundColor = .clear
				window.rootViewController = root
				window.makeKeyAndVisible()
				self.window = window

				items = [url as NSURL]
				let controller = QLPreviewController()
				controller.dataSource = self
				controller.delegate = self
				preview = controller

				Task { @MainActor [weak self, weak root] in
					guard let self, let root, preview === controller, self.window === window else { return }
					root.present(controller, animated: true)
					controller.presentationController?.delegate = self
				}
			}

			/// Takes Quick Look down without waiting for it to be dismissed by the user, then releases the window.
			func stop() {
				guard let window else { return }
				preview?.delegate = nil
				preview?.presentationController?.delegate = nil
				tearDown(window)
			}

			func numberOfPreviewItems(in _: QLPreviewController) -> Int {
				items.count
			}

			func previewController(_: QLPreviewController, previewItemAt index: Int) -> any QLPreviewItem {
				items[index]
			}

			func previewControllerDidDismiss(_: QLPreviewController) {
				dismissed()
			}

			func presentationControllerDidDismiss(_: UIPresentationController) {
				dismissed()
			}

			/// Quick Look has gone, by Done or a swipe. Releases the window, then clears the caller's URL. Only the first call does anything.
			private func dismissed() {
				guard let window else { return }
				tearDown(window)
				onDismiss()
			}

			/// Dismisses Quick Look because the caller cleared its URL. Done in the background, so nothing is told twice.
			private func takeDown() {
				guard let window else { return }
				guard let controller = preview, controller.presentingViewController != nil else {
					tearDown(window)
					return
				}
				controller.delegate = nil
				controller.presentationController?.delegate = nil
				controller.dismiss(animated: true) { [weak self, weak window] in
					guard let self, let window else { return }
					tearDown(window)
				}
			}

			private func tearDown(_ window: UIWindow) {
				// Only the window that's up can be torn down, so a late completion can't release a newer one.
				guard self.window === window else { return }
				self.window = nil
				preview = nil
				items = []
				window.isHidden = true
				window.rootViewController = nil
				hostWindow?.makeKey()
			}
		}
	}
#endif
