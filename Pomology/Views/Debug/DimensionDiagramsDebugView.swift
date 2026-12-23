#if DEBUG
	import SwiftUI

	/// Every internal debug/testing view reachable from the `#if DEBUG` section at the top of `AllPanel` and `MoreView`.
	/// Add a case here and handle it in `DebugDestinationView` to expose a new debug screen.
	nonisolated enum DebugScreen: String, CaseIterable, Identifiable, Codable, Hashable {
		case dimensionDiagrams
		case cameraVisualisers
		case hardwareDiagrams
		case displayDiagrams
		case batteryDiagrams
		case chipDiagrams
		case finishes
		case shareCards

		var id: Self { self }

		var title: String {
			switch self {
				case .dimensionDiagrams: "Dimension Diagrams"
				case .cameraVisualisers: "Camera Visualisers"
				case .hardwareDiagrams: "Ports & Buttons Diagrams"
				case .displayDiagrams: "Display Diagrams"
				case .batteryDiagrams: "Battery Diagrams"
				case .chipDiagrams: "Chip Diagrams"
				case .finishes: "Finishes"
				case .shareCards: "Share Cards"
			}
		}

		var symbol: String {
			switch self {
				case .dimensionDiagrams: "ruler"
				case .cameraVisualisers: "camera"
				case .hardwareDiagrams: "cable.connector.horizontal"
				case .displayDiagrams: "sun.max"
				case .batteryDiagrams: "battery.75percent"
				case .chipDiagrams: "cpu"
				case .finishes: "paintpalette"
				case .shareCards: "square.and.arrow.up"
			}
		}
	}

	struct DebugDestinationView: View {
		let screen: DebugScreen

		var body: some View {
			switch screen {
				case .dimensionDiagrams:
					DimensionDiagramsDebugView()
				case .cameraVisualisers:
					CameraVisualisersDebugView()
				case .hardwareDiagrams:
					HardwareDiagramsDebugView()
				case .displayDiagrams:
					DisplayDiagramsDebugView()
				case .batteryDiagrams:
					BatteryDiagramsDebugView()
				case .chipDiagrams:
					ChipDiagramsDebugView()
				case .finishes:
					FinishesDebugView()
				case .shareCards:
					ShareCardsDebugView()
			}
		}
	}

	/// Shows one representative device for every distinct hardware silhouette so dimension diagrams can be iterated on together.
	struct DimensionDiagramsDebugView: View {
		@Environment(\.catalogue) private var catalogue

		private struct Sample: Identifiable {
			let id: String
			let group: String
			let device: Device
		}

		private var samples: [Sample] {
			var result: [Sample] = []
			var seenIDs = Set<String>()

			func add(_ group: String, _ device: Device?) {
				guard let device, seenIDs.insert(device.id).inserted else { return }
				result.append(Sample(id: device.id, group: group, device: device))
			}

			let iphones = catalogue.devices(in: .iphone)
			add("Modern iPhone", iphones.first { $0.line == "pro" })
			add("Foldable iPhone", iphones.first { $0.line == "duo" })
			add("Classic iPhone", iphones.first { $0.id.contains("se-3") || $0.id == "iphone-8" })

			let ipads = catalogue.devices(in: .ipad)
			add("Modern iPad", ipads.first { $0.line == "pro" })
			add("Classic iPad", ipads.first { $0.screens.first?.specs["cutout"]?.value.string == "Home Button" })

			let macs = catalogue.devices(in: .mac)
			add("MacBook Pro", macs.first { $0.line == "macbook-pro" })
			add("MacBook Pro (PROLED)", macs.first { $0.line == "macbook-pro" && $0.id.contains("proled") })
			add("MacBook Air", macs.first { $0.line == "macbook-air" })
			add("iMac", macs.first { $0.line == "imac" })
			add("Mac mini", macs.first { $0.line == "mac-mini" })
			add("Mac Studio", macs.first { $0.line == "mac-studio" })
			add("Mac Pro", macs.first { $0.line == "mac-pro" })

			let watches = catalogue.devices(in: .watch)
			add("Apple Watch Series", watches.first { $0.line == "series" })
			add("Apple Watch Ultra", watches.first { $0.line == "ultra" })

			add("Apple Vision Pro", catalogue.devices(in: .vision).first)

			let airpods = catalogue.devices(in: .airpods)
			add("AirPods", airpods.first { $0.line == "standard" })
			add("AirPods Pro", airpods.first { $0.line == "pro" })
			add("AirPods Max", airpods.first { $0.line == "max" })

			let homepods = catalogue.devices(in: .homepod)
			add("HomePod", homepods.first { $0.line == "standard" })
			add("HomePod mini", homepods.first { $0.line == "mini" })

			add("Apple TV", catalogue.devices(in: .appletv).first)

			let homeviews = catalogue.devices(in: .homeview)
			add("HomeView", homeviews.first { $0.line == "standard" })
			add("HomeView (Wall Mount)", homeviews.first { $0.line == "wall-mount" })

			return result
		}

		var body: some View {
			ScrollView {
				VStack(alignment: .leading, spacing: 24) {
					ForEach(samples) { sample in
						VStack(alignment: .leading, spacing: 8) {
							HStack(alignment: .firstTextBaseline) {
								Text(sample.group)
									.font(.headline)
								Spacer()
								RouteLink(route: .device(sample.device.id)) {
									Text(sample.device.name)
										.font(.caption)
										.foregroundStyle(.secondary)
								}
								.buttonStyle(.plain)
							}
							DeviceDimensionsGraphic(device: sample.device)
						}
					}
				}
				.frame(maxWidth: 680, alignment: .leading)
				.padding(20)
				.frame(maxWidth: .infinity)
			}
			.scrollEdgeEffectStyle(.soft, for: .all)
			.navigationTitle("Dimension Diagrams")
			.toolbarTitleView("Dimension Diagrams")
		}
	}

	/// Shows one representative device for every distinct camera layout, with each lens's details.
	struct CameraVisualisersDebugView: View {
		@Environment(\.catalogue) private var catalogue

		private struct Sample: Identifiable {
			let id: String
			let group: String
			let device: Device
		}

		private var samples: [Sample] {
			var result: [Sample] = []
			var seenIDs = Set<String>()

			func add(_ group: String, _ device: Device?) {
				guard let device, !device.cameras.isEmpty, seenIDs.insert(device.id).inserted else { return }
				result.append(Sample(id: device.id, group: group, device: device))
			}

			let iphones = catalogue.devices(in: .iphone)
			add("Triple Plateau (17/18 Pro)", iphones.first { $0.id == "iphone-18-pro" || $0.id == "iphone-17-pro" })
			add("Triple Square (11–16 Pro)", iphones.first { $0.id == "iphone-16-pro" })
			add("Dual Horizontal Plateau (Duo)", iphones.first { $0.line == "duo" })
			add("Dual Vertical Pill (16/17)", iphones.first { $0.id == "iphone-17" || $0.id == "iphone-16" })
			add("Dual Diagonal (13–15)", iphones.first { $0.id == "iphone-15" })
			add("Dual Horizontal (7/8 Plus)", iphones.first { $0.id == "iphone-8-plus" })
			add("Single Plateau (Air)", iphones.first { $0.line == "air" })
			add("Single Corner (16e/17e/SE)", iphones.first { $0.id == "iphone-17e" || $0.id == "iphone-16e" })

			let ipads = catalogue.devices(in: .ipad)
			add("iPad Pro Dual (4th–6th gen)", ipads.first { $0.rearCameras.count >= 2 })
			add("iPad Pro Single (M4/M5)", ipads.first { $0.line == "pro" && $0.rearCameras.count == 1 })
			add("iPad Air", ipads.first { $0.line == "air" })
			add("iPad", ipads.first { $0.line == "standard" })
			add("iPad mini", ipads.first { $0.line == "mini" })
			add("iPad, ultra-wide front camera", ipads.first { $0.frontCameras.contains { ($0.specs["fieldOfView"]?.value.number ?? 0) >= 100 } })

			add("Mac, front camera only", catalogue.devices(in: .mac).first { !$0.cameras.isEmpty })
			add("iPod touch", catalogue.devices(in: .ipod).first { !$0.cameras.isEmpty })

			return result
		}

		var body: some View {
			ScrollView {
				VStack(alignment: .leading, spacing: 24) {
					ForEach(samples) { sample in
						VStack(alignment: .leading, spacing: 8) {
							HStack(alignment: .firstTextBaseline) {
								Text(sample.group)
									.font(.headline)
								Spacer()
								RouteLink(route: .device(sample.device.id)) {
									Text(sample.device.name)
										.font(.caption)
										.foregroundStyle(.secondary)
								}
								.buttonStyle(.plain)
							}
							DeviceCameraVisualiser(device: sample.device)
						}
					}
				}
				.frame(maxWidth: 680, alignment: .leading)
				.padding(20)
				.frame(maxWidth: .infinity)
			}
			.scrollEdgeEffectStyle(.soft, for: .all)
			.navigationTitle("Camera Visualisers")
			.toolbarTitleView("Camera Visualisers")
		}
	}

	/// Shows one representative device for every distinct ports & buttons diagram.
	struct HardwareDiagramsDebugView: View {
		@Environment(\.catalogue) private var catalogue

		private struct Sample: Identifiable {
			let id: String
			let group: String
			let device: Device
		}

		private var samples: [Sample] {
			var result: [Sample] = []
			var seenIDs = Set<String>()

			func add(_ group: String, _ device: Device?) {
				guard let device, seenIDs.insert(device.id).inserted else { return }
				result.append(Sample(id: device.id, group: group, device: device))
			}

			let iphones = catalogue.devices(in: .iphone)
			add("Modern iPhone (Pro)", iphones.first { $0.line == "pro" })
			add("Classic iPhone (Home Button)", iphones.first { $0.id.contains("se-3") || $0.id == "iphone-8" })

			let ipads = catalogue.devices(in: .ipad)
			add("Modern iPad", ipads.first { $0.line == "pro" })
			add("Classic iPad", ipads.first { $0.screens.first?.specs["cutout"]?.value.string == "Home Button" })

			let macs = catalogue.devices(in: .mac)
			add("MacBook Pro (3× TB + HDMI + SD)", macs.first { $0.line == "macbook-pro" && ($0.specs["thunderboltPorts"]?.value.number ?? 0) == 3 })
			add("MacBook Pro (PROLED)", macs.first { $0.line == "macbook-pro" && $0.id.contains("proled") })
			add("MacBook Air (MagSafe + 2× TB)", macs.first { $0.line == "macbook-air" && $0.specs["magSafePort"]?.value.bool == true })
			add("MacBook Neo (USB-C)", macs.first { $0.line == "macbook-neo" })
			add("Mac mini (M4)", macs.first { $0.line == "mac-mini" })
			add("Mac Studio", macs.first { $0.line == "mac-studio" })
			add("iMac", macs.first { $0.line == "imac" })

			let watches = catalogue.devices(in: .watch)
			add("Apple Watch Series", watches.first { $0.line == "series" })
			add("Apple Watch Ultra", watches.first { $0.line == "ultra" })

			add("Apple Vision Pro", catalogue.devices(in: .vision).first)
			add("Apple TV", catalogue.devices(in: .appletv).first)

			return result
		}

		var body: some View {
			ScrollView {
				VStack(alignment: .leading, spacing: 24) {
					ForEach(samples) { sample in
						VStack(alignment: .leading, spacing: 8) {
							HStack(alignment: .firstTextBaseline) {
								Text(sample.group)
									.font(.headline)
								Spacer()
								RouteLink(route: .device(sample.device.id)) {
									Text(sample.device.name)
										.font(.caption)
										.foregroundStyle(.secondary)
								}
								.buttonStyle(.plain)
							}
							DeviceHardwareDiagram(device: sample.device)
						}
					}
				}
				.frame(maxWidth: 680, alignment: .leading)
				.padding(20)
				.frame(maxWidth: .infinity)
			}
			.scrollEdgeEffectStyle(.soft, for: .all)
			.navigationTitle("Ports & Buttons")
			.toolbarTitleView("Ports & Buttons")
		}
	}

	/// Shows every distinct display diagram in the catalogue, once each, with how many devices share it.
	struct DisplayDiagramsDebugView: View {
		@Environment(\.catalogue) private var catalogue

		private struct Sample: Identifiable {
			let device: Device
			var count = 1
			var id: String { device.id }
		}

		private struct SampleGroup: Identifiable {
			let title: String
			let samples: [Sample]
			var id: String { title }
		}

		private var groups: [SampleGroup] {
			let categories: [(String, DeviceCategory)] = [("iPhone", .iphone), ("iPad", .ipad), ("Mac", .mac), ("Apple Watch", .watch), ("HomeView", .homeview)]
			return categories.map { title, category in
				var samples: [Sample] = []
				var positions: [String: Int] = [:]
				for device in catalogue.devices(in: category) {
					let diagram = DeviceDisplayDiagram(device: device)
					guard diagram.hasItems else { continue }
					if let position = positions[diagram.signature] {
						samples[position].count += 1
					} else {
						positions[diagram.signature] = samples.count
						samples.append(Sample(device: device))
					}
				}
				return SampleGroup(title: title, samples: samples)
			}
		}

		var body: some View {
			ScrollView {
				LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 20, alignment: .top)], alignment: .leading, spacing: 24) {
					ForEach(groups) { group in
						Section {
							ForEach(group.samples) { sample in
								VStack(alignment: .leading, spacing: 8) {
									HStack(alignment: .firstTextBaseline) {
										RouteLink(route: .device(sample.device.id)) {
											Text(sample.device.name)
												.font(.subheadline.weight(.medium))
										}
										.buttonStyle(.plain)
										Spacer()
										if sample.count > 1 {
											Text("\(sample.count) devices")
												.font(.caption)
												.foregroundStyle(.secondary)
										}
									}
									DeviceDisplayDiagram(device: sample.device)
								}
							}
						} header: {
							Text(group.title)
								.font(.title2.bold())
								.frame(maxWidth: .infinity, alignment: .leading)
						}
					}
				}
				.padding(20)
			}
			.scrollEdgeEffectStyle(.soft, for: .all)
			.navigationTitle("Display Diagrams")
			.toolbarTitleView("Display Diagrams")
		}
	}

	/// Shows one representative device for every distinct battery diagram.
	struct BatteryDiagramsDebugView: View {
		@Environment(\.catalogue) private var catalogue

		private struct Sample: Identifiable {
			let id: String
			let group: String
			let device: Device
		}

		private var samples: [Sample] {
			var result: [Sample] = []
			var seenIDs = Set<String>()

			func add(_ group: String, _ device: Device?) {
				guard let device, DeviceBatteryDiagram(device: device).hasItems, seenIDs.insert(device.id).inserted else { return }
				result.append(Sample(id: device.id, group: group, device: device))
			}

			func has(_ device: Device, _ key: String) -> Bool {
				device.specs[key]?.value.number != nil
			}

			func wireless(_ device: Device) -> WirelessCharging.Standard? {
				device.specs["wirelessCharging"].flatMap { WirelessCharging($0.value)?.standard }
			}

			let iphones = catalogue.devices(in: .iphone)
			add("iPhone with MagSafe", iphones.first { wireless($0)?.hasMagSafe == true && has($0, "fastChargeTime") })
			add("iPhone with Qi", iphones.first { wireless($0) == .qi })
			add("iPhone, no wireless or fast charging", iphones.first { wireless($0) == WirelessCharging.Standard.none && !has($0, "fastChargeTime") })
			add("iPhone with two displays", iphones.first { has($0, "videoPlaybackOuter") })

			let ipads = catalogue.devices(in: .ipad)
			add("iPad with fast charge", ipads.first { has($0, "fastChargeTime") })
			add("iPad without fast charge", ipads.first { !has($0, "fastChargeTime") })

			let macs = catalogue.devices(in: .mac).filter { has($0, "batteryEnergy") }
			add("MacBook with fast charge", macs.first { has($0, "fastChargeAdapter") })
			add("Older MacBook with MagSafe", macs.last { $0.specs["magSafePort"]?.value.bool == true && !has($0, "fastChargeAdapter") })
			add("MacBook with USB-C only", macs.first { $0.specs["chargingConnector"]?.value.strings == ["USB-C"] })

			let watches = catalogue.devices(in: .watch)
			add("Apple Watch with Low Power Mode", watches.first { has($0, "batteryLifeLowPower") })
			add("Apple Watch without Low Power Mode", watches.first { !has($0, "batteryLifeLowPower") })
			add("Apple Watch without fast charging", watches.first { !has($0, "fastChargeTo80") && !has($0, "fastChargeAdapter") })

			let airpods = catalogue.devices(in: .airpods)
			func cases(_ device: Device, have key: String) -> Int {
				(device.chargingCases ?? []).count { $0.specs[key]?.value.bool == true }
			}
			func connectors(_ device: Device) -> Set<String> {
				Set((device.chargingCases ?? []).compactMap { $0.specs["chargingCaseConnector"]?.value.string })
			}
			func count(_ device: Device) -> Int { device.chargingCases?.count ?? 0 }

			add("AirPods with MagSafe", airpods.first { count($0) > 0 && cases($0, have: "chargingCaseMagSafe") == count($0) })
			add("AirPods, MagSafe depends on the case", airpods.first { (1 ..< max(count($0), 1)).contains(cases($0, have: "chargingCaseMagSafe")) })
			add("AirPods with Qi", airpods.first { cases($0, have: "chargingCaseQi") > 0 && cases($0, have: "chargingCaseMagSafe") == 0 })
			add("AirPods, no wireless", airpods.first { count($0) > 0 && cases($0, have: "chargingCaseQi") == 0 && cases($0, have: "chargingCaseMagSafe") == 0 })
			add("AirPods with Lightning or USB-C cases", airpods.first { connectors($0).count > 1 })
			add("AirPods Max", airpods.first { $0.line == "max" })

			let ipods = catalogue.devices(in: .ipod)
			add("iPod with video", ipods.first { has($0, "videoPlayback") })
			add("iPod, audio only", ipods.first { !has($0, "videoPlayback") })

			add("Apple Vision Pro", catalogue.devices(in: .vision).first)

			return result
		}

		var body: some View {
			ScrollView {
				VStack(alignment: .leading, spacing: 24) {
					ForEach(samples) { sample in
						VStack(alignment: .leading, spacing: 8) {
							HStack(alignment: .firstTextBaseline) {
								Text(sample.group)
									.font(.headline)
								Spacer()
								RouteLink(route: .device(sample.device.id)) {
									Text(sample.device.name)
										.font(.caption)
										.foregroundStyle(.secondary)
								}
								.buttonStyle(.plain)
							}
							DeviceBatteryDiagram(device: sample.device)
						}
					}
				}
				.frame(maxWidth: 680, alignment: .leading)
				.padding(20)
				.frame(maxWidth: .infinity)
			}
			.scrollEdgeEffectStyle(.soft, for: .all)
			.navigationTitle("Battery Diagrams")
			.toolbarTitleView("Battery Diagrams")
		}
	}
#endif
