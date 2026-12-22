import SwiftUI

/// Every stock Apple wallpaper in the catalogue, deduplicated and grouped by device family or OS.
struct WallpapersView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var query = ""
	@State private var filter: Wallpaper.Group?

	private var tokens: [String] { query.split(separator: " ").map(String.init) }

	private var visibleCollections: [WallpaperCollection] {
		let base = filter.map { group in catalogue.wallpaperCollections.filter { $0.group == group } } ?? catalogue.wallpaperCollections
		guard !tokens.isEmpty else { return base }
		return base.compactMap { collection in
			let matched = FuzzyTextSearch.rank(collection.wallpapers, query: query) { searchFields(for: $0) }
			return matched.isEmpty ? nil : WallpaperCollection(id: collection.id, title: collection.title, group: collection.group, wallpapers: matched)
		}
	}

	var body: some View {
		let collections = visibleCollections
		WallpapersScrollContent(
			collections: collections,
			query: query,
			showsFooter: tokens.isEmpty && filter == nil && !catalogue.wallpapers.isEmpty,
			totalCount: catalogue.wallpapers.count,
			filter: $filter
		)
		.searchable(text: $query, prompt: Text("Search wallpapers, devices or OS"))
		.commandsSearchFocus()
		.requiresCatalogue(["wallpapers-iphone", "wallpapers-ipad", "wallpapers-mac", "wallpapers-system"], title: "Wallpapers")
		.toolbarTitleView("Wallpapers")
	}

	private func searchFields(for wallpaper: Wallpaper) -> [String] {
		let devices = wallpaper.deviceIDs.compactMap { catalogue.device($0)?.name }
		let systems = wallpaper.systemIDs.compactMap { catalogue.system($0)?.title }
		let year = wallpaper.year.map { [String($0)] } ?? []
		return [wallpaper.name] + devices + systems + year
	}
}

/// Holds `selected` separately so tapping a wallpaper doesn't re-filter and re-rank every collection.
private struct WallpapersScrollContent: View {
	@Environment(\.catalogue) private var catalogue
	let collections: [WallpaperCollection]
	let query: String
	let showsFooter: Bool
	let totalCount: Int
	@Binding var filter: Wallpaper.Group?
	@State private var selected: Wallpaper?

	var body: some View {
		ScrollView {
			// Headers and grids are direct children, so a grid further down isn't built until it's scrolled to.
			LazyVStack(alignment: .leading, spacing: 0) {
				filterBar

				ForEach(collections) { collection in
					HStack(alignment: .firstTextBaseline) {
						Label(collection.title, systemImage: collection.group.symbol)
							.font(.title2.bold())
							.accessibilityAddTraits(.isHeader)
						Spacer()
						Text("\(collection.wallpapers.count)")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.monospacedDigit()
					}
					.padding(.top, 28)

					LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 220), spacing: 16)], spacing: 18) {
						ForEach(collection.wallpapers) { wallpaper in
							WallpaperCard(wallpaper: wallpaper, subtitle: subtitle(for: wallpaper)) {
								selected = wallpaper
							}
						}
					}
					.padding(.top, 12)
				}

				if showsFooter {
					Text("\(totalCount) unique wallpapers")
						.font(.footnote)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity)
						.padding(.top, 36)
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 16)
		}
		.overlay {
			if collections.isEmpty {
				if totalCount == 0 {
					ContentUnavailableView("No Wallpapers Yet", systemImage: "photo.on.rectangle.angled")
				} else {
					ContentUnavailableView.search(text: query)
				}
			}
		}
		.wallpaperViewer($selected)
	}

	private var filterBar: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				chip("All", isSelected: filter == nil) { filter = nil }
				ForEach(Wallpaper.Group.allCases) { group in
					chip(group.title, isSelected: filter == group) {
						filter = filter == group ? nil : group
					}
				}
			}
		}
	}

	private func chip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
		Button(action: action) {
			Text(title)
				.font(.subheadline.weight(.medium))
				.padding(.horizontal, 14)
				.padding(.vertical, 7)
				.background(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.tertiary), in: Capsule())
				.foregroundStyle(isSelected ? .white : .primary)
		}
		.buttonStyle(.plain)
	}

	private func subtitle(for wallpaper: Wallpaper) -> String? {
		let systems = wallpaper.systemIDs.compactMap { catalogue.system($0)?.title }
		let devices = wallpaper.deviceIDs.compactMap { catalogue.device($0)?.name }
		let items = systems + devices
		guard let first = items.first else { return nil }
		return items.count > 1 ? "\(first) +\(items.count - 1)" : first
	}
}
