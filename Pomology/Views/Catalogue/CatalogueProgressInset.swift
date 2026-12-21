import SwiftUI

/// The progress of a download, for the bottom of the Downloads sheet. It slides up into place while something downloads and back down when it's done.
struct CatalogueProgressInset: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	private var store: CatalogueStore { .shared }

	var body: some View {
		ZStack {
			if store.isDownloading {
				CatalogueBannerContent(phase: store.phase, onCancel: { store.cancelDownload() })
					.padding(.vertical, 6)
					.transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
			}
		}
		.frame(maxWidth: .infinity)
		.animation(.spring(duration: 0.55, bounce: 0.32), value: store.isDownloading)
	}
}
