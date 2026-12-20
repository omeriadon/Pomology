import SwiftUI
import UniformTypeIdentifiers
#if os(iOS)
	import Photos
	import UIKit
#elseif os(macOS)
	import AppKit
#endif

/// Fetches a wallpaper's original file for viewing at full size, saving and sharing. Wallpapers don't ship in the app.
enum WallpaperImageLoader {
	/// The original file, downloaded the first time it's asked for.
	static func file(named asset: String) async -> URL? {
		await CatalogueImages.file(for: CatalogueImages.Key(asset: asset, dark: false, quality: .original))
	}
}

/// A wallpaper to share, fetched only when someone shares it, under the wallpaper's own name.
struct WallpaperFile: Transferable {
	let asset: String
	let name: String

	static var transferRepresentation: some TransferRepresentation {
		FileRepresentation(exportedContentType: .image) { wallpaper in
			guard let source = await WallpaperImageLoader.file(named: wallpaper.asset) else {
				throw CocoaError(.fileNoSuchFile)
			}
			let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
			try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
			let copy = folder.appending(path: "\(wallpaper.name).\(source.pathExtension)")
			try FileManager.default.copyItem(at: source, to: copy)
			return SentTransferredFile(copy)
		}
	}
}

/// One wallpaper tile used in the Wallpapers browser and on Device and System pages.
struct WallpaperCard: View {
	@Environment(\.colorScheme) private var colorScheme
	let wallpaper: Wallpaper
	let subtitle: String?
	let action: () -> Void

	private var previewAsset: String {
		if colorScheme == .dark, let dark = wallpaper.darkAsset {
			return dark
		}
		return wallpaper.asset
	}

	var body: some View {
		Button(action: action) {
			VStack(alignment: .leading, spacing: 8) {
				ZStack(alignment: .topTrailing) {
					CatalogueImage(previewAsset, contentMode: .fill)
						.frame(minWidth: 0, maxWidth: .infinity)
						.aspectRatio(0.75, contentMode: .fit)
						.clipped()
						.clipShape(.rect(cornerRadius: 14, style: .continuous))
						.overlay {
							RoundedRectangle(cornerRadius: 14, style: .continuous)
								.strokeBorder(.primary.opacity(0.1), lineWidth: 1)
						}

					if wallpaper.hasDarkVariant {
						Image(systemName: "circle.lefthalf.filled")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.white)
							.padding(6)
							.background(.ultraThinMaterial, in: Circle())
							.environment(\.colorScheme, .dark)
							.padding(8)
							.accessibilityLabel("Light and dark versions")
					}
				}

				VStack(alignment: .leading, spacing: 2) {
					Text(wallpaper.name)
						.font(.subheadline.weight(.medium))
						.foregroundStyle(.primary)
						.lineLimit(1)
					if let subtitle, !subtitle.isEmpty {
						Text(subtitle)
							.font(.caption)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				}
			}
			.contentShape(.rect)
		}
		.buttonStyle(.plain)
	}
}

/// The wallpapers on a Device or System page: a card that opens them all in a sheet.
struct WallpapersButton: View {
	@Environment(\.colorScheme) private var colorScheme
	@State private var isShowing = false
	let wallpapers: [Wallpaper]

	var body: some View {
		ShowcaseCard(title: "Wallpapers") {
			isShowing = true
		} pictures: {
			ForEach(wallpapers) { wallpaper in
				CatalogueImage(colorScheme == .dark ? wallpaper.darkAsset ?? wallpaper.asset : wallpaper.asset)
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

extension View {
	/// Opens a wallpaper over the whole screen, or in a sheet on the Mac.
	func wallpaperViewer(_ selected: Binding<Wallpaper?>) -> some View {
		#if os(iOS)
			fullScreenCover(item: selected) { wallpaper in
				WallpaperViewer(wallpaper: wallpaper)
					.hidesTabBar()
			}
		#else
			sheet(item: selected) { wallpaper in
				WallpaperViewer(wallpaper: wallpaper)
					.frame(minWidth: 720, idealWidth: 960, minHeight: 540, idealHeight: 720)
			}
		#endif
	}
}

/// Full-screen wallpaper viewer with overlaid Light/Dark toggle, Save and Share controls.
struct WallpaperViewer: View {
	@Environment(\.dismiss) private var dismiss
	@Environment(\.catalogue) private var catalogue
	@Environment(\.colorScheme) private var colorScheme
	let wallpaper: Wallpaper

	@State private var showsDark = false
	@State private var showsControls = true
	@State private var saveMessage: String?

	/// A wallpaper for this kind of device fills the screen, as it would when it's set. Any other shows whole.
	private var fillsScreen: Bool {
		catalogue.deviceCategories(for: wallpaper).contains(CurrentDevice.category)
	}

	private var activeAsset: String {
		if showsDark, let dark = wallpaper.darkAsset {
			return dark
		}
		return wallpaper.asset
	}

	var body: some View {
		ZStack {
			Color.black.ignoresSafeArea()

			Color.clear
				.overlay {
					CatalogueImage(asset: activeAsset, quality: .original, contentMode: fillsScreen ? .fill : .fit) {
						ProgressView()
							.tint(.white)
							.accessibilityLabel("Loading wallpaper")
					}
				}
				.clipped()
				.ignoresSafeArea()
				.contentShape(.rect)
				.onTapGesture {
					withAnimation(.easeInOut(duration: 0.2)) {
						showsControls.toggle()
					}
				}

			// Always there, so hiding runs the same fade as showing.
			VStack {
				topBar
				Spacer()
				bottomBar
			}
			.padding(20)
			.opacity(showsControls ? 1 : 0)
			.allowsHitTesting(showsControls)
			.accessibilityHidden(!showsControls)

			if let saveMessage {
				VStack {
					Spacer()
					Label(saveMessage, systemImage: "checkmark.circle.fill")
						.font(.subheadline.weight(.medium))
						.foregroundStyle(.white)
						.padding(.horizontal, 16)
						.padding(.vertical, 10)
						.glassEffect(.clear.interactive(), in: .capsule)
						.padding(.bottom, 96)
				}
				.transition(.opacity)
			}
		}
		// White symbols and text on glass that stays dark, whatever the app's appearance.
		.environment(\.colorScheme, .dark)
		.onAppear {
			showsDark = colorScheme == .dark && wallpaper.hasDarkVariant
		}
		#if os(iOS)
		.toolbarVisibility(showsControls ? .automatic : .hidden, for: .statusBar)
		#endif
	}

	private var topBar: some View {
		HStack(alignment: .center, spacing: 12) {
			Text(wallpaper.name)
				.font(.headline)
				.foregroundStyle(.white)
				.padding(.horizontal, 16)
				.padding(.vertical, 10)
				.glassEffect(.clear, in: .capsule)

			Spacer()

			if wallpaper.hasDarkVariant {
				Button {
					withAnimation(.easeInOut(duration: 0.2)) {
						showsDark.toggle()
					}
				} label: {
					Label(showsDark ? "Dark" : "Light", systemImage: showsDark ? "moon.fill" : "sun.max.fill")
						.font(.subheadline.weight(.medium))
						.foregroundStyle(.white)
						.padding(.horizontal, 12)
						.padding(.vertical, 8)
						.glassEffect(.clear.interactive(), in: .capsule)
				}
				.buttonStyle(.plain)
			}

			Button {
				dismiss()
			} label: {
				Image(systemName: "xmark")
					.font(.body.weight(.semibold))
					.foregroundStyle(.white)
					.frame(width: 36, height: 36)
					.glassEffect(.clear.interactive(), in: .circle)
			}
			.buttonStyle(.plain)
			.accessibilityLabel("Close")
		}
	}

	private var bottomBar: some View {
		HStack(spacing: 12) {
			Button {
				saveImage()
			} label: {
				Label("Save", systemImage: "square.and.arrow.down")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.white)
					.padding(.horizontal, 18)
					.padding(.vertical, 11)
					.glassEffect(.clear.interactive(), in: .capsule)
			}
			.buttonStyle(.plain)

			ShareLink(
				item: WallpaperFile(asset: activeAsset, name: wallpaper.name),
				preview: SharePreview(wallpaper.name, image: Image(catalogueAsset: activeAsset))
			) {
				Label("Share", systemImage: "square.and.arrow.up")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.white)
					.padding(.horizontal, 18)
					.padding(.vertical, 11)
					.glassEffect(.clear.interactive(), in: .capsule)
			}
			.buttonStyle(.plain)
		}
	}

	private func saveImage() {
		Task {
			guard let file = await WallpaperImageLoader.file(named: activeAsset) else {
				showToast("Couldn't download wallpaper")
				return
			}
			save(file)
		}
	}

	private func save(_ file: URL) {
		#if os(iOS)
			PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
				guard status == .authorized || status == .limited else {
					Task { @MainActor in showToast("Allow Photos access in Settings") }
					return
				}
				PHPhotoLibrary.shared().performChanges {
					PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: file)
				} completionHandler: { success, _ in
					Task { @MainActor in
						showToast(success ? "Saved to Photos" : "Couldn't save wallpaper")
					}
				}
			}
		#elseif os(macOS)
			guard let image = NSImage(contentsOf: file),
			      let tiff = image.tiffRepresentation,
			      let rep = NSBitmapImageRep(data: tiff),
			      let png = rep.representation(using: .png, properties: [:])
			else {
				showToast("Couldn't load wallpaper")
				return
			}
			let panel = NSSavePanel()
			panel.allowedContentTypes = [.png]
			let suffix = showsDark ? " Dark" : (wallpaper.hasDarkVariant ? " Light" : "")
			panel.nameFieldStringValue = "\(wallpaper.name)\(suffix).png"
			panel.begin { response in
				guard response == .OK, let url = panel.url else { return }
				do {
					try png.write(to: url)
					Task { @MainActor in showToast("Saved") }
				} catch {
					Task { @MainActor in showToast("Couldn't save wallpaper") }
				}
			}
		#endif
	}

	private func showToast(_ text: String) {
		withAnimation { saveMessage = text }
		Task {
			try? await Task.sleep(for: .seconds(2))
			withAnimation {
				if saveMessage == text { saveMessage = nil }
			}
		}
	}
}
