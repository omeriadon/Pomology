import SwiftUI

// MARK: Chooser

/// Asks what to download when nothing is chosen, such as on first launch. It stays open while the download runs,
/// with the total and how far it's got, then closes on its own.
struct CatalogueChooser: View {
	@State private var staged = CatalogueFiles.Selection()
	@State private var hasStaged = false

	private var store: CatalogueStore { .shared }

	var body: some View {
		NavigationStack {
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
					ForEach(CatalogueGroup.groups(of: store.collections)) { group in
						Section(group.title) {
							ForEach(group.collections) { collection in
								CatalogueCollectionRow(
									collection: collection,
									isDownloaded: binding(for: collection, offline: false),
									keepsPhotosOffline: binding(for: collection, offline: true),
									onDevice: nil
								)
							}
						}
					}
				}
			}
			.scrollContentBackground(.hidden)
			.disabled(store.isBusy)
			.navigationTitle("Downloads")
			.toolbarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .topBarLeadingIfAvailable) {
					Button(allSelected ? "Select None" : "Select All", systemImage: allSelected ? "circle" : "checkmark.circle") {
						withAnimation(.smooth) {
							staged.collections = allSelected ? [] : Set(store.collections.map(\.id))
							staged.offlinePhotos = staged.offlinePhotos.intersection(staged.collections)
						}
					}
					.disabled(store.manifest == nil || store.isBusy)
					.accessibilityLabel(allSelected ? "Select none" : "Select all")
				}
			}
			.safeAreaBar(edge: .bottom) {
				CatalogueChooserBar(staged: staged)
			}
		}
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

	private var allSelected: Bool {
		!store.collections.isEmpty && store.collections.allSatisfy { staged.collections.contains($0.id) }
	}

	/// Everything's data starts chosen, as it's small, and photos download as they're shown.
	private func stageDefaults() {
		guard !hasStaged, store.manifest != nil else { return }
		hasStaged = true
		staged = store.selection.isEmpty
			? CatalogueFiles.Selection(collections: Set(store.collections.map(\.id)), offlinePhotos: [])
			: store.selection
	}

	private func binding(for collection: RemoteCatalogue.Collection, offline: Bool) -> Binding<Bool> {
		Binding {
			offline ? staged.offlinePhotos.contains(collection.id) : staged.collections.contains(collection.id)
		} set: { isOn in
			withAnimation(.smooth) {
				if offline {
					if isOn {
						staged.offlinePhotos.insert(collection.id)
					} else {
						staged.offlinePhotos.remove(collection.id)
					}
				} else if isOn {
					staged.collections.insert(collection.id)
				} else {
					staged.collections.remove(collection.id)
					staged.offlinePhotos.remove(collection.id)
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
			ZStack {
				Circle()
					.fill(RadialGradient(colors: [Color.appAccent.opacity(0.45), .clear], center: .center, startRadius: 0, endRadius: 80))
					.frame(width: 170, height: 170)
					.blur(radius: 14)
				Image(systemName: "square.stack.3d.down.forward.fill")
					.font(.system(size: 48, weight: .semibold))
					.foregroundStyle(.tint)
					.symbolEffect(.bounce, options: .nonRepeating, isActive: !reduceMotion)
			}
			.frame(height: 110)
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

/// The total to download and the button, which turns into the progress while it runs.
private struct CatalogueChooserBar: View {
	let staged: CatalogueFiles.Selection
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	private var store: CatalogueStore { .shared }

	var body: some View {
		VStack(spacing: 12) {
			if store.isBusy {
				HStack(spacing: 14) {
					CatalogueProgressRing(phase: store.phase, lineWidth: 4.5)
						.font(.system(size: 16, weight: .bold))
						.frame(width: 46, height: 46)
					VStack(alignment: .leading, spacing: 2) {
						Text(store.phase.title)
							.font(.headline)
							.contentTransition(.interpolate)
						Text(store.phase.detail)
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.monospacedDigit()
							.contentTransition(.numericText(value: store.phase.fraction ?? 0))
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					if let fraction = store.phase.fraction {
						Text(fraction, format: .percent.precision(.fractionLength(0)))
							.font(.title3.weight(.semibold))
							.monospacedDigit()
							.foregroundStyle(.tint)
							.contentTransition(.numericText(value: fraction))
					}
				}
				.accessibilityElement(children: .combine)
				.transition(.blurOpacity)
			} else {
				VStack(spacing: 2) {
					HStack {
						Text("Total")
							.font(.headline)
						Spacer()
						Text(estimate.total, format: .byteCount(style: .file))
							.font(.headline)
							.monospacedDigit()
							.contentTransition(.numericText(value: Double(estimate.total)))
					}
					HStack {
						Text(estimate.breakdown)
							.font(.caption)
							.foregroundStyle(.secondary)
							.contentTransition(.interpolate)
						Spacer()
					}
					if let error = store.lastError {
						Text(error)
							.font(.caption)
							.foregroundStyle(.orange)
							.frame(maxWidth: .infinity, alignment: .leading)
					}
				}
				.accessibilityElement(children: .combine)

				Button(role: .confirm) {
					store.choose(staged)
				} label: {
					Label(store.lastError == nil ? "Download" : "Try Again", systemImage: "arrow.down.circle.fill")
						.frame(maxWidth: .infinity)
				}
				.buttonStyle(.glassProminent)
				.controlSize(.large)
				.disabled(staged.isEmpty || store.manifest == nil)
				.accessibilityHint("Downloads what you've chosen")
				.transition(.blurOpacity)
			}
		}
		.animation(.smooth, value: store.isBusy)
		.animation(.smooth, value: estimate.total)
		.padding(16)
		.background {
			if store.isBusy, !reduceMotion {
				CatalogueShimmer()
			}
		}
		.glassEffect(.regular, in: .rect(cornerRadius: 28))
		.padding(.horizontal, 12)
		.padding(.bottom, 8)
	}

	private var estimate: CatalogueEstimate {
		CatalogueEstimate(selection: staged, manifest: store.manifest)
	}
}

/// How much a selection downloads. Data comes as one pack when there's a lot of it, so it's never more than the pack.
struct CatalogueEstimate {
	let data: Int64
	let photos: Int64

	init(selection: CatalogueFiles.Selection, manifest: RemoteCatalogue.Manifest?) {
		guard let manifest else {
			data = 0
			photos = 0
			return
		}
		let chosen = manifest.collections.filter { $0.required || selection.collections.contains($0.id) }
		let raw = chosen.reduce(0) { $0 + $1.data.bytes }
		let files = chosen.reduce(0) { $0 + $1.data.files }
		data = Int64(files > 40 ? min(raw, manifest.data.packBytes) : raw)
		photos = Int64(manifest.collections
			.filter { selection.collections.contains($0.id) && selection.offlinePhotos.contains($0.id) }
			.reduce(0) { $0 + $1.photos.bytes })
	}

	var total: Int64 { data + photos }

	var breakdown: String {
		let dataText = "\(data.formatted(.byteCount(style: .file))) of data"
		guard photos > 0 else {
			return "\(dataText). Photos download as you look at them."
		}
		return "\(dataText) and \(photos.formatted(.byteCount(style: .file))) of photos"
	}
}

// MARK: Rows

/// Collections under one heading, such as Devices.
struct CatalogueGroup: Identifiable {
	let title: String
	let collections: [RemoteCatalogue.Collection]

	var id: String { title }

	/// In the order the server lists them.
	static func groups(of collections: [RemoteCatalogue.Collection]) -> [CatalogueGroup] {
		var order: [String] = []
		var byGroup: [String: [RemoteCatalogue.Collection]] = [:]
		for collection in collections {
			if byGroup[collection.group] == nil {
				order.append(collection.group)
			}
			byGroup[collection.group, default: []].append(collection)
		}
		return order.map { CatalogueGroup(title: $0, collections: byGroup[$0] ?? []) }
	}
}

/// One collection: whether it's downloaded, how big it is, and whether its photos are kept offline.
struct CatalogueCollectionRow: View {
	let collection: RemoteCatalogue.Collection
	@Binding var isDownloaded: Bool
	@Binding var keepsPhotosOffline: Bool
	/// What it takes on this device, shown in Downloads once it's there.
	let onDevice: Int64?

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			Toggle(isOn: $isDownloaded) {
				HStack(spacing: 12) {
					Image(systemName: collection.symbol)
						.font(.body.weight(.semibold))
						.foregroundStyle(isDownloaded ? Color.white : Color.secondary)
						.frame(width: 34, height: 34)
						.background {
							RoundedRectangle(cornerRadius: 9, style: .continuous)
								.fill(isDownloaded ? AnyShapeStyle(Color.appAccent.gradient) : AnyShapeStyle(.quaternary))
						}
						.contentTransition(.symbolEffect(.replace))
						.accessibilityHidden(true)
					VStack(alignment: .leading, spacing: 1) {
						Text(collection.title)
						Text(detail)
							.font(.caption)
							.foregroundStyle(.secondary)
							.monospacedDigit()
					}
				}
			}
			.accessibilityLabel(collection.title)
			.accessibilityValue(isDownloaded ? "Downloaded" : "Not downloaded")
			.accessibilityHint(detail)

			if isDownloaded, collection.photos.count > 0 {
				Toggle(isOn: $keepsPhotosOffline) {
					Label {
						Text("Keep \(collection.photos.count) photos offline")
							.font(.subheadline)
						Text(Int64(collection.photos.bytes), format: .byteCount(style: .file))
							.font(.caption)
							.foregroundStyle(.secondary)
					} icon: {
						Image(systemName: keepsPhotosOffline ? "photo.stack.fill" : "photo.stack")
							.contentTransition(.symbolEffect(.replace))
					}
				}
				.padding(.leading, 46)
				.transition(.opacity.combined(with: .move(edge: .top)))
				.accessibilityLabel("Keep \(collection.title) photos offline")
			}
		}
		.animation(.smooth, value: isDownloaded)
	}

	private var detail: String {
		if let onDevice, onDevice > 0 {
			return "\(onDevice.formatted(.byteCount(style: .file))) on this device"
		}
		let data = Int64(collection.data.bytes).formatted(.byteCount(style: .file))
		guard collection.photos.count > 0 else {
			return data
		}
		return "\(data) · \(collection.photos.count) photos, \(Int64(collection.photos.bytes).formatted(.byteCount(style: .file)))"
	}
}

// MARK: Downloads

/// Where the downloads are managed: each collection with its size on this device, to add or remove,
/// plus the photo cache and a check for updates.
struct CatalogueDownloadsSheet: View {
	@Environment(\.dismiss) private var dismiss
	@State private var confirmsClearing = false

	private var store: CatalogueStore { .shared }

	var body: some View {
		NavigationStack {
			List {
				Section {
					CatalogueStatusHeader()
				}
				.listRowBackground(Color.clear)

				ForEach(CatalogueGroup.groups(of: store.collections)) { group in
					Section(group.title) {
						ForEach(group.collections) { collection in
							CatalogueCollectionRow(
								collection: collection,
								isDownloaded: Binding {
									store.selection.collections.contains(collection.id)
								} set: { isOn in
									store.setDownloaded(isOn, for: collection)
								},
								keepsPhotosOffline: Binding {
									store.selection.offlinePhotos.contains(collection.id)
								} set: { isOn in
									store.setPhotosOffline(isOn, for: collection)
								},
								onDevice: store.usage[collection.id]
							)
						}
					}
				}

				storage
				source
			}
			.scrollContentBackground(.hidden)
			.navigationTitle("Downloads")
			.toolbarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button(role: .cancel) { dismiss() } label: {
						Image(systemName: "xmark")
					}
					.accessibilityLabel("Close")
				}
			}
		}
		.presentationDetents([.large])
		.task {
			store.updateUsage()
			if store.manifest == nil {
				await store.loadManifest()
			}
		}
		// With nothing left, the chooser takes over.
		.onChange(of: store.needsChoice) { _, needsChoice in
			if needsChoice {
				dismiss()
			}
		}
		#if os(macOS)
			.frame(minWidth: 480, minHeight: 620)
		#endif
	}

	private var storage: some View {
		Section {
			LabeledContent {
				Text(store.usage.values.reduce(0, +), format: .byteCount(style: .file))
					.monospacedDigit()
					.contentTransition(.numericText(value: Double(store.usage.values.reduce(0, +))))
			} label: {
				Label("Downloads", systemImage: "internaldrive")
			}
			LabeledContent {
				Text(store.cacheBytes, format: .byteCount(style: .file))
					.monospacedDigit()
					.contentTransition(.numericText(value: Double(store.cacheBytes)))
			} label: {
				Label("Photos You've Viewed", systemImage: "photo.stack")
			}
			Button(role: .destructive) {
				confirmsClearing = true
			} label: {
				Label("Clear Viewed Photos", systemImage: "trash")
			}
			.disabled(store.cacheBytes == 0)
			.accessibilityHint("Frees space. Photos download again when you next look at them.")
			.confirmationDialog("Clear the photos you've viewed?", isPresented: $confirmsClearing) {
				Button("Clear Viewed Photos", systemImage: "trash", role: .destructive) {
					store.clearPhotoCache()
				}
			} message: {
				Text("Photos you keep offline stay. The rest download again when you next look at them.")
			}
		} header: {
			Text("Storage")
		} footer: {
			Text("Photos you haven't kept offline download as you look at them, and stay until your device needs the space.")
		}
		.animation(.smooth, value: store.usage)
	}

	private var source: some View {
		Section {
			LabeledContent {
				Text(store.commit ?? "Not downloaded yet")
					.monospaced()
			} label: {
				Label("Data From", systemImage: "arrow.triangle.branch")
			}
			LabeledContent {
				if let checked = store.lastChecked {
					Text(checked.formatted(.relative(presentation: .named)))
				} else {
					Text("Not yet")
				}
			} label: {
				Label("Last Checked", systemImage: "clock")
			}
		} footer: {
			Text("Pomology checks for new data each time it opens, and only downloads the files that changed.")
		}
	}
}

/// The ring at the top of Downloads, with how things stand and a button to check now.
private struct CatalogueStatusHeader: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	private var store: CatalogueStore { .shared }

	/// When nothing is running, it still says how things stand.
	private var phase: CatalogueStore.Phase {
		switch store.phase {
			case .idle:
				if store.needsNewerApp {
					.needsNewerApp
				} else if let error = store.lastError {
					.failed(error)
				} else {
					.finished(CatalogueFiles.State.Changes())
				}
			default:
				store.phase
		}
	}

	var body: some View {
		VStack(spacing: 14) {
			ZStack {
				Circle()
					.fill(RadialGradient(colors: [phase.tint.opacity(0.4), .clear], center: .center, startRadius: 0, endRadius: 80))
					.frame(width: 170, height: 170)
					.blur(radius: 12)
					.phaseAnimator([false, true], trigger: phase.isBusy) { glow, pulsing in
						glow.scaleEffect(pulsing && phase.isBusy && !reduceMotion ? 1.12 : 1)
					} animation: { _ in
						.easeInOut(duration: 1.4)
					}

				CatalogueProgressRing(phase: phase, lineWidth: 6)
					.font(.system(size: 30, weight: .bold))
					.frame(width: 84, height: 84)
			}
			.frame(height: 110)

			VStack(spacing: 4) {
				Text(title)
					.font(.title3.weight(.semibold))
					.contentTransition(.interpolate)
				Text(detail)
					.font(.callout)
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
					.monospacedDigit()
					.contentTransition(.numericText(value: phase.fraction ?? 0))
			}
			.accessibilityElement(children: .combine)

			Button {
				store.refresh(requested: true)
			} label: {
				Label(store.isBusy ? "Checking" : "Check for Updates", systemImage: "arrow.clockwise")
					.symbolEffect(.rotate, options: .repeat(.continuous), isActive: store.isBusy && !reduceMotion)
					.contentTransition(.interpolate)
			}
			.buttonStyle(.glassProminent)
			.disabled(store.isBusy)
			.accessibilityLabel("Check for updates")
		}
		.frame(maxWidth: .infinity)
		.padding(.vertical, 8)
		.tint(phase.tint)
		.animation(.smooth, value: phase)
	}

	private var isResting: Bool {
		if case .finished = phase, store.phase == .idle {
			return true
		}
		return false
	}

	private var title: String {
		isResting ? "Up to date" : phase.title
	}

	private var detail: String {
		guard isResting else { return phase.detail }
		guard let checked = store.lastChecked else {
			return "Pomology hasn't checked for updates yet."
		}
		return "Checked \(checked.formatted(.relative(presentation: .named)))."
	}
}

// MARK: Settings

/// The Downloads row in Settings, which opens the same sheet as the banner.
struct CatalogueSettingsSection: View {
	@Namespace private var namespace
	@State private var showsDownloads = false

	private var store: CatalogueStore { .shared }

	var body: some View {
		Section("Catalogue") {
			Button {
				showsDownloads = true
			} label: {
				HStack(spacing: 12) {
					Image(systemName: "square.stack.3d.down.forward.fill")
						.font(.body.weight(.semibold))
						.foregroundStyle(.white)
						.frame(width: 30, height: 30)
						.background {
							RoundedRectangle(cornerRadius: 8, style: .continuous)
								.fill(Color.appAccent.gradient)
						}
						.symbolEffect(.pulse, options: .repeat(.continuous), isActive: store.isBusy)
						.accessibilityHidden(true)
					VStack(alignment: .leading, spacing: 1) {
						Text("Downloads")
						Text(status)
							.font(.caption)
							.foregroundStyle(.secondary)
							.monospacedDigit()
					}
					Spacer(minLength: 8)
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tertiary)
						.accessibilityHidden(true)
				}
				.contentShape(.rect)
			}
			.buttonStyle(.plain)
			.catalogueZoomSource("catalogue-settings", in: namespace)
			.accessibilityElement(children: .combine)
			.accessibilityHint("Choose what to download, and see how much space it takes")
		}
		.sheet(isPresented: $showsDownloads) {
			CatalogueDownloadsSheet()
				.catalogueZoom("catalogue-settings", in: namespace)
		}
		.onAppear { store.updateUsage() }
	}

	private var status: String {
		if store.isBusy {
			return store.phase.title
		}
		if store.needsNewerApp {
			return "New data needs the latest version"
		}
		let total = store.usage.values.reduce(0, +)
		let count = store.selection.collections.count
		return "\(count) \(count == 1 ? "collection" : "collections"), \(total.formatted(.byteCount(style: .file)))"
	}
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
