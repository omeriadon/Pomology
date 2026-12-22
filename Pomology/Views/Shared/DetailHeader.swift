import SwiftUI

/// The top of a device, accessory, chip or OS page: the artwork on a white showcase, then the title.
/// Put it first in a scroll view that has `detailHeaderScroll`, at the full width of the page.
struct DetailHeader<Art: View, Subtitle: View>: View {
	@Environment(\.detailHeroHeight) private var heroHeight
	@Environment(\.detailHeroBlurLevel) private var heroBlurLevel
	/// Off for artwork with a dark version of its own, which sits on the window's background instead.
	var isWhite = true
	/// Leaves room for the device page's section rail.
	var hasRail = false
	/// Space beneath the artwork inside the showcase. Set to 0 for cutout portraits that sit flush on the bottom edge.
	var bottomPadding: CGFloat = 24
	let title: String
	/// Finish or colour names.
	var finishes: [String] = []
	/// Where the showcase ends, for a page that draws over it.
	var bottomChanged: ((CGFloat) -> Void)?
	/// Called for a tap anywhere on the showcase.
	var showcaseTapped: (() -> Void)?
	@ViewBuilder var art: Art
	@ViewBuilder var subtitle: Subtitle

	var body: some View {
		VStack(spacing: 22) {
			showcase
			VStack(spacing: 20) {
				VStack(spacing: 6) {
					Text(title)
						.font(.largeTitle.bold())
						.multilineTextAlignment(.center)
						.accessibilityAddTraits(.isHeader)
					subtitle
						.font(.subheadline)
				}
				if !finishes.isEmpty {
					// Finish names for now. The textured swatches will go here.
					Text(finishes.joined(separator: "  ·  "))
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
						.accessibilityLabel("Finishes: \(finishes.formatted())")
				}
			}
			.frame(maxWidth: 680)
			.padding(.leading, 20)
			.padding(.trailing, hasRail ? 50 : 20)
			.frame(maxWidth: .infinity)
		}
	}

	/// Full width, running up behind the top bar and any upward overscroll.
	private var showcase: some View {
		let pageSpace = DeviceView.pageSpace
		return Color.clear
			.aspectRatio(1, contentMode: .fit)
			.overlay {
				art
					.blur(radius: [0, 4, 9, 15, 24][heroBlurLevel])
					.animation(.smooth, value: heroBlurLevel)
			}
			.frame(maxWidth: 340)
			.padding(.horizontal, hasRail ? 44 : 20)
			// All the space above the artwork is here, so scrolling to the header goes right to the top.
			.padding(.top, 12)
			.padding(.bottom, bottomPadding)
			.frame(maxWidth: .infinity)
			// Mirrors the showcase out under the top bar and any glass column beside it, instead of leaving a plain edge.
			.backgroundExtensionEffect(isEnabled: Self.extendsUnderSidebar)
			.transformEnvironment(\.colorScheme) { scheme in
				if isWhite { scheme = .light }
			}
			.background(alignment: .bottom) {
				if isWhite {
					Color.white
						.frame(height: 4000)
						.padding(.horizontal, -500)
				}
			}
			.onGeometryChange(for: CGFloat.self, of: \.size.height) {
				heroHeight?.wrappedValue = $0
			}
			.onGeometryChange(for: CGFloat.self) {
				max(-50, $0.frame(in: .named(pageSpace)).maxY)
			} action: {
				bottomChanged?($0)
			}
			.contentShape(.rect)
			.gesture(TapGesture().onEnded { showcaseTapped?() }, isEnabled: showcaseTapped != nil)
	}
}

extension EnvironmentValues {
	/// Where a `DetailHeader` reports the height of its showcase.
	@Entry var detailHeroHeight: Binding<CGFloat>?
	/// How blurred the showcase's artwork should be, from 0 (sharp) to 4 (most blurred), as it scrolls away.
	@Entry var detailHeroBlurLevel = 0
}

extension View {
	/// Whether a background extension effect runs out under the sidebar. The Mac's sidebar has no glass any more, so
	/// the mirrored copy would show straight through it.
	static var extendsUnderSidebar: Bool {
		#if os(macOS)
			false
		#else
			true
		#endif
	}

	/// For a scroll view that starts with a `DetailHeader`. The showcase runs up under the top bar with no
	/// scroll edge over it, and the bar turns back to normal once the showcase has scrolled away.
	func detailHeaderScroll(isWhite: Bool = true) -> some View {
		modifier(DetailHeaderScrollModifier(isWhite: isWhite))
	}
}

private struct DetailHeaderScrollModifier: ViewModifier {
	@State private var heroHeight: CGFloat = 376
	@State private var heroUnderTopBar = true
	@State private var heroBlurLevel = 0
	let isWhite: Bool

	func body(content: Content) -> some View {
		content
			.environment(\.detailHeroHeight, $heroHeight)
			.environment(\.detailHeroBlurLevel, heroBlurLevel)
			.scrollEdgeEffectStyle(.automatic, for: .top)
			.scrollEdgeEffectHidden(heroUnderTopBar, for: .top)
			.scrollEdgeEffectStyle(.soft, for: .bottom)
			.onScrollGeometryChange(for: Bool.self) { geometry in
				geometry.contentOffset.y < heroHeight - geometry.contentInsets.top * 0.5
			} action: { _, isUnderBar in
				heroUnderTopBar = isUnderBar
			}
			.onScrollGeometryChange(for: Int.self) { geometry in
				// Five steps: sharp until the showcase is halfway past, then the steps are packed in just after that point.
				let fraction = (geometry.contentOffset.y + geometry.contentInsets.top) / heroHeight
				if fraction <= 0.5 { return 0 }
				if fraction <= 0.55 { return 1 }
				if fraction <= 0.6 { return 2 }
				if fraction <= 0.67 { return 3 }
				return 4
			} action: { _, level in
				heroBlurLevel = level
			}
			.toolbarTitleDisplayMode(.inline)
		#if os(iOS)
			.toolbarColorScheme(isWhite && heroUnderTopBar ? .light : nil, for: .navigationBar)
		#endif
	}
}
