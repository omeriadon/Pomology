import SwiftUI

/// Shows a card before it's shared, with a choice of finish when there's more than one.
/// Sharing sends the card along with the page's link.
struct ShareCardSheet<Card: View>: View {
	@Environment(\.dismiss) private var dismiss
	@State private var finishID: String?
	@State private var rendered: (preview: CGImage, image: ShareCardImage)?
	let title: String
	let link: DeepLink
	var finishes: [Finish]
	/// The pictures the card draws, fetched so it can be drawn again with them.
	let artwork: (Finish?) -> [ShareCardArtwork]
	@ViewBuilder let card: (Finish?) -> Card

	init(
		title: String,
		link: DeepLink,
		finishes: [Finish] = [],
		initialFinishID: String? = nil,
		artwork: @escaping (Finish?) -> [ShareCardArtwork] = { _ in [] },
		@ViewBuilder card: @escaping (Finish?) -> Card
	) {
		self.title = title
		self.link = link
		self.finishes = finishes
		self.artwork = artwork
		self.card = card
		_finishID = State(initialValue: initialFinishID)
	}

	private var currentFinish: Finish? {
		finishes.first { $0.id == finishID } ?? finishes.first
	}

	var body: some View {
		NavigationStack {
			List {
				Section {
					ShareCardPreview(image: rendered?.preview, title: title)
						.listRowBackground(Color.clear)
						.listRowInsets(EdgeInsets())
				}
				if finishes.count > 1 {
					Section {
						Picker("Finish", selection: Binding {
							currentFinish?.id
						} set: { newValue in
							finishID = newValue
						}) {
							ForEach(finishes) { finish in
								Text(finish.name).tag(Optional(finish.id))
							}
						}
					}
				}
			}
			.navigationTitle(title)
			.toolbarTitleDisplayMode(.inline)
			.toolbar { toolbar }
			.task(id: currentFinish?.id) {
				await draw(currentFinish)
			}
		}
		.presentationDetents([.large])
		.hidesTabBar()
		#if os(macOS)
			// Mac sheets are only as big as their content asks for, and a List asks for very little.
			.frame(minWidth: 420, minHeight: 600)
		#endif
	}

	/// Draws with what's ready at once, so it never waits on a connection, then again if more pictures arrive.
	private func draw(_ finish: Finish?) async {
		rendered = ShareCardRenderer.render(card(finish), named: title)
		var arrived = false
		for picture in artwork(finish) {
			if await picture.load() { arrived = true }
			if Task.isCancelled { return }
		}
		if arrived {
			rendered = ShareCardRenderer.render(card(finish), named: title)
		}
	}

	@ToolbarContentBuilder private var toolbar: some ToolbarContent {
		ToolbarItem(placement: .cancellationAction) {
			Button(role: .cancel) {
				dismiss()
			}
		}
		ToolbarItem(placement: .confirmationAction) {
			if let rendered {
				ShareLink(
					item: rendered.image,
					message: Text(verbatim: link.url.absoluteString),
					preview: SharePreview(title, image: Image(decorative: rendered.preview, scale: ShareCardLayout.scale))
				) {
					Label("Share", systemImage: "square.and.arrow.up")
				}
				.labelStyle(.iconOnly)
				.buttonStyle(.glassProminent)
				.accessibilityLabel("Share the card")
			}
		}
	}
}

private struct ShareCardPreview: View {
	let image: CGImage?
	let title: String

	var body: some View {
		Group {
			if let image {
				Image(decorative: image, scale: ShareCardLayout.scale)
					.resizable()
					.scaledToFit()
					.clipShape(.rect(cornerRadius: 20, style: .continuous))
					.shadow(color: .black.opacity(0.15), radius: 12, y: 4)
					.accessibilityLabel("Preview of the card for \(title)")
			} else {
				ProgressView()
			}
		}
		.frame(maxWidth: .infinity)
		.frame(height: 340)
		.padding(.vertical, 8)
	}
}
