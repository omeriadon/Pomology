import ColorfulX
import SwiftUI

// MARK: Chooser

/// Asks what to download when nothing is chosen, such as on first launch. It stays open while the download runs,
/// with the total and how far it's got, then closes on its own.
struct CatalogueChooser: View {
	@State private var staged = CatalogueFiles.Selection()
	@State private var hasStaged = false

	private var store: CatalogueStore { .shared }

	var body: some View {
		ZStack {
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
										isDownloaded: binding(for: collection),
										onDevice: nil
									)
								}
							}
						}
					}
				}
				.scrollContentBackground(.hidden)
				.contentMargins(.bottom, 20, for: .scrollContent)
				.disabled(store.isBusy)
				.toolbarTitleView("Downloads")
				.toolbar {
					ToolbarItem(placement: .topBarLeadingIfAvailable) {
						Button(allSelected ? "Select None" : "Select All", systemImage: allSelected ? "circle" : "checkmark.circle") {
							withAnimation {
								let chosen = allSelected ? [] : Set(store.collections.map(\.id))
								staged.collections = chosen
								staged.offlinePhotos = chosen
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
			.opacity(store.isBusy ? 0 : 1)
			.allowsHitTesting(!store.isBusy)

			if store.isBusy {
				CatalogueDownloadingOverlay(phase: store.phase)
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

	private var allSelected: Bool {
		!store.collections.isEmpty && store.collections.allSatisfy { staged.collections.contains($0.id) }
	}

	/// Only Devices starts chosen on first launch.
	private func stageDefaults() {
		guard !hasStaged, store.manifest != nil else { return }
		hasStaged = true
		let defaultIDs: Set<String> = store.collections.contains { $0.id == "devices" }
			? ["devices"]
			: Set(store.collections.prefix(1).map(\.id))
		let chosen = store.selection.isEmpty ? defaultIDs : store.selection.collections
		staged = CatalogueFiles.Selection(collections: chosen, offlinePhotos: chosen)
	}

	private func binding(for collection: RemoteCatalogue.Collection) -> Binding<Bool> {
		Binding {
			staged.collections.contains(collection.id)
		} set: { isOn in
			withAnimation {
				if isOn {
					staged.collections.insert(collection.id)
					staged.offlinePhotos.insert(collection.id)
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
	let phase: CatalogueStore.Phase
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
			}
			.padding(32)
			.accessibilityElement(children: .combine)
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

	init(selection: CatalogueFiles.Selection, manifest: RemoteCatalogue.Manifest?) {
		guard let manifest, !selection.isEmpty else {
			data = 0
			photos = 0
			return
		}
		let chosen = manifest.collections.filter { $0.required || selection.collections.contains($0.id) }
		let raw = chosen.reduce(0) { $0 + $1.data.bytes }
		let files = chosen.reduce(0) { $0 + $1.data.files }
		data = Int64(files > 40 ? min(raw, manifest.data.packBytes) : raw)
		photos = Int64(manifest.collections
			.filter { selection.collections.contains($0.id) }
			.reduce(0) { $0 + $1.photos.bytes })
	}

	var total: Int64 { data + photos }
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

/// One collection: whether it's downloaded and how big it is.
struct CatalogueCollectionRow: View {
	let collection: RemoteCatalogue.Collection
	@Binding var isDownloaded: Bool
	/// What it takes on this device, shown in Downloads once it's there.
	let onDevice: Int64?

	var body: some View {
		Toggle(isOn: $isDownloaded) {
			HStack(spacing: 12) {
				ZStack {
					RoundedRectangle(cornerRadius: 9, style: .continuous)
						.fill(.quaternary)
					RoundedRectangle(cornerRadius: 9, style: .continuous)
						.fill(Color.appAccent.gradient)
						.opacity(isDownloaded ? 1 : 0)
					icon
						.font(.body.weight(.semibold))
						.foregroundStyle(.secondary)
						.opacity(isDownloaded ? 0 : 1)
					icon
						.font(.body.weight(.semibold))
						.foregroundStyle(Color.onAccent)
						.opacity(isDownloaded ? 1 : 0)
				}
				.frame(width: 34, height: 34)
				.animation(.easeInOut(duration: 0.2), value: isDownloaded)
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
		.toggleAccent()
		.accessibilityLabel(collection.title)
		.accessibilityValue(isDownloaded ? "Downloaded" : "Not downloaded")
		.accessibilityHint(detail)
	}

	@ViewBuilder private var icon: some View {
		switch collection.id {
			case "bands":
				Image(Part.Kind.bandPicture)
					.resizable()
					.scaledToFit()
					.frame(width: 20, height: 20)
			case "systems":
				Image(systemName: "app")
			case "wallpapers-system":
				let major = min(max(ProcessInfo.processInfo.operatingSystemVersion.majorVersion, 1), 50)
				Image(systemName: "\(major).square")
			default:
				Image(systemName: collection.symbol)
		}
	}

	private var detail: String {
		if let onDevice, onDevice > 0 {
			return "\(onDevice.formattedSize) on this device"
		}
		return Int64(collection.data.bytes + collection.photos.bytes).formattedSize
	}
}

// MARK: Downloads

/// Where the downloads are managed: each collection with its size on this device, to add or remove,
/// plus the photo cache and a check for updates.
struct CatalogueDownloadsSheet: View {
	@Environment(\.dismiss) private var dismiss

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
								onDevice: store.usage[collection.id]
							)
						}
					}
				}

				storage
			}
			.scrollContentBackground(.hidden)
			.scrollEdgeEffectStyle(.soft, for: .all)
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
		Section("Storage") {
			LabeledContent {
				Text(store.usage.values.reduce(0, +).formattedSize)
					.monospacedDigit()
					.contentTransition(.numericText(value: Double(store.usage.values.reduce(0, +))))
			} label: {
				Label("Downloaded Content", systemImage: "internaldrive")
			}
		}
		.animation(.smooth, value: store.usage)
	}
}

/// The card at the top of Downloads: how things stand, and a button to check now.
/// Its height never depends on what it says, so the list below stays still while a check runs.
private struct CatalogueStatusHeader: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.dynamicTypeSize) private var dynamicTypeSize
	@ScaledMetric(relativeTo: .title) private var ringSize = 60.0
	/// What's on screen, which trails the store so a quick check doesn't flash past.
	@State private var shownPhase: CatalogueStore.Phase?
	@State private var busySince = ContinuousClock.now

	private var store: CatalogueStore { .shared }

	/// When nothing is running, it still says how things stand.
	private var currentPhase: CatalogueStore.Phase {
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

	private var phase: CatalogueStore.Phase { shownPhase ?? currentPhase }

	var body: some View {
		VStack(spacing: 16) {
			HStack(spacing: 16) {
				CatalogueProgressRing(phase: phase, lineWidth: 5)
					.font(.system(size: ringSize * 0.36, weight: .bold))
					.frame(width: ringSize, height: ringSize)
				status
			}
			checkButton
		}
		.padding(16)
		.background(.fill.quaternary, in: .rect(cornerRadius: 26, style: .continuous))
		.animation(.smooth(duration: 0.35), value: phase)
		.listRowInsets(EdgeInsets())
		.task(id: currentPhase) { await showCurrentPhase() }
	}

	/// The hidden text holds room for the longest wording, and the real text is centred in it.
	private var status: some View {
		VStack(alignment: .leading, spacing: 3) {
			Text(verbatim: " ")
				.font(.headline)
			Text(verbatim: " ")
				.font(.footnote)
				.lineLimit(detailLines, reservesSpace: true)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.hidden()
		.overlay(alignment: .leading) {
			ZStack(alignment: .leading) {
				VStack(alignment: .leading, spacing: 3) {
					Text(title)
						.font(.headline)
						.lineLimit(1)
						.minimumScaleFactor(0.6)
					Text(detail)
						.font(.footnote)
						.foregroundStyle(.secondary)
						.lineLimit(detailLines)
						.minimumScaleFactor(0.8)
						.monospacedDigit()
						.contentTransition(reduceMotion ? .opacity : .numericText(value: phase.fraction ?? 0))
				}
				.id(title)
				.transition(swap)
			}
		}
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("\(title). \(detail)")
	}

	/// It fills the width, so a change of wording can't resize it. It isn't disabled while busy, because that greys the glass abruptly.
	private var checkButton: some View {
		Button {
			guard !phase.isBusy, !store.isBusy else { return }
			store.refresh(requested: true)
		} label: {
			ZStack {
				Label(buttonTitle, systemImage: "arrow.clockwise")
					.id(buttonTitle)
					.transition(swap)
			}
			.font(.body.weight(.semibold))
			.lineLimit(1)
			.foregroundStyle(Color.onAccent)
			.opacity(phase.isBusy ? 0.6 : 1)
			.frame(maxWidth: .infinity)
		}
		.buttonStyle(.glassProminent)
		.controlSize(.large)
		.tint(.appAccent)
		.allowsHitTesting(!phase.isBusy)
		.accessibilityLabel(buttonTitle)
	}

	private var swap: AnyTransition {
		reduceMotion ? .opacity : AnyTransition(.blurReplace)
	}

	private var detailLines: Int { dynamicTypeSize.isAccessibilitySize ? 4 : 2 }

	/// Keeps a check on screen long enough to read, then shows how it went.
	private func showCurrentPhase() async {
		let next = currentPhase
		let wasBusy = shownPhase?.isBusy == true
		if wasBusy, !next.isBusy {
			try? await Task.sleep(until: busySince + .seconds(0.8), clock: .continuous)
			guard !Task.isCancelled else { return }
		} else if !wasBusy, next.isBusy {
			busySince = .now
		}
		shownPhase = next
	}

	/// Nothing new came, so the result of a check reads the same as resting.
	private var isUpToDate: Bool {
		if case let .finished(changes) = phase { changes.isEmpty } else { false }
	}

	private var title: String {
		if isUpToDate {
			return "Up to date"
		}
		if case .failed = phase {
			return "Couldn't update"
		}
		return phase.title
	}

	private var detail: String {
		guard isUpToDate else { return phase.detail }
		guard let checked = store.lastChecked else {
			return "Pomology hasn't checked for updates yet"
		}
		return "Checked \(checked.formatted(.relative(presentation: .named)))"
	}

	private var buttonTitle: String {
		switch phase {
			case .checking: "Checking"
			case .working: "Updating"
			case .failed: "Try Again"
			default: "Check for Updates"
		}
	}
}

// MARK: Settings

/// The Downloads row in Settings, which opens the same sheet as the banner.
struct CatalogueSettingsSection: View {
	private var store: CatalogueStore { .shared }

	var body: some View {
		Section("Catalogue") {
			Button {
				store.showsDownloads = true
			} label: {
				HStack(spacing: 12) {
					Image(systemName: "square.and.arrow.down.fill")
						.font(.body.weight(.semibold))
						.foregroundStyle(Color.onAccent)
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
			.accessibilityElement(children: .combine)
			.accessibilityHint("Choose what to download, and see how much space it takes")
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
		return "\(count) \(count == 1 ? "collection" : "collections"), \(total.formattedSize)"
	}
}

extension Int64 {
	/// File size with uppercase units (`KB`, `MB`, `GB`).
	var formattedSize: String {
		formatted(.byteCount(style: .file)).replacingOccurrences(of: "kB", with: "KB")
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
