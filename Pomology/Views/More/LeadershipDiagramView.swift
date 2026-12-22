import SwiftUI
#if os(iOS)
	import UIKit
#elseif os(macOS)
	import AppKit
#endif

/// Interactive org-chart diagram of Apple's corporate hierarchy hosted in a native zoomable scroll canvas
/// (`UIScrollView` on iOS/iPadOS, `NSScrollView` on macOS) for natural momentum panning and focal-point pinch zoom.
struct LeadershipDiagramView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.replacesDetail) private var replacesDetail
	@Environment(Browser.self) private var browser
	@State private var nodeFrames: [String: CGRect] = [:]
	@State private var zoomCommand: ZoomCommand?

	private static let chartSpace = "leadership-org-chart"

	private func open(_ leader: Leader) {
		let route = Route.leader(leader.id)
		if replacesDetail {
			browser.open(route, in: catalogue)
		} else {
			browser.path(for: browser.tab).wrappedValue.append(route)
		}
	}

	var body: some View {
		let board = catalogue.boardOfDirectors
		let ceo = catalogue.executives.first(where: { $0.tier == .ceo })
		let cSuite = catalogue.executives.filter { $0.tier == .cSuite }
		let svps = catalogue.executives.filter { $0.tier == .svp }
		let vps = catalogue.executives.filter { $0.tier == .vp }
		let fellows = catalogue.executives.filter { $0.tier == .fellow }

		let subReportsByCSuite: [String: [Leader]] = Dictionary(uniqueKeysWithValues: cSuite.map { exec in
			(exec.id, vps.filter { $0.managerIDs.contains(exec.id) })
		})
		let nestedIDs = Set(subReportsByCSuite.values.flatMap { $0.map(\.id) })
		let directVPs = vps.filter { !nestedIDs.contains($0.id) }

		ZoomableCanvas(minZoom: 0.25, maxZoom: 2.0, command: $zoomCommand) {
			chartContent(
				board: board,
				ceo: ceo,
				cSuite: cSuite,
				svps: svps,
				directVPs: directVPs,
				fellows: fellows,
				subReportsByCSuite: subReportsByCSuite
			)
			.environment(\.catalogue, catalogue)
			.environment(\.colorScheme, colorScheme)
		}
		.overlay(alignment: .bottomLeading) {
			legendPill
				.padding(14)
		}
		.overlay(alignment: .bottomTrailing) {
			controlsPill
				.padding(14)
		}
	}

	private func chartContent(
		board: [Leader],
		ceo: Leader?,
		cSuite: [Leader],
		svps: [Leader],
		directVPs: [Leader],
		fellows: [Leader],
		subReportsByCSuite: [String: [Leader]]
	) -> some View {
		VStack(spacing: 42) {
			// Level 1: Board of Directors
			if !board.isEmpty {
				boardBand(board)
			}

			// Level 2: CEO + Apple Fellow advisory branch
			if let ceo {
				HStack(alignment: .center, spacing: 44) {
					if !fellows.isEmpty {
						Color.clear
							.frame(width: 156, height: 1)
							.accessibilityHidden(true)
					}

					DiagramNodeCard(leader: ceo, style: .standard, badge: "CEO", onSelect: open)
						.reportNodeFrame(id: ceo.id, in: Self.chartSpace)

					if let fellow = fellows.first {
						DiagramNodeCard(leader: fellow, style: .advisory, badge: "Apple Fellow", onSelect: open)
							.reportNodeFrame(id: fellow.id, in: Self.chartSpace)
					}
				}
			}

			// Level 3: Executive branches side by side (C-Suite, SVPs, VPs)
			HStack(alignment: .top, spacing: 36) {
				if !cSuite.isEmpty {
					branchColumn(
						hubID: "hub-csuite",
						title: "C-Suite",
						subtitle: "Operations, Finance & Hardware"
					) {
						HStack(alignment: .top, spacing: 16) {
							ForEach(cSuite) { exec in
								let reports = subReportsByCSuite[exec.id] ?? []
								VStack(spacing: 34) {
									DiagramNodeCard(leader: exec, style: .standard, badge: exec.department, onSelect: open)
										.reportNodeFrame(id: exec.id, in: Self.chartSpace)

									if !reports.isEmpty {
										HStack(alignment: .top, spacing: 12) {
											ForEach(reports) { report in
												DiagramNodeCard(
													leader: report,
													style: .standard,
													badge: report.managerIDs.count > 1 ? "CEO + COO" : report.department,
													onSelect: open
												)
												.reportNodeFrame(id: report.id, in: Self.chartSpace)
											}
										}
									}
								}
							}
						}
					}
				}

				if !svps.isEmpty {
					branchColumn(
						hubID: "hub-svp",
						title: "Senior Vice Presidents",
						subtitle: "Direct reports to CEO"
					) {
						HStack(alignment: .top, spacing: 14) {
							ForEach(svps) { leader in
								DiagramNodeCard(leader: leader, style: .standard, badge: leader.department, onSelect: open)
									.reportNodeFrame(id: leader.id, in: Self.chartSpace)
							}
						}
					}
				}

				if !directVPs.isEmpty {
					branchColumn(
						hubID: "hub-vp",
						title: "Vice Presidents",
						subtitle: "Direct reports to CEO"
					) {
						HStack(alignment: .top, spacing: 14) {
							ForEach(directVPs) { leader in
								DiagramNodeCard(leader: leader, style: .standard, badge: leader.department, onSelect: open)
									.reportNodeFrame(id: leader.id, in: Self.chartSpace)
							}
						}
					}
				}
			}
		}
		.padding(48)
		.background {
			OrgChartConnectors(
				frames: nodeFrames,
				ceoID: ceo?.id,
				fellowID: fellows.first?.id,
				cSuiteIDs: cSuite.map(\.id),
				svpIDs: svps.map(\.id),
				vpIDs: directVPs.map(\.id),
				subReportsByCSuite: subReportsByCSuite.mapValues { $0.map(\.id) },
				hasBoard: !board.isEmpty
			)
		}
		.coordinateSpace(name: Self.chartSpace)
		.onPreferenceChange(DiagramNodeFrameKey.self) { nodeFrames = $0 }
	}

	private var controlsPill: some View {
		HStack(spacing: 2) {
			Button {
				zoomCommand = .zoomOut
			} label: {
				Image(systemName: "minus")
					.font(.caption.weight(.semibold))
					.frame(width: 28, height: 28)
			}

			Button {
				zoomCommand = .fit
			} label: {
				Text("Fit")
					.font(.caption.weight(.semibold))
					.padding(.horizontal, 8)
					.frame(height: 28)
			}

			Button {
				zoomCommand = .zoomIn
			} label: {
				Image(systemName: "plus")
					.font(.caption.weight(.semibold))
					.frame(width: 28, height: 28)
			}
		}
		.buttonStyle(.plain)
		.foregroundStyle(.primary)
		.padding(.horizontal, 6)
		.padding(.vertical, 4)
		.background(.regularMaterial, in: Capsule())
		.overlay(Capsule().strokeBorder(Color.secondary.opacity(0.2), lineWidth: 1))
	}

	private var legendPill: some View {
		HStack(spacing: 12) {
			HStack(spacing: 5) {
				Rectangle()
					.fill(Color.secondary.opacity(0.5))
					.frame(width: 16, height: 2)
				Text("Direct")
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
			HStack(spacing: 5) {
				DashedLineSample()
					.stroke(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
					.foregroundStyle(Color.secondary.opacity(0.6))
					.frame(width: 16, height: 2)
				Text("Advisory")
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 8)
		.background(.regularMaterial, in: Capsule())
		.overlay(Capsule().strokeBorder(Color.secondary.opacity(0.2), lineWidth: 1))
	}

	private func boardBand(_ board: [Leader]) -> some View {
		VStack(spacing: 12) {
			HStack(spacing: 6) {
				Image(systemName: "building.columns")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
				Text("Board of Directors")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
				Text("· \(board.count) directors")
					.font(.caption)
					.foregroundStyle(.secondary)
			}

			HStack(spacing: 10) {
				ForEach(board) { director in
					Button {
						open(director)
					} label: {
						VStack(spacing: 6) {
							LeaderPortrait(leader: director, size: 40)
							Text(director.name)
								.font(.caption.weight(.semibold))
								.foregroundStyle(.primary)
								.lineLimit(1)
							Text(boardShortRole(director))
								.font(.caption2)
								.foregroundStyle(.secondary)
								.lineLimit(1)
						}
						.frame(width: 112)
						.padding(.vertical, 8)
						.padding(.horizontal, 6)
						.background(Color.secondary.opacity(0.09), in: .rect(cornerRadius: 12, style: .continuous))
						.contentShape(.rect(cornerRadius: 12, style: .continuous))
					}
					.buttonStyle(.plain)
				}
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 12)
		.background(Color.secondary.opacity(0.06), in: .rect(cornerRadius: 18, style: .continuous))
		.overlay(
			RoundedRectangle(cornerRadius: 18, style: .continuous)
				.strokeBorder(Color.secondary.opacity(0.2), lineWidth: 1)
		)
		.reportNodeFrame(id: "board-band", in: Self.chartSpace)
	}

	private func boardShortRole(_ director: Leader) -> String {
		switch director.tier {
			case .chair: "Executive Chair"
			case .leadDirector: "Lead Director"
			case .ceo: "CEO & Director"
			default: "Director"
		}
	}

	private func branchColumn(
		hubID: String,
		title: String,
		subtitle: String,
		@ViewBuilder content: () -> some View
	) -> some View {
		VStack(spacing: 28) {
			VStack(spacing: 2) {
				Text(title)
					.font(.caption.weight(.bold))
					.textCase(.uppercase)
					.foregroundStyle(.primary)
				Text(subtitle)
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 7)
			.background(Color.secondary.opacity(0.1), in: Capsule())
			.overlay(Capsule().strokeBorder(Color.secondary.opacity(0.22), lineWidth: 1))
			.reportNodeFrame(id: hubID, in: Self.chartSpace)

			content()
		}
	}
}

// MARK: - Native Zoomable Canvas

private enum ZoomCommand: Equatable {
	case fit
	case zoomIn
	case zoomOut
}

#if os(iOS)
	/// Native `UIScrollView` zoom and momentum-pan canvas hosting SwiftUI content inside a dedicated zoom container.
	private struct ZoomableCanvas<Content: View>: UIViewRepresentable {
		let minZoom: CGFloat
		let maxZoom: CGFloat
		@Binding var command: ZoomCommand?
		@ViewBuilder let content: () -> Content

		func makeCoordinator() -> Coordinator {
			Coordinator(rootView: content())
		}

		func makeUIView(context: Context) -> CanvasScrollView {
			let scrollView = CanvasScrollView()
			scrollView.delegate = context.coordinator
			scrollView.minimumZoomScale = minZoom
			scrollView.maximumZoomScale = maxZoom
			scrollView.bouncesZoom = true
			scrollView.bounces = true
			scrollView.showsHorizontalScrollIndicator = false
			scrollView.showsVerticalScrollIndicator = false
			scrollView.backgroundColor = .clear
			scrollView.contentInsetAdjustmentBehavior = .never

			let container = context.coordinator.zoomContainer
			let hostView = context.coordinator.hostingController.view!
			hostView.backgroundColor = .clear
			hostView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
			container.addSubview(hostView)
			scrollView.addSubview(container)

			let doubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
			doubleTap.numberOfTapsRequired = 2
			scrollView.addGestureRecognizer(doubleTap)

			scrollView.onLayout = { [weak coordinator = context.coordinator, weak scrollView] in
				guard let coordinator, let scrollView else { return }
				coordinator.handleScrollViewLayout(in: scrollView)
			}

			context.coordinator.scrollView = scrollView
			return scrollView
		}

		func updateUIView(_ scrollView: CanvasScrollView, context: Context) {
			context.coordinator.hostingController.rootView = content()
			context.coordinator.updateContentSizeIfNeeded(in: scrollView)

			if let command {
				context.coordinator.perform(command, in: scrollView)
				DispatchQueue.main.async { self.command = nil }
			}
		}

		final class CanvasScrollView: UIScrollView {
			var onLayout: (() -> Void)?

			override func layoutSubviews() {
				super.layoutSubviews()
				onLayout?()
			}
		}

		final class Coordinator: NSObject, UIScrollViewDelegate {
			let hostingController: UIHostingController<Content>
			let zoomContainer = UIView()
			weak var scrollView: UIScrollView?
			private var unscaledContentSize: CGSize = .zero
			private var hasInitialFit = false

			init(rootView: Content) {
				hostingController = UIHostingController(rootView: rootView)
				hostingController.safeAreaRegions = []
				zoomContainer.backgroundColor = .clear
				super.init()
			}

			func viewForZooming(in _: UIScrollView) -> UIView? {
				zoomContainer
			}

			func scrollViewDidZoom(_ scrollView: UIScrollView) {
				centerContent(in: scrollView)
			}

			func updateContentSizeIfNeeded(in scrollView: UIScrollView) {
				let fitted = hostingController.sizeThatFits(
					in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
				)
				guard fitted.width > 0, fitted.height > 0 else { return }

				if abs(fitted.width - unscaledContentSize.width) > 1 || abs(fitted.height - unscaledContentSize.height) > 1 {
					unscaledContentSize = fitted
					let savedScale = scrollView.zoomScale
					zoomContainer.transform = .identity
					zoomContainer.frame = CGRect(origin: .zero, size: fitted)
					hostingController.view.frame = zoomContainer.bounds
					scrollView.contentSize = fitted
					if hasInitialFit {
						scrollView.zoomScale = savedScale
					}
					handleScrollViewLayout(in: scrollView)
				}
			}

			func handleScrollViewLayout(in scrollView: UIScrollView) {
				guard unscaledContentSize.width > 0, scrollView.bounds.width > 0, scrollView.bounds.height > 0 else { return }
				if !hasInitialFit {
					hasInitialFit = true
					fit(in: scrollView, animated: false)
				} else {
					centerContent(in: scrollView)
				}
			}

			func perform(_ command: ZoomCommand, in scrollView: UIScrollView) {
				switch command {
					case .fit:
						fit(in: scrollView, animated: true)
					case .zoomIn:
						let next = min(scrollView.maximumZoomScale, scrollView.zoomScale * 1.25)
						scrollView.setZoomScale(next, animated: true)
					case .zoomOut:
						let next = max(scrollView.minimumZoomScale, scrollView.zoomScale / 1.25)
						scrollView.setZoomScale(next, animated: true)
				}
			}

			@objc func handleDoubleTap(_ recognizer: UITapGestureRecognizer) {
				guard let scrollView else { return }
				let fitScale = fitZoomScale(in: scrollView)
				if scrollView.zoomScale > fitScale * 1.2 {
					fit(in: scrollView, animated: true)
				} else {
					let targetScale = min(scrollView.maximumZoomScale, max(1.0, fitScale * 2.0))
					let point = recognizer.location(in: zoomContainer)
					let size = CGSize(
						width: scrollView.bounds.width / targetScale,
						height: scrollView.bounds.height / targetScale
					)
					let origin = CGPoint(x: point.x - size.width / 2, y: point.y - size.height / 2)
					scrollView.zoom(to: CGRect(origin: origin, size: size), animated: true)
				}
			}

			private func fitZoomScale(in scrollView: UIScrollView) -> CGFloat {
				guard unscaledContentSize.width > 0, unscaledContentSize.height > 0 else { return 1 }
				let w = scrollView.bounds.width / unscaledContentSize.width
				let h = scrollView.bounds.height / unscaledContentSize.height
				return min(1, max(scrollView.minimumZoomScale, min(w, h)))
			}

			private func fit(in scrollView: UIScrollView, animated: Bool) {
				let target = fitZoomScale(in: scrollView)
				scrollView.setZoomScale(target, animated: animated)
				centerContent(in: scrollView)
			}

			private func centerContent(in scrollView: UIScrollView) {
				let scaledWidth = unscaledContentSize.width * scrollView.zoomScale
				let scaledHeight = unscaledContentSize.height * scrollView.zoomScale
				let offsetX = max((scrollView.bounds.width - scaledWidth) * 0.5, 0)
				let offsetY = max((scrollView.bounds.height - scaledHeight) * 0.5, 0)
				scrollView.contentInset = UIEdgeInsets(top: offsetY, left: offsetX, bottom: offsetY, right: offsetX)
			}
		}
	}
#elseif os(macOS)
	/// Native `NSScrollView` zoom and trackpad-pan canvas hosting SwiftUI content inside a flipped document container.
	private struct ZoomableCanvas<Content: View>: NSViewRepresentable {
		let minZoom: CGFloat
		let maxZoom: CGFloat
		@Binding var command: ZoomCommand?
		@ViewBuilder let content: () -> Content

		func makeCoordinator() -> Coordinator {
			Coordinator()
		}

		func makeNSView(context: Context) -> NSScrollView {
			let scrollView = NSScrollView()
			scrollView.allowsMagnification = true
			scrollView.minMagnification = minZoom
			scrollView.maxMagnification = maxZoom
			scrollView.hasHorizontalScroller = true
			scrollView.hasVerticalScroller = true
			scrollView.autohidesScrollers = true
			scrollView.drawsBackground = false

			let container = FlippedContainerView()
			let hostingView = NSHostingView(rootView: content())
			hostingView.autoresizingMask = [.width, .height]
			container.addSubview(hostingView)
			scrollView.documentView = container

			context.coordinator.container = container
			context.coordinator.hostingView = hostingView
			return scrollView
		}

		func updateNSView(_ scrollView: NSScrollView, context: Context) {
			guard let hostingView = context.coordinator.hostingView,
			      let container = context.coordinator.container else { return }
			hostingView.rootView = content()

			let fitted = hostingView.fittingSize
			if fitted.width > 0, fitted.height > 0,
			   abs(context.coordinator.lastContentSize.width - fitted.width) > 1
			   || abs(context.coordinator.lastContentSize.height - fitted.height) > 1
			{
				context.coordinator.lastContentSize = fitted
				container.frame = CGRect(origin: .zero, size: fitted)
				hostingView.frame = container.bounds
			}

			if !context.coordinator.hasInitialFit, scrollView.bounds.width > 0, context.coordinator.lastContentSize.width > 0 {
				context.coordinator.hasInitialFit = true
				fit(in: scrollView, contentSize: context.coordinator.lastContentSize, animated: false)
			}

			if let command {
				let center = CGPoint(x: scrollView.documentVisibleRect.midX, y: scrollView.documentVisibleRect.midY)
				switch command {
					case .fit:
						fit(in: scrollView, contentSize: context.coordinator.lastContentSize, animated: true)
					case .zoomIn:
						let next = min(maxZoom, scrollView.magnification * 1.25)
						scrollView.animator().setMagnification(next, centeredAt: center)
					case .zoomOut:
						let next = max(minZoom, scrollView.magnification / 1.25)
						scrollView.animator().setMagnification(next, centeredAt: center)
				}
				DispatchQueue.main.async { self.command = nil }
			}
		}

		private func fit(in scrollView: NSScrollView, contentSize: CGSize, animated: Bool) {
			guard contentSize.width > 0, contentSize.height > 0, scrollView.bounds.width > 0, scrollView.bounds.height > 0 else { return }
			let rect = CGRect(origin: .zero, size: contentSize)
			if animated {
				scrollView.animator().magnify(toFit: rect)
			} else {
				scrollView.magnify(toFit: rect)
			}
		}

		final class FlippedContainerView: NSView {
			override var isFlipped: Bool { true }
		}

		final class Coordinator {
			var container: FlippedContainerView?
			var hostingView: NSHostingView<Content>?
			var lastContentSize: CGSize = .zero
			var hasInitialFit = false
		}
	}
#endif

// MARK: - Diagram Nodes & Connectors

private struct DiagramNodeCard: View {
	enum Style {
		case standard
		case advisory
	}

	let leader: Leader
	let style: Style
	let badge: String?
	let onSelect: (Leader) -> Void

	var body: some View {
		Button {
			onSelect(leader)
		} label: {
			VStack(spacing: 8) {
				LeaderPortrait(leader: leader, size: 50)

				VStack(spacing: 3) {
					Text(leader.name)
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
						.multilineTextAlignment(.center)
						.lineLimit(2)

					Text(shortTitle)
						.font(.caption2)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
						.lineLimit(2)
				}

				if let badge {
					Text(badge)
						.font(.caption2.weight(.medium))
						.padding(.horizontal, 8)
						.padding(.vertical, 2)
						.background(Color.secondary.opacity(0.14), in: Capsule())
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			.padding(.horizontal, 10)
			.padding(.vertical, 12)
			.frame(width: 156)
			.background(
				style == .advisory ? Color.secondary.opacity(0.05) : Color.secondary.opacity(0.09),
				in: .rect(cornerRadius: 16, style: .continuous)
			)
			.overlay(
				RoundedRectangle(cornerRadius: 16, style: .continuous)
					.strokeBorder(
						Color.secondary.opacity(style == .advisory ? 0.32 : 0.2),
						style: style == .advisory ? StrokeStyle(lineWidth: 1, dash: [4, 3]) : StrokeStyle(lineWidth: 1)
					)
			)
			.contentShape(.rect(cornerRadius: 16, style: .continuous))
		}
		.buttonStyle(.plain)
	}

	private var shortTitle: String {
		leader.title
			.replacingOccurrences(of: "Senior Vice President, ", with: "SVP, ")
			.replacingOccurrences(of: "Vice President, ", with: "VP, ")
			.replacingOccurrences(of: "Vice President and ", with: "VP & ")
	}
}

/// Draws crisp orthogonal tree connectors between measured node frames.
private struct OrgChartConnectors: View {
	let frames: [String: CGRect]
	let ceoID: String?
	let fellowID: String?
	let cSuiteIDs: [String]
	let svpIDs: [String]
	let vpIDs: [String]
	let subReportsByCSuite: [String: [String]]
	let hasBoard: Bool

	var body: some View {
		Canvas { context, _ in
			let solid = StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round)
			let dashed = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round, dash: [5, 4])
			let lineColor = Color.secondary.opacity(0.45)

			// 1. Board of Directors -> CEO
			if hasBoard, let boardRect = frames["board-band"], let ceoID, let ceoRect = frames[ceoID] {
				var path = Path()
				path.move(to: CGPoint(x: boardRect.midX, y: boardRect.maxY))
				path.addLine(to: CGPoint(x: ceoRect.midX, y: ceoRect.minY))
				context.stroke(path, with: .color(lineColor), style: solid)
			}

			// 2. CEO -> Apple Fellow (horizontal dashed advisory line)
			if let ceoID, let ceoRect = frames[ceoID], let fellowID, let fellowRect = frames[fellowID] {
				var path = Path()
				path.move(to: CGPoint(x: ceoRect.maxX, y: ceoRect.midY))
				path.addLine(to: CGPoint(x: fellowRect.minX, y: fellowRect.midY))
				context.stroke(path, with: .color(lineColor), style: dashed)
			}

			// 3. CEO -> Executive Tier Hubs (C-Suite, SVPs, VPs)
			if let ceoID, let ceoRect = frames[ceoID] {
				let hubRects = ["hub-csuite", "hub-svp", "hub-vp"].compactMap { frames[$0] }
				if !hubRects.isEmpty {
					drawOrthogonalFan(
						in: &context,
						from: CGPoint(x: ceoRect.midX, y: ceoRect.maxY),
						to: hubRects.map { CGPoint(x: $0.midX, y: $0.minY) },
						color: lineColor,
						style: solid
					)
				}
			}

			// 4. Each Tier Hub -> its member nodes
			drawHubChildren(hubID: "hub-csuite", childIDs: cSuiteIDs, in: &context, color: lineColor, style: solid)
			drawHubChildren(hubID: "hub-svp", childIDs: svpIDs, in: &context, color: lineColor, style: solid)
			drawHubChildren(hubID: "hub-vp", childIDs: vpIDs, in: &context, color: lineColor, style: solid)

			// 5. C-Suite -> their direct reports (e.g. Sabih Khan -> Isabel Ge Mahe)
			for (execID, reportIDs) in subReportsByCSuite where !reportIDs.isEmpty {
				guard let execRect = frames[execID] else { continue }
				let reportRects = reportIDs.compactMap { frames[$0] }
				if !reportRects.isEmpty {
					drawOrthogonalFan(
						in: &context,
						from: CGPoint(x: execRect.midX, y: execRect.maxY),
						to: reportRects.map { CGPoint(x: $0.midX, y: $0.minY) },
						color: lineColor,
						style: solid
					)
				}
			}
		}
		.allowsHitTesting(false)
		.accessibilityHidden(true)
	}

	private func drawHubChildren(
		hubID: String,
		childIDs: [String],
		in context: inout GraphicsContext,
		color: Color,
		style: StrokeStyle
	) {
		guard let hubRect = frames[hubID] else { return }
		let targets = childIDs.compactMap { frames[$0] }.map { CGPoint(x: $0.midX, y: $0.minY) }
		guard !targets.isEmpty else { return }
		drawOrthogonalFan(
			in: &context,
			from: CGPoint(x: hubRect.midX, y: hubRect.maxY),
			to: targets,
			color: color,
			style: style
		)
	}

	private func drawOrthogonalFan(
		in context: inout GraphicsContext,
		from parent: CGPoint,
		to children: [CGPoint],
		color: Color,
		style: StrokeStyle
	) {
		guard let minChildY = children.map(\.y).min() else { return }
		let busY = parent.y + (minChildY - parent.y) * 0.5
		var path = Path()

		path.move(to: parent)
		path.addLine(to: CGPoint(x: parent.x, y: busY))

		if children.count == 1, let only = children.first {
			path.addLine(to: CGPoint(x: only.x, y: busY))
			path.addLine(to: only)
		} else {
			let xs = children.map(\.x) + [parent.x]
			if let minX = xs.min(), let maxX = xs.max() {
				path.move(to: CGPoint(x: minX, y: busY))
				path.addLine(to: CGPoint(x: maxX, y: busY))
			}
			for child in children {
				path.move(to: CGPoint(x: child.x, y: busY))
				path.addLine(to: child)
			}
		}

		context.stroke(path, with: .color(color), style: style)
	}
}

private struct DashedLineSample: Shape {
	func path(in rect: CGRect) -> Path {
		var path = Path()
		path.move(to: CGPoint(x: rect.minX, y: rect.midY))
		path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
		return path
	}
}

private struct DiagramNodeFrameKey: PreferenceKey {
	static let defaultValue: [String: CGRect] = [:]

	static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
		value.merge(nextValue()) { _, new in new }
	}
}

private extension View {
	func reportNodeFrame(id: String, in space: String) -> some View {
		background {
			GeometryReader { proxy in
				Color.clear.preference(
					key: DiagramNodeFrameKey.self,
					value: [id: proxy.frame(in: .named(space))]
				)
			}
		}
	}
}
