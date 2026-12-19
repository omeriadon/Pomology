import SwiftUI
#if os(macOS)
	import AppKit
#endif

/// A device's outline at its true size on this screen, or a plain statement that the scale isn't known.
struct ActualSizeView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var device: Device?
	@State private var showsCard = false
	#if os(macOS)
		@State private var screen: NSScreen?
	#endif

	/// ISO/IEC 7810 ID-1, the size of a bank card, to check the scale against one. The standard allows a corner radius of 2.88 to 3.48 mm (https://en.wikipedia.org/wiki/ISO/IEC_7810, "rounded corners with a radius of 2.88–3.48 mm"), so 3.18 mm is the middle of that range, not a measured value.
	private static let card = (width: 85.6, height: 53.98, cornerRadius: 3.18)

	private var devices: [Device] { catalogue.devices.filter { DeviceOutline($0) != nil } }

	private var reading: ScreenScale.Reading {
		#if os(macOS)
			ScreenScale.reading(on: screen)
		#else
			ScreenScale.reading(in: catalogue)
		#endif
	}

	var body: some View {
		let reading = reading
		Form {
			Section {
				DevicePickerRow(title: "Device", device: $device, devices: devices)
				if case .known = reading {
					Toggle("Show a bank card to check the scale", isOn: $showsCard)
						.toggleAccent()
				}
			} footer: {
				switch reading {
					case let .known(_, source): Text("Scaled from \(source).")
					case let .unknown(reason): Text(reason)
				}
			}
			canvas(reading)
		}
		.formStyle(.grouped)
		#if os(macOS)
			.background(ScreenReader { screen = $0 })
		#endif
	}

	private func bezelRow(_ title: String, _ value: Double?) -> some View {
		LabeledContent(title, value: value.map { "\($0.trimmed(2)) mm" } ?? "Not known")
	}

	@ViewBuilder private func canvas(_ reading: ScreenScale.Reading) -> some View {
		switch reading {
			case let .unknown(reason):
				Section {
					UtilityPrompt(title: "True Size Isn't Available", symbol: "ruler", message: reason + " Pomology won't guess, as a wrong size is worse than none.")
				}
			case let .known(scale, _):
				if let device, let outline = DeviceOutline(device) {
					let cardHeight = showsCard ? Self.card.height * scale + 12 : 0
					Section {
						ScrollView(.horizontal) {
							VStack(spacing: 12) {
								OutlineShape(outline: outline, scale: scale, tint: .appAccent, showsScreen: true)
								if showsCard {
									OutlineShape(width: Self.card.width, height: Self.card.height, cornerRadius: Self.card.cornerRadius, scale: scale, tint: .secondary, caption: "Bank card, 85.6 × 54 mm")
								}
							}
							.padding(24)
							.frame(minWidth: 0)
						}
						.frame(height: outline.height * scale + cardHeight + 48)
					} footer: {
						VStack(alignment: .leading, spacing: 4) {
							Text("\(outline.view): \(outline.width.trimmed()) × \(outline.height.trimmed()) mm.")
							ForEach(outline.notes, id: \.self) { Text($0) }
						}
					}
					if !outline.bezels.isEmpty {
						Section("Bezels") {
							bezelRow("Top", outline.bezels.top)
							bezelRow("Bottom", outline.bezels.bottom)
							bezelRow("Left", outline.bezels.left)
							bezelRow("Right", outline.bezels.right)
						}
					}
				} else {
					Section {
						UtilityPrompt(title: "Choose a Device", symbol: "ruler", message: "See its outline at true size on this screen.")
					}
				}
		}
	}
}

/// An outline drawn to scale, with the screen inside it when there is one. Corners follow Apple's drawing where it gives their profile, and are square where nothing is known.
struct OutlineShape: View {
	let width: Double
	let height: Double
	let cornerRadius: Double
	var profile: [CGPoint]?
	let scale: Double
	let tint: Color
	var screen: DeviceOutline.Screen?
	var caption: String?

	init(outline: DeviceOutline, scale: Double, tint: Color, showsScreen: Bool) {
		width = outline.width
		height = outline.height
		cornerRadius = 0
		profile = outline.profile
		self.scale = scale
		self.tint = tint
		screen = showsScreen ? outline.screen : nil
		caption = nil
	}

	init(width: Double, height: Double, cornerRadius: Double, scale: Double, tint: Color, caption: String?) {
		self.width = width
		self.height = height
		self.cornerRadius = cornerRadius
		self.scale = scale
		self.tint = tint
		screen = nil
		self.caption = caption
	}

	var body: some View {
		let corner = cornerRadius * scale
		ZStack(alignment: .topLeading) {
			CornerOutline(profile: profile?.map { CGPoint(x: $0.x * scale, y: $0.y * scale) }, radius: corner)
				.fill(tint.opacity(0.12))
			CornerOutline(profile: profile?.map { CGPoint(x: $0.x * scale, y: $0.y * scale) }, radius: corner)
				.stroke(tint, lineWidth: 1.5)
			if let screen {
				CornerOutline(profile: screen.profile?.map { CGPoint(x: $0.x * scale, y: $0.y * scale) }, radius: screen.cornerRadius * scale)
					.fill(tint.opacity(0.18))
					.frame(width: screen.width * scale, height: screen.height * scale)
					.offset(x: screen.x * scale, y: screen.y * scale)
			}
			if let caption {
				Text(caption)
					.font(.caption)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
		}
		.frame(width: width * scale, height: height * scale)
		.accessibilityElement()
		.accessibilityLabel("Outline, \(width.trimmed()) by \(height.trimmed()) millimetres")
	}
}

#if os(macOS)
	/// Reports the display the window is on, and again when the window moves to another.
	struct ScreenReader: NSViewRepresentable {
		let onChange: (NSScreen?) -> Void

		func makeNSView(context _: Context) -> TrackingView {
			let view = TrackingView()
			view.onChange = onChange
			return view
		}

		func updateNSView(_ view: TrackingView, context _: Context) {
			view.onChange = onChange
		}

		final class TrackingView: NSView {
			var onChange: ((NSScreen?) -> Void)?

			override func viewDidMoveToWindow() {
				super.viewDidMoveToWindow()
				NotificationCenter.default.removeObserver(self)
				if let window {
					NotificationCenter.default.addObserver(self, selector: #selector(report), name: NSWindow.didChangeScreenNotification, object: window)
				}
				report()
			}

			@objc private func report() {
				let screen = window?.screen
				Task { @MainActor [weak self] in self?.onChange?(screen) }
			}

			deinit {
				NotificationCenter.default.removeObserver(self)
			}
		}
	}
#endif
