import SwiftUI

/// The wallpapers on a Device or System page: a card that opens them all in a sheet.
struct WallpapersButton: View {
	@Environment(\.colorScheme) private var colorScheme
	@State private var isShowing = false
	let wallpapers: [Wallpaper]

	var body: some View {
		ShowcaseCard(title: "Wallpapers") {
			isShowing = true
		} pictures: {
			ForEach(wallpapers.prefix(ShowcasePicture.limit)) { wallpaper in
				ShowcasePicture(asset: colorScheme == .dark ? wallpaper.darkAsset ?? wallpaper.asset : wallpaper.asset)
					.clipShape(.rect(cornerRadius: 10, style: .continuous))
			}
		}
		.sheet(isPresented: $isShowing) {
			WallpapersSheet(wallpapers: wallpapers)
		}
	}
}

private struct WallpapersSheet: View {
	@State private var selected: Wallpaper?
	let wallpapers: [Wallpaper]

	var body: some View {
		TwoColumnSheet(title: "Wallpapers") {
			ForEach(wallpapers) { wallpaper in
				WallpaperCard(wallpaper: wallpaper, subtitle: nil) { selected = wallpaper }
			}
		}
		.wallpaperViewer($selected)
	}
}
