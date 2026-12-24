import ColorfulX
import SwiftUI

/// Asks what to download when nothing is chosen, such as on first launch. It stays open while the download runs,
/// with the total and how far it's got, then closes on its own.
struct CatalogueChooser: View {
	@State private var staged = CatalogueFiles.Selection()
	@State private var hasStaged = false

	private var store: CatalogueStore { .shared }

	var body: some View {
		ZStack {
			NavigationStack {
				CatalogueChooserList(staged: $staged)
					.toolbarTitleView("Downloads")
					.toolbar { selectionToolbar }
					.safeAreaBar(edge: .bottom) {
						CatalogueChooserBar(staged: staged)
					}
			}
			.opacity(store.isBusy ? 0 : 1)
			.allowsHitTesting(!store.isBusy)

			if store.isBusy {
				CatalogueDownloadingOverlay()
					.transition(.opacity)
			}
		}
		.animation(.easeInOut(duration: 0.35), value: store.isBusy)
		.interactiveDismissDisabled()
		.task {
			if store.manifest == nil {
				await store.loadManifest()
			}
		}
		.onAppear { stageDefaults() }
		.onChange(of: store.manifest) { stageDefaults() }
		#if os(macOS)
			.frame(minWidth: 480, minHeight: 620)
		#endif
	}

	@ToolbarContentBuilder private var selectionToolbar: some ToolbarContent {
		ToolbarItem(placement: .topBarLeadingIfAvailable) {
			Button(allSelected ? "Select None" : "Select All", systemImage: allSelected ? "circle" : "checkmark.circle") {
				withAnimation {
					let chosen = allSelected ? [] : Set(store.downloadItems.flatMap(\.collectionIDs))
					staged.collections = chosen
					staged.offlinePhotos = chosen
				}
			}
			.disabled(store.manifest == nil || store.isBusy)
			.accessibilityLabel(allSelected ? "Select none" : "Select all")
		}
	}

	private var allSelected: Bool {
		!store.downloadItems.isEmpty && store.downloadItems.allSatisfy { staged.collections.contains($0.id) }
	}

	/// Only Hardware starts chosen on first launch.
	private func stageDefaults() {
		guard !hasStaged, store.manifest != nil else { return }
		hasStaged = true
		let defaultIDs: Set<String> = store.downloadItems.first { $0.id == "devices" }?.collectionIDs
			?? store.downloadItems.first?.collectionIDs
			?? []
		let chosen = store.selection.isEmpty ? defaultIDs : store.selection.collections
		staged = CatalogueFiles.Selection(collections: chosen, offlinePhotos: chosen)
	}
}

private struct CatalogueChooserList: View {
	@Binding var staged: CatalogueFiles.Selection

	private var store: CatalogueStore { .shared }

	var body: some View {
		List {
			Section {
				CatalogueChooserHeader()
			}
			.listRowBackground(Color.clear)

			if store.manifest == nil {
				Section {
					CatalogueManifestPlaceholder()
				}
			} else {
				ForEach(store.downloadGroups) { group in
					if let title = group.title {
						Section(title) {
							rows(for: group.items)
						}
					} else {
						Section {
							rows(for: group.items)
						}
					}
				}
			}
		}
		.scrollContentBackground(.hidden)
		.contentMargins(.bottom, 20, for: .scrollContent)
		.disabled(store.isBusy)
	}

	private func rows(for items: [CatalogueDownloadItem]) -> some View {
		ForEach(items) { item in
			CatalogueCollectionRow(
				item: item,
				isDownloaded: binding(for: item),
				onDevice: nil
			)
		}
	}

	private func binding(for item: CatalogueDownloadItem) -> Binding<Bool> {
		Binding {
			staged.collections.contains(item.id)
		} set: { isOn in
			withAnimation {
				if isOn {
					staged.collections.formUnion(item.collectionIDs)
					staged.offlinePhotos.formUnion(item.collectionIDs)
				} else {
					staged.collections.subtract(item.collectionIDs)
					staged.offlinePhotos.subtract(item.collectionIDs)
				}
			}
		}
	}
}

/// The big picture at the top of the chooser.
private struct CatalogueChooserHeader: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		VStack(spacing: 12) {
			Image(systemName: "square.and.arrow.down.fill")
				.font(.system(size: 48, weight: .semibold))
				.foregroundStyle(.tint)
				.symbolEffect(.bounce, options: .nonRepeating, isActive: !reduceMotion)
				.padding(.vertical, 8)
				.accessibilityHidden(true)

			Text("Choose what to download")
				.font(.title2.weight(.semibold))
				.multilineTextAlignment(.center)
			Text("Pomology downloads its catalogue, so it's always current. Pick what you'd like. You can change it any time in Settings.")
				.font(.callout)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
		}
		.frame(maxWidth: .infinity)
		.padding(.vertical, 6)
	}
}

/// Shown while the list of downloads loads, or when it can't.
private struct CatalogueManifestPlaceholder: View {
	private var store: CatalogueStore { .shared }

	var body: some View {
		VStack(spacing: 12) {
			if store.isOffline || store.lastError != nil {
				Image(systemName: store.isOffline ? "wifi.slash" : "exclamationmark.triangle")
					.font(.largeTitle)
					.foregroundStyle(.secondary)
					.symbolEffect(.pulse, options: .repeat(.continuous))
				Text(store.isOffline ? "Connect to the internet to see what's available." : (store.lastError ?? ""))
					.font(.callout)
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
				Button("Try Again", systemImage: "arrow.clockwise") {
					Task { await store.loadManifest() }
				}
				.buttonStyle(.glass)
			} else {
				ProgressView()
				Text("Loading what's available")
					.font(.callout)
					.foregroundStyle(.secondary)
			}
		}
		.frame(maxWidth: .infinity)
		.padding(.vertical, 20)
	}
}

/// Full-screen centred progress UI shown over an animated `ColorfulView` while the catalogue downloads.
private struct CatalogueDownloadingOverlay: View {
	/// The last busy phase, so the wording holds while the overlay fades out.
	@State private var phase = CatalogueStore.shared.phase
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		ZStack {
			ColorfulView(color: .appleIntelligence)
				.ignoresSafeArea()
			Color.black.opacity(0.28)
				.ignoresSafeArea()

			VStack(spacing: 16) {
				TimelineView(.animation(paused: reduceMotion)) { context in
					let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.0) / 2.0
					Image(systemName: "timelapse")
						.font(.system(size: 56, weight: .semibold))
						.foregroundStyle(.white)
						.rotationEffect(.degrees(turn * 360))
				}
				.accessibilityHidden(true)

				Text(phase.title)
					.font(.title2.weight(.semibold))
					.foregroundStyle(.white)
					.multilineTextAlignment(.center)
					.contentTransition(.interpolate)

				if let fraction = phase.fraction {
					let percent = Int((fraction * 100).rounded())
					Text("\(percent)%")
						.font(.system(size: 44, weight: .bold, design: .rounded))
						.foregroundStyle(.white)
						.monospacedDigit()
						.contentTransition(.numericText(value: Double(percent)))
						.animation(.snappy, value: percent)
				}

				progressDetail
					.font(.callout)
					.foregroundStyle(.white.opacity(0.85))
					.monospacedDigit()

				Button("Cancel", role: .cancel) {
					CatalogueStore.shared.cancelDownload()
				}
				.buttonStyle(.glass)
				.controlSize(.large)
				.foregroundStyle(.white)
				.padding(.top, 8)
			}
			.padding(32)
			.accessibilityElement(children: .combine)
		}
		.onChange(of: CatalogueStore.shared.phase, initial: true) { _, new in
			if new.isBusy { phase = new }
		}
	}

	@ViewBuilder private var progressDetail: some View {
		if case let .working(progress) = phase {
			switch progress.unit {
				case .bytes:
					let completedMB = Int((Double(progress.completed) / 1_000_000).rounded())
					let totalMB = max(1, Int((Double(progress.total) / 1_000_000).rounded()))
					Text("\(completedMB) of \(totalMB) MB")
						.contentTransition(.numericText(value: Double(completedMB)))
						.animation(.snappy, value: completedMB)
				case .files:
					Text("\(progress.completed) of \(progress.total) files")
						.contentTransition(.numericText(value: Double(progress.completed)))
						.animation(.snappy, value: progress.completed)
			}
		} else {
			Text(phase.detail)
		}
	}
}

/// The total to download and the button at the bottom of the chooser.
private struct CatalogueChooserBar: View {
	let staged: CatalogueFiles.Selection

	private var store: CatalogueStore { .shared }

	var body: some View {
		let panelShape = ConcentricRectangle(corners: .concentric(minimum: 30), isUniform: false)
		VStack(spacing: 16) {
			VStack(spacing: 4) {
				HStack {
					Text("Total")
						.font(.headline)
					Spacer()
					Text(estimate.total.formattedSize)
						.font(.headline)
						.monospacedDigit()
						.contentTransition(.numericText(value: Double(estimate.total)))
				}
				if let error = store.lastError {
					Text(error)
						.font(.caption)
						.foregroundStyle(.orange)
						.frame(maxWidth: .infinity, alignment: .leading)
				}
			}
			.padding(.horizontal, 8)
			.padding(.top, 4)
			.accessibilityElement(children: .combine)

			Button(role: .confirm) {
				store.choose(staged)
			} label: {
				Label(store.lastError == nil ? "Download" : "Try Again", systemImage: "arrow.down.circle.fill")
					.foregroundStyle(Color.onAccent)
					.frame(maxWidth: .infinity)
			}
			.buttonStyle(.glassProminent)
			.controlSize(.large)
			.disabled(staged.isEmpty || store.manifest == nil)
			.accessibilityHint("Downloads what you've chosen")
		}
		.animation(.smooth, value: estimate.total)
		.padding(16)
		.clipShape(panelShape)
		.glassEffect(.regular.interactive(), in: panelShape)
		.padding([.horizontal, .bottom], 12)
		.ignoresSafeArea(edges: .bottom)
	}

	private var estimate: CatalogueEstimate {
		CatalogueEstimate(selection: staged, manifest: store.manifest)
	}
}

/// How much a selection downloads. Data comes as one pack when there's a lot of it, so it's never more than the pack.
struct CatalogueEstimate {
	let data: Int64
	let photos: Int64
	let models: Int64

	init(selection: CatalogueFiles.Selection, manifest: RemoteCatalogue.Manifest?) {
		guard let manifest, !selection.isEmpty else {
			data = 0
			photos = 0
			models = 0
			return
		}
		let required = CatalogueSync.requiredIDs(in: manifest)
		let chosen = manifest.collections.filter { required.contains($0.id) || selection.collections.contains($0.id) }
		let raw = chosen.reduce(0) { $0 + $1.data.bytes }
		let files = chosen.reduce(0) { $0 + $1.data.files }
		data = Int64(files > 40 ? min(raw, manifest.data.packBytes) : raw)
		photos = Int64(chosen.reduce(0) { $0 + Cleared.pictureBytes($1).photos })
		models = Int64(chosen.reduce(0) { $0 + Cleared.pictureBytes($1).models })
	}

	var total: Int64 { data + photos + models }
}

extension ToolbarItemPlacement {
	/// The leading corner, which only iOS's bar has. Elsewhere it goes where the platform puts a secondary action.
	static var topBarLeadingIfAvailable: ToolbarItemPlacement {
		#if os(iOS)
			.topBarLeading
		#else
			.automatic
		#endif
	}
}
