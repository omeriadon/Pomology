import Haze
import SwiftUI

/// The page in All: Recent, then everything as tiles. Everything gets blurrier down the screen until it's
/// scrolled up, so Recent is what's read first. Only iPhone and iPad show it, but it builds for the Mac too, where its previews are drawn.
struct AllPage: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	let bottomSpace: CGFloat
	let close: () -> Void
	/// For previews, which can't be scrolled.
	var startsAtEverything = false
	/// Held here and read only by the blur and the tap area, so scrolling doesn't redraw the page.
	@State private var focus = EverythingFocus()

	private static let everything = "everything"
	private static let page = "page"

	var body: some View {
		let distance = Tuning.allClearDistance
		ScrollViewReader { proxy in
			List {
				AllRecent(close: close)
				#if DEBUG
					AllDebugRow(close: close)
				#endif
				Section {
					AllEverything(close: close)
						// Clear of the section's rounded corners, which clip the row.
						.padding(.top, 12)
						.padding(.bottom, 20)
						.overlay {
							EverythingTapArea(focus: focus) {
								withAnimation(reduceMotion ? nil : .smooth(duration: 0.4)) {
									proxy.scrollTo(Self.everything, anchor: .top)
								}
							}
						}
						.onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.page)).minY } action: { top in
							// Only where it rests, not where it has been scrolled to.
							if focus.progress == 0 { focus.top = top }
						}
						.listRowInsets(EdgeInsets())
						.listRowBackground(Color.clear)
						.listRowSeparator(.hidden)
						.id(Self.everything)
				}
			}
			#if os(iOS)
			.listStyle(.insetGrouped)
			.listSectionSpacing(20)
			#endif
			.scrollContentBackground(.hidden)
			.coordinateSpace(.named(Self.page))
			.overlay {
				EverythingBlur(focus: focus)
			}
			.scrollEdgeEffectStyle(.soft, for: .all)
			.contentMargins(.bottom, bottomSpace + 20, for: .scrollContent)
			.onScrollGeometryChange(for: CGFloat.self) { geometry in
				Self.progress(in: geometry, clearingOver: distance)
			} action: { _, progress in
				focus.progress = progress
			}
			.task {
				if startsAtEverything { proxy.scrollTo(Self.everything, anchor: .top) }
			}
		}
	}

	/// How far Everything has come into focus, from 0 to 1. A page that barely scrolls clears over what it has, and
	/// one that doesn't scroll is sharp.
	private nonisolated static func progress(in geometry: ScrollGeometry, clearingOver distance: CGFloat) -> CGFloat {
		let insets = geometry.contentInsets
		let scrollable = geometry.contentSize.height + insets.top + insets.bottom - geometry.containerSize.height
		guard scrollable > 1 else { return 1 }
		return min(max((geometry.contentOffset.y + insets.top) / min(distance, scrollable), 0), 1)
	}
}

@Observable private final class EverythingFocus {
	var progress: CGFloat = 0
	/// Where Everything starts at rest, from the top of the page.
	var top: CGFloat?
}

/// Blurs the screen from where Everything starts, more towards the bottom. It stays put while the page moves, and its
/// strength falls away with the scroll. VoiceOver gets everything sharp.
private struct EverythingBlur: View {
	@Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
	let focus: EverythingFocus

	var body: some View {
		if !isVoiceOverOn, focus.progress < 1, let top = focus.top {
			HazeEffect(
				maskProvider: LinearGradientMaskProvider(
					startPoint: .top,
					endPoint: .bottom,
					startOpacity: 0,
					endOpacity: 1
				),
				maxBlurRadius: Tuning.allBlur * (1 - focus.progress),
				scale: 0.25
			)
			.padding(.top, top)
			.ignoresSafeArea(edges: .bottom)
			.allowsHitTesting(false)
			.accessibilityHidden(true)
		}
	}
}

/// While Everything is mostly blurred, a tap below its first row, which is still readable, scrolls to it rather than
/// opening a tile.
private struct EverythingTapArea: View {
	@Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
	let focus: EverythingFocus
	let reveal: () -> Void

	var body: some View {
		if !isVoiceOverOn, focus.progress < 0.5 {
			Color.clear
				.contentShape(.rect)
				.onTapGesture(perform: reveal)
				.padding(.top, Tuning.allTileHeight + 36)
				.accessibilityHidden(true)
		}
	}
}

private struct AllHeader: View {
	let title: String
	var showsPin = false

	var body: some View {
		HStack(spacing: 4) {
			Text(title)
			if showsPin {
				Image(systemName: "pin.fill")
					.imageScale(.small)
					.transition(.opacity)
					.accessibilityLabel("Pinned")
			}
		}
		.font(.footnote.weight(.semibold))
		.foregroundStyle(.secondary)
		.padding(.leading, 20)
		.frame(maxWidth: .infinity, alignment: .leading)
		.animation(.smooth(duration: 0.3), value: showsPin)
		.accessibilityElement(children: .combine)
		.accessibilityAddTraits(.isHeader)
	}
}

/// The recent tabs come first, so they're quick to get back to.
private struct AllRecent: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	let close: () -> Void

	var body: some View {
		let items = browser.recentItems
		Section {
			ForEach(items) { item in
				let place = MenuPlace.item(item)
				Button {
					browser.open(place)
					close()
				} label: {
					Label {
						Text(place.fullTitle)
					} icon: {
						place.icon(in: catalogue)
					}
					.foregroundStyle(Color.primary)
				}
				.listRowBackground(Rectangle().fill(.ultraThinMaterial))
			}
		} header: {
			Text("Recent")
				.font(.footnote.weight(.semibold))
				.foregroundStyle(Color.secondary)
		}
	}
}

#if DEBUG
	private struct AllDebugRow: View {
		@Environment(Browser.self) private var browser
		let close: () -> Void

		var body: some View {
			Section {
				Button {
					close()
					browser.path(for: browser.tab).wrappedValue.append(.debugList)
				} label: {
					Label("Debug", systemImage: "ladybug")
						.foregroundStyle(Color.primary)
				}
				.listRowBackground(Rectangle().fill(.ultraThinMaterial))
			}
		}
	}
#endif

private struct AllEverything: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	/// The narrowest a tile gets. It grows with the text, so large text gets fewer columns.
	@ScaledMetric(relativeTo: .caption2) private var tileWidth: CGFloat = 76
	let close: () -> Void

	var body: some View {
		VStack(spacing: 32) {
			ForEach(MenuGroup.all(in: catalogue)) { group in
				VStack(spacing: 12) {
					AllHeader(title: group.title, showsPin: group.tabs.contains { ($0.hasLists || $0 == .utilities) && browser.pinnedTabs.contains($0) })
					TileGrid(minimumWidth: tileWidth) {
						// Every utility has its own tile, so the list of them isn't needed too.
						ForEach(group.places.filter { $0 != .utilities }) { place in
							AllTile(place: place, close: close)
						}
					}
				}
			}
		}
	}
}

private struct AllTile: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@ScaledMetric(relativeTo: .caption2) private var symbolSize: CGFloat = 21
	let place: MenuPlace
	let close: () -> Void

	/// Two words go on two lines, one each.
	private var title: String {
		let words = place.title.split(separator: " ")
		return words.count == 2 ? words.joined(separator: "\n") : place.title
	}

	var body: some View {
		let isPinned = place.pinnableTab.map(browser.pinnedTabs.contains) ?? false
		Button {
			browser.open(place)
			close()
		} label: {
			VStack(spacing: 8) {
				place.icon(in: catalogue)
					.font(.system(size: symbolSize))
					.frame(height: symbolSize * 1.25)
				Text(title)
					.font(.caption2)
					.multilineTextAlignment(.center)
					// A single word shrinks to fit rather than breaking in the middle.
					.lineLimit(place.title.contains(" ") ? 2 : 1)
					.minimumScaleFactor(0.75)
			}
			.padding(.top, 14)
			.padding(.horizontal, 2)
			.padding(.bottom, 6)
			.frame(maxWidth: .infinity, minHeight: Tuning.allTileHeight, maxHeight: .infinity, alignment: .top)
			.background(.ultraThinMaterial, in: .rect(cornerRadius: 18, style: .continuous))
			.overlay(alignment: .topTrailing) {
				if isPinned {
					Image(systemName: "pin.fill")
						.font(.system(size: 8))
						.foregroundStyle(.secondary)
						.padding(8)
						.transition(.opacity)
				}
			}
			.contentShape(.rect(cornerRadius: 18, style: .continuous))
		}
		.buttonStyle(.plain)
		.animation(.smooth(duration: 0.3), value: isPinned)
		.accessibilityLabel(place.fullTitle)
		.accessibilityValue(isPinned ? String(localized: "Pinned") : "")
	}
}

/// As many equal columns as fit, never fewer than two, with every tile in a row as tall as the tallest.
private struct TileGrid: Layout {
	let minimumWidth: CGFloat
	private let spacing: CGFloat = 12

	private func rows(of subviews: Subviews, in width: CGFloat) -> (tileWidth: CGFloat, columns: Int, heights: [CGFloat]) {
		let columns = max(2, Int((width + spacing) / (minimumWidth + spacing)))
		let tileWidth = max((width - spacing * CGFloat(columns - 1)) / CGFloat(columns), 0)
		let heights = stride(from: 0, to: subviews.count, by: columns).map { start in
			subviews[start ..< min(start + columns, subviews.count)]
				.map { $0.sizeThatFits(ProposedViewSize(width: tileWidth, height: nil)).height }
				.max() ?? 0
		}
		return (tileWidth, columns, heights)
	}

	func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
		// A stack also asks with no width, or an endless one, which gets four columns at their narrowest.
		var width = proposal.width ?? .infinity
		if !width.isFinite { width = minimumWidth * 4 + spacing * 3 }
		let heights = rows(of: subviews, in: width).heights
		return CGSize(width: width, height: heights.reduce(0, +) + spacing * CGFloat(max(heights.count - 1, 0)))
	}

	func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
		let grid = rows(of: subviews, in: bounds.width)
		var y = bounds.minY
		for (row, height) in grid.heights.enumerated() {
			let start = row * grid.columns
			for (column, index) in (start ..< min(start + grid.columns, subviews.count)).enumerated() {
				subviews[index].place(
					at: CGPoint(x: bounds.minX + CGFloat(column) * (grid.tileWidth + spacing), y: y),
					proposal: ProposedViewSize(width: grid.tileWidth, height: height)
				)
			}
			y += height + spacing
		}
	}
}

private extension Browser {
	func open(_ place: MenuPlace) {
		switch place {
			case let .item(item):
				switch item {
					case let .tab(tab): choose(tab)
					case let .devices(category): showDevices(category)
					case let .chips(kind): showChips(kind)
					case let .collection(list): showCollection(list)
				}
			case let .utility(kind):
				choose(.utilities)
				path(for: .utilities).wrappedValue = [.utility(kind)]
			case .utilities:
				choose(.utilities)
				path(for: .utilities).wrappedValue = []
		}
	}
}

#Preview("At rest", traits: .fixedLayout(width: 393, height: 802)) {
	AllPagePreview()
}

#Preview("At rest, dark", traits: .fixedLayout(width: 393, height: 802)) {
	AllPagePreview()
		.preferredColorScheme(.dark)
}

#Preview("Everything", traits: .fixedLayout(width: 393, height: 802)) {
	AllPagePreview(startsAtEverything: true)
}

#Preview("Everything, dark", traits: .fixedLayout(width: 393, height: 802)) {
	AllPagePreview(startsAtEverything: true)
		.preferredColorScheme(.dark)
}

#Preview("Wide, at rest", traits: .fixedLayout(width: 660, height: 700)) {
	AllPagePreview()
}

#Preview("Wide, Everything, dark", traits: .fixedLayout(width: 660, height: 700)) {
	AllPagePreview(startsAtEverything: true)
		.preferredColorScheme(.dark)
}

#Preview("Content fits", traits: .fixedLayout(width: 660, height: 2200)) {
	AllPagePreview()
}

private struct AllPagePreview: View {
	@State private var browser = Browser()
	var startsAtEverything = false

	var body: some View {
		AllPage(bottomSpace: 57, close: {}, startsAtEverything: startsAtEverything)
			.windowStyle()
			.environment(browser)
	}
}
