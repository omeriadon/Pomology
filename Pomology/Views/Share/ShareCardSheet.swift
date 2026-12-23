import SwiftUI

/// Shows a card before it's shared, with a choice of light or dark, and of finish when there's more than one.
/// Sharing sends the card along with the page's link.
struct ShareCardSheet<Card: View>: View {
	private struct RenderKey: Hashable {
		let style: ShareCardStyle
		let finishID: String?
	}

	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.dismiss) private var dismiss
	/// Nil until picked, so the card starts in the app's own appearance.
	@State private var style: ShareCardStyle?
	@State private var finishID: String?
	@State private var rendered: (preview: CGImage, image: ShareCardImage)?
	let title: String
	let link: DeepLink
	var finishes: [Finish]
	/// Whether the sheet offers light or dark. A card that's always one look turns it off.
	var showsAppearance: Bool
	/// The pictures the card draws, fetched so it can be drawn again with them.
	let artwork: (Finish?) -> [ShareCardArtwork]
	@ViewBuilder let card: (ShareCardStyle, Finish?) -> Card

	init(
		title: String,
		link: DeepLink,
		finishes: [Finish] = [],
		initialFinishID: String? = nil,
		showsAppearance: Bool = true,
		artwork: @escaping (Finish?) -> [ShareCardArtwork] = { _ in [] },
		@ViewBuilder card: @escaping (ShareCardStyle, Finish?) -> Card
	) {
		self.title = title
		self.link = link
		self.finishes = finishes
		self.showsAppearance = showsAppearance
		self.artwork = artwork
		self.card = card
		_finishID = State(initialValue: initialFinishID)
	}

	private var currentStyle: ShareCardStyle {
		style ?? (colorScheme == .dark ? .dark : .light)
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
				if showsAppearance || finishes.count > 1 {
					Section {
						ShareCardControls(
							showsAppearance: showsAppearance,
							finishes: finishes,
							currentStyle: currentStyle,
							currentFinish: currentFinish,
							onStyleChange: { style = $0 },
							onFinishChange: { finishID = $0 }
						)
					}
				}
			}
			.navigationTitle(title)
			.toolbarTitleDisplayMode(.inline)
			.toolbar { toolbar }
			.task(id: RenderKey(style: currentStyle, finishID: currentFinish?.id)) {
				await draw(style: currentStyle, finish: currentFinish)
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
	private func draw(style: ShareCardStyle, finish: Finish?) async {
		rendered = ShareCardRenderer.render(card(style, finish), named: title)
		var arrived = false
		for picture in artwork(finish) {
			if await picture.load() { arrived = true }
			if Task.isCancelled { return }
		}
		if arrived {
			rendered = ShareCardRenderer.render(card(style, finish), named: title)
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

private struct ShareCardControls: View {
	let showsAppearance: Bool
	let finishes: [Finish]
	let currentStyle: ShareCardStyle
	let currentFinish: Finish?
	let onStyleChange: (ShareCardStyle) -> Void
	let onFinishChange: (String?) -> Void

	var body: some View {
		if showsAppearance {
			LabeledContent("Appearance") {
				Picker("Appearance", selection: Binding {
					currentStyle
				} set: { newValue in
					onStyleChange(newValue)
				}) {
					ForEach(ShareCardStyle.allCases) { option in
						Text(option.title).tag(option)
					}
				}
				.labelsHidden()
				.pickerStyle(.segmented)
				.fixedSize()
			}
		}
		if finishes.count > 1 {
			Picker("Finish", selection: Binding {
				currentFinish?.id
			} set: { newValue in
				onFinishChange(newValue)
			}) {
				ForEach(finishes) { finish in
					Text(finish.name).tag(Optional(finish.id))
				}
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
