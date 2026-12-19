#if os(iOS)
	import QuickLook
	import SwiftUI
	import UIKit

	/// Shows a 3D model in Quick Look over whatever is on screen, with the tab bar out of the way while it's up.
	struct ModelQuickLookHost: UIViewRepresentable {
		/// The file to show, or nil when nothing is up.
		let url: URL?
		/// Called once Quick Look has gone, so the caller can clear its URL.
		let onDismiss: () -> Void

		func makeCoordinator() -> Coordinator { Coordinator() }

		func makeUIView(context _: Context) -> UIView {
			let view = UIView()
			view.isUserInteractionEnabled = false
			return view
		}

		func updateUIView(_ view: UIView, context: Context) {
			let coordinator = context.coordinator
			coordinator.url = url
			coordinator.onDismiss = onDismiss
			// Presenting in the middle of a SwiftUI update isn't allowed.
			Task { coordinator.sync(from: view) }
		}

		static func dismantleUIView(_: UIView, coordinator: Coordinator) {
			coordinator.url = nil
			coordinator.takeDown(animated: false)
		}

		@MainActor final class Coordinator: NSObject, QLPreviewControllerDataSource, QLPreviewControllerDelegate {
			var url: URL?
			var onDismiss: () -> Void = {}
			private var preview: Preview?
			private var item: URL?

			func sync(from view: UIView) {
				guard let url else { return takeDown(animated: true) }
				guard preview == nil, var presenter = view.window?.rootViewController else { return }
				while let next = presenter.presentedViewController, !next.isBeingDismissed { presenter = next }
				item = url
				let preview = Preview()
				preview.onGone = { [weak self] in self?.finish() }
				preview.dataSource = self
				preview.delegate = self
				self.preview = preview
				presenter.present(preview, animated: true)
				// UIKit turns a screen down while another is on its way in or out.
				if preview.presentingViewController == nil { finish() }
			}

			func takeDown(animated: Bool) {
				guard let preview else { return }
				self.preview = nil
				preview.delegate = nil
				preview.onGone = nil
				preview.dismiss(animated: animated)
				preview.cover.gone(preview)
			}

			func numberOfPreviewItems(in _: QLPreviewController) -> Int { item == nil ? 0 : 1 }

			func previewController(_: QLPreviewController, previewItemAt _: Int) -> any QLPreviewItem {
				(item ?? URL(filePath: "/")) as NSURL
			}

			func previewControllerDidDismiss(_: QLPreviewController) {
				finish()
			}

			private func finish() {
				guard let preview else { return }
				self.preview = nil
				preview.cover.gone(preview)
				onDismiss()
			}
		}

		final class Preview: QLPreviewController {
			let cover = TabBarCover()
			var onGone: (() -> Void)?

			override func viewWillAppear(_ animated: Bool) {
				super.viewWillAppear(animated)
				cover.appeared(self)
			}

			override func viewIsAppearing(_ animated: Bool) {
				super.viewIsAppearing(animated)
				cover.appeared(self)
			}

			override func viewWillDisappear(_ animated: Bool) {
				super.viewWillDisappear(animated)
				cover.disappearing(self)
			}

			/// Quick Look doesn't tell its delegate about every way out.
			override func viewDidDisappear(_ animated: Bool) {
				super.viewDidDisappear(animated)
				if isBeingDismissed { onGone?() }
			}
		}
	}
#endif
