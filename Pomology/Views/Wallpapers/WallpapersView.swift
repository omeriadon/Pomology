import SwiftUI

/// Every stock Apple wallpaper in the catalogue, deduplicated and grouped by device family or OS.
struct WallpapersView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var query = ""
	@State private var filter: Wallpaper.Group?
	@State private var selected: Wallpaper?

	private var tokens: [String] { query.split(separator: " ").map(String.init) }

	private var visibleCollections: [WallpaperCollection] {
		let base = filter.map { group in catalogue.wallpaperCollections.filter { $0.group == group } } ?? catalogue.wallpaperCollections
		guard !tokens.isEmpty else { return base }
		return base.compactMap { collection in
			let matched = collection.wallpapers.filter { matches($0) }
			return matched.isEmpty ? nil : WallpaperCollection(id: collection.id, title: collection.title, group: collection.group, wallpapers: matched)
		}
	}

	var body: some View {
		let collections = visibleCollections
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 28) {
				filterBar

				ForEach(collections) { collection in
					VStack(alignment: .leading, spacing: 12) {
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

						LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 220), spacing: 16)], spacing: 18) {
							ForEach(collection.wallpapers) { wallpaper in
								WallpaperCard(wallpaper: wallpaper, subtitle: subtitle(for: wallpaper)) {
									selected = wallpaper
								}
							}
						}
					}
				}

				if tokens.isEmpty, filter == nil, !catalogue.wallpapers.isEmpty {
					Text("\(catalogue.wallpapers.count) unique wallpapers")
						.font(.footnote)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity)
						.padding(.top, 8)
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 16)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.overlay {
			if collections.isEmpty {
				if catalogue.wallpapers.isEmpty {
					ContentUnavailableView("No Wallpapers Yet", systemImage: "photo.on.rectangle.angled")
				} else {
					ContentUnavailableView.search(text: query)
				}
			}
		}
		.searchable(text: $query, prompt: Text("Search wallpapers, devices or OS"))
		.requiresCatalogue(["wallpapers-iphone", "wallpapers-ipad", "wallpapers-mac", "wallpapers-system"], title: "Wallpapers")
		.toolbarTitleView("Wallpapers")
		#if os(iOS)
			.fullScreenCover(item: $selected) { wallpaper in
				WallpaperViewer(wallpaper: wallpaper)
			}
		#else
			.sheet(item: $selected) { wallpaper in
				WallpaperViewer(wallpaper: wallpaper)
					.frame(minWidth: 720, idealWidth: 960, minHeight: 540, idealHeight: 720)
			}
		#endif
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

	private func matches(_ wallpaper: Wallpaper) -> Bool {
		let devices = wallpaper.deviceIDs.compactMap { catalogue.device($0)?.name }
		let systems = wallpaper.systemIDs.compactMap { catalogue.system($0)?.title }
		let haystack = ([wallpaper.name] + devices + systems).joined(separator: " ")
		return tokens.allSatisfy { haystack.localizedStandardContains($0) }
	}

	private func subtitle(for wallpaper: Wallpaper) -> String? {
		let systems = wallpaper.systemIDs.compactMap { catalogue.system($0)?.title }
		let devices = wallpaper.deviceIDs.compactMap { catalogue.device($0)?.name }
		let items = systems + devices
		guard let first = items.first else { return nil }
		return items.count > 1 ? "\(first) +\(items.count - 1)" : first
	}
}
