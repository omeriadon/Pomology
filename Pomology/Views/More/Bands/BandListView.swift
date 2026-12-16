import Defaults
import SwiftUI

/// The top of Apple Watch Bands: every family, grouped by maker.
struct BandListView: View {
	let parts: [Part]
	var selection: Binding<Route?>?

	var body: some View {
		// Beside the sidebar there's one count, so nothing to switch.
		BandGridFade(isColumn: selection != nil) { columns in
			ScrollView {
				// The makers are a plain stack so their positions stay put. Each maker's grid is lazy inside it.
				VStack(alignment: .leading, spacing: 24) {
					ForEach(BandMaker.allCases) { maker in
						let families = parts.filter { ($0.chart?.maker ?? .apple) == maker }
						if !families.isEmpty {
							VStack(alignment: .leading, spacing: 12) {
								MakerLogo(maker: maker, height: 35)
									.foregroundStyle(.primary)
								LazyVGrid(columns: columns, spacing: 16) {
									ForEach(families) { part in
										let route = Route.part(part.id)
										let tile = BandFamilyCardView(part: part)
										if let selection {
											Button {
												selection.wrappedValue = route
											} label: {
												tile
											}
											.buttonStyle(.plain)
										} else {
											RouteLink(route: route) {
												tile
											}
										}
									}
								}
							}
							.padding(16)
							.overlay {
								RoundedRectangle(cornerRadius: 24)
									.stroke(.primary.opacity(0.1), lineWidth: 3)
							}
						}
					}
				}
				.padding(16)
			}
			.scrollIndicators(.visible)
		}
		.toolbar {
			if selection == nil {
				ToolbarItem(placement: .primaryAction) {
					BandColumnsButton()
				}
			}
		}
	}
}

/// Switches a band grid between fewer and more across. Shared by the list and every family page.
struct BandColumnsButton: View {
	@Default(.bandsDense) private var isDense

	var body: some View {
		Button {
			withAnimation(.easeInOut) {
				isDense.toggle()
			}
		} label: {
			VStack {
				Image(systemName: isDense ? "square.grid.2x2" : "square.grid.3x3")
					.id(isDense)
					.transition(.blurReplace)
			}
		}
		.accessibilityLabel(isDense ? "Show Fewer Across" : "Show More Across")
	}
}

/// Gives its content the columns to use: 4 or 5 on the Mac, and on iOS 3 or 4 where there's room, else 2 or 3.
/// The list beside the sidebar always has 3 on the Mac and 2 on iOS.
///
/// Switching fades the content out, changes the count while it's invisible, then fades it back in, so cells never move.
struct BandGridFade<Content: View>: View {
	@Environment(\.isWideWindow) private var isWideWindow
	@Default(.bandsDense) private var isDense
	@State private var showsDense = Defaults[.bandsDense]
	@State private var hasRoom = false
	@State private var opacity = 1.0
	let isColumn: Bool
	let content: ([GridItem]) -> Content

	init(isColumn: Bool = false, @ViewBuilder content: @escaping ([GridItem]) -> Content) {
		self.isColumn = isColumn
		self.content = content
	}

	private var count: Int {
		#if os(macOS)
			if isColumn { return 3 }
			return showsDense ? 5 : 4
		#else
			if isColumn { return 2 }
			let fewest = isWideWindow || hasRoom ? 3 : 2
			return showsDense ? fewest + 1 : fewest
		#endif
	}

	var body: some View {
		content(Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: count))
			.opacity(opacity)
			// A narrow window's page is the whole window, such as a wide iPhone on its side.
			.onGeometryChange(for: Bool.self) { $0.size.width >= 600 } action: { hasRoom = $0 }
			.onChange(of: isDense) { _, new in
				// The list beside the sidebar keeps its count, so it has nothing to fade for.
				guard !isColumn else {
					showsDense = new
					return
				}
				withAnimation(.easeOut(duration: 0.15)) { opacity = 0 }
				Task {
					try? await Task.sleep(for: .milliseconds(160))
					showsDense = new
					withAnimation(.easeIn(duration: 0.2)) { opacity = 1 }
				}
			}
	}
}

extension EnvironmentValues {
	/// Whether the window is wide enough for the split view.
	@Entry var isWideWindow = false
}

extension View {
	/// The background and outline every band card shares.
	func bandCardChrome() -> some View {
		background {
			RoundedRectangle(cornerRadius: 8)
				.fill(.primary.opacity(0.1))
		}
		.overlay {
			let lineWidth: CGFloat = 1.5
			RoundedRectangle(cornerRadius: 8, style: .continuous)
				.inset(by: -lineWidth / 2)
				.stroke(.black.opacity(0.15), lineWidth: lineWidth)
		}
	}
}

/// Text with its digits in monospaced figures, so the numbers line up. Everything else keeps the given font.
func figuresMonospaced(_ text: String, font: Font) -> AttributedString {
	var result = AttributedString(text)
	for match in text.matches(of: /\d+/) {
		if let start = AttributedString.Index(match.range.lowerBound, within: result),
		   let end = AttributedString.Index(match.range.upperBound, within: result)
		{
			result[start ..< end].font = font.monospaced()
		}
	}
	return result
}

/// One family's card in the top-level list. Cards in a row fill the row's height, so their backgrounds line up.
private struct BandFamilyCardView: View {
	let part: Part
	@State private var image: String?

	var body: some View {
		VStack(spacing: 8) {
			Color.clear
				.aspectRatio(1, contentMode: .fit)
				.overlay {
					BandPhoto(asset: image ?? part.images?.first?.asset)
				}
			VStack(spacing: 2) {
				Text(part.name)
					.font(.subheadline.weight(.medium))
					.multilineTextAlignment(.center)
					.lineLimit(3)
				Text(sizeLine)
					.font(.caption)
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
					.lineLimit(1, reservesSpace: true)
			}
			.padding(.horizontal, 8)
			Spacer(minLength: 0)
		}
		.fontDesign(.default)
		.padding(.bottom, 4)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
		.contentShape(.rect)
		.bandCardChrome()
		.accessibilityElement(children: .combine)
		.onAppear {
			image = part.chart?.bands.compactMap(\.image).randomElement() ?? part.images?.first?.asset
		}
	}

	/// A blank line when there are no sizes, so the row keeps its height.
	private var sizeLine: AttributedString {
		guard let sizes = part.chart?.caseSizes else { return AttributedString(" ") }
		return figuresMonospaced(sizeText(sizes), font: .caption)
	}
}
