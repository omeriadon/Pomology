#if DEBUG
	import SwiftData
	import SwiftUI

	/// The pages that lost the most when photos and logos were withheld, to check nothing looks broken without them.
	/// See `Docs/withheld-content.md`.
	private struct WithheldPreview: View {
		enum Page {
			case devices, device(String), part(String), bands, services, leadership, leader, event(String), system(String), more, about
		}

		@Environment(\.catalogue) private var catalogue
		let page: Page
		/// Empty and in memory, so previews never touch anyone's real collection.
		private static let container = try! ModelContainer(for: SavedDevice.self, OwnedColour.self, SavedComparison.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))

		var body: some View {
			NavigationStack { content }
				.environment(Browser())
				.environment(SavedLibrary(context: Self.container.mainContext))
				.modelContainer(Self.container)
				.fontDesign(.monospaced)
		}

		@ViewBuilder
		private var content: some View {
			switch page {
				case .devices: DevicesView()
				case let .device(id): if let device = catalogue.device(id) { DeviceView(device: device) }
				case let .part(id): if let part = catalogue.parts(.band).first(where: { $0.id == id }) { PartView(part: part) }
				case .bands: BandListView(parts: catalogue.parts(.band))
				case .services: ServicesView()
				case .leadership: LeadershipView()
				case .leader: if let leader = catalogue.leaders.first { LeaderView(leader: leader) }
				case let .event(id): if let event = catalogue.events.first(where: { $0.id == id }) ?? catalogue.events.first { EventView(event: event) }
				case let .system(id): if let system = catalogue.system(id) ?? catalogue.systems.first { SystemView(system: system) }
				case .more: MoreView(selection: .constant(nil))
				case .about: AboutView()
			}
		}
	}

	#Preview("0 Device, phone", traits: .fixedLayout(width: 393, height: 852)) {
		WithheldPreview(page: .device("iphone-17-pro")).preferredColorScheme(.light)
	}

	#Preview("1 Device, Mac, dark", traits: .fixedLayout(width: 1100, height: 760)) {
		WithheldPreview(page: .device("macbook-pro-14-inch-m5")).preferredColorScheme(.dark)
	}

	#Preview("2 Devices, phone, dark", traits: .fixedLayout(width: 393, height: 852)) {
		WithheldPreview(page: .devices).preferredColorScheme(.dark)
	}

	#Preview("3 Bands, phone", traits: .fixedLayout(width: 393, height: 852)) {
		WithheldPreview(page: .bands).preferredColorScheme(.light)
	}

	#Preview("4 Band, phone, dark", traits: .fixedLayout(width: 393, height: 852)) {
		WithheldPreview(page: .part("sport-band")).preferredColorScheme(.dark)
	}

	#Preview("5 Band, Mac", traits: .fixedLayout(width: 1100, height: 760)) {
		WithheldPreview(page: .part("sport-band")).preferredColorScheme(.light)
	}

	#Preview("6 Services, phone", traits: .fixedLayout(width: 393, height: 852)) {
		WithheldPreview(page: .services).preferredColorScheme(.light)
	}

	#Preview("7 Leadership, phone, dark", traits: .fixedLayout(width: 393, height: 852)) {
		WithheldPreview(page: .leadership).preferredColorScheme(.dark)
	}

	#Preview("8 Event, phone", traits: .fixedLayout(width: 393, height: 852)) {
		WithheldPreview(page: .event("")).preferredColorScheme(.light)
	}

	#Preview("9 System, Mac, dark", traits: .fixedLayout(width: 1100, height: 760)) {
		WithheldPreview(page: .system("ios-26")).preferredColorScheme(.dark)
	}

	#Preview("10 More, phone", traits: .fixedLayout(width: 393, height: 852)) {
		WithheldPreview(page: .more).preferredColorScheme(.light)
	}

	#Preview("11 About, phone", traits: .fixedLayout(width: 393, height: 1500)) {
		WithheldPreview(page: .about).preferredColorScheme(.light)
	}
#endif
