import Defaults
import SwiftUI

/// The top of Apple Watch Bands: every family, grouped by maker.
struct BandListView: View {
	let parts: [Part]
	var selection: Binding<Route?>?

	var body: some View {
		BandGridFade { columns in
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
			.keepsScrollPosition("root.bands")
		}
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				BandColumnsButton()
			}
		}
	}
}

/// Switches a band grid between two and three across. Shared by the list and every family page.
struct BandColumnsButton: View {
	@Default(.bandsThreeAcross) private var threeAcross

	var body: some View {
		Button {
			withAnimation(.easeInOut) {
				threeAcross.toggle()
			}
		} label: {
			VStack {
				Image(systemName: threeAcross ? "square.grid.2x2" : "square.grid.3x3")
					.id(threeAcross)
					.transition(.blurReplace)
			}
		}
		.accessibilityLabel(threeAcross ? "Show Two Across" : "Show Three Across")
	}
}

/// Gives its content the column count to use. A change fades the content out, switches the count while it's invisible, then fades it back in, so cells never move.
struct BandGridFade<Content: View>: View {
	@Default(.bandsThreeAcross) private var threeAcross
	@State private var columns: Int
	@State private var opacity = 1.0
	let content: ([GridItem]) -> Content

	init(@ViewBuilder content: @escaping ([GridItem]) -> Content) {
		self.content = content
		_columns = State(initialValue: Defaults[.bandsThreeAcross] ? 3 : 2)
	}

	var body: some View {
		content(Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: columns))
			.opacity(opacity)
			.onChange(of: threeAcross) { _, new in
				withAnimation(.easeOut(duration: 0.15)) { opacity = 0 }
				Task {
					try? await Task.sleep(for: .milliseconds(160))
					columns = new ? 3 : 2
					withAnimation(.easeIn(duration: 0.2)) { opacity = 1 }
				}
			}
	}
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
