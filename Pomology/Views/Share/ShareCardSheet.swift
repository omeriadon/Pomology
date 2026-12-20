import SwiftUI
#if os(iOS)
	import UIKit
#else
	import AppKit
#endif

/// Shows a card before it's shared, with a choice of light or dark, and of finish when there's more than one.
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
	@State private var copied = false
	let title: String
	var finishes: [Finish]
	/// Whether the sheet offers light or dark. A card that's always one look turns it off.
	var showsAppearance: Bool
	/// A `pomology://` link that Copy Link puts on the clipboard. Nil leaves the button out.
	var link: URL?
	@ViewBuilder let card: (ShareCardStyle, Finish?) -> Card

	init(
		title: String,
		finishes: [Finish] = [],
		initialFinishID: String? = nil,
		showsAppearance: Bool = true,
		link: URL? = nil,
		@ViewBuilder card: @escaping (ShareCardStyle, Finish?) -> Card
	) {
		self.title = title
		self.finishes = finishes
		self.showsAppearance = showsAppearance
		self.link = link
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
					preview
						.listRowBackground(Color.clear)
						.listRowInsets(EdgeInsets())
				}
				Section {
					if showsAppearance {
						LabeledContent("Appearance") {
							Picker("Appearance", selection: Binding {
								currentStyle
							} set: { newValue in
								style = newValue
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
							finishID = newValue
						}) {
							ForEach(finishes) { finish in
								Text(finish.name).tag(Optional(finish.id))
							}
						}
					}
				}
				if let link {
					Section {
						Button {
							copyLink(link)
						} label: {
							Label(copied ? "Copied" : "Copy Link", systemImage: copied ? "checkmark" : "link")
						}
						.task(id: copied) {
							guard copied else { return }
							try? await Task.sleep(for: .seconds(2))
							copied = false
						}
					}
				}
			}
			.navigationTitle(title)
			.toolbarTitleDisplayMode(.inline)
			.toolbar { toolbar }
			.task(id: RenderKey(style: currentStyle, finishID: currentFinish?.id)) {
				rendered = ShareCardRenderer.render(card(currentStyle, currentFinish), named: title)
			}
		}
		.presentationDetents([.large])
		.hidesTabBar()
		#if os(macOS)
			// Mac sheets are only as big as their content asks for, and a List asks for very little.
			.frame(minWidth: 420, minHeight: 600)
		#endif
	}

	private func copyLink(_ link: URL) {
		#if os(iOS)
			UIPasteboard.general.url = link
		#else
			NSPasteboard.general.clearContents()
			NSPasteboard.general.setString(link.absoluteString, forType: .string)
		#endif
		copied = true
	}

	private var preview: some View {
		Group {
			if let rendered {
				Image(decorative: rendered.preview, scale: ShareCardLayout.scale)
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
