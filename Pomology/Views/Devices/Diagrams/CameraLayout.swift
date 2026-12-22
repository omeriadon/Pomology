import Foundation

/// Everything in the camera on the back of a device, in millimetres from the top left corner, seen from behind.
struct CameraLayout {
	/// How a label's line leaves the part.
	enum Exit { case left, right, topLeft, topRight }

	struct Item: Identifiable {
		let id: Int
		let kind: LayoutPart.Kind
		let x: Double
		let y: Double
		let width: Double
		let height: Double
		let label: String?
		var exit: Exit = .right
	}

	/// The raised glass or metal around the lenses.
	struct Plateau {
		let x: Double
		let y: Double
		let width: Double
		let height: Double
		let radius: Double
		/// Solid black glass, like iPhone X's, rather than part of the back.
		let isDark: Bool
	}

	let items: [Item]
	let plateaus: [Plateau]

	/// Nil when the catalogue doesn't know where the camera is. `within` leaves out what's past the part of the back that's drawn.
	init?(_ device: Device, within width: Double = .infinity) {
		var items: [Item] = [], plateaus: [Plateau] = []
		for (index, part) in device.parts(on: .back, state: .closed).enumerated() {
			guard let kind = part.kind, let centre = part.centre, let across = part.width, let down = part.height, centre.x < width else { continue }
			switch kind {
				case .plateau:
					plateaus.append(Plateau(x: centre.x - across / 2, y: centre.y - down / 2, width: across, height: down, radius: part.radius ?? 0, isDark: part.dark == true))
				case .mainCamera, .ultraWideCamera, .telephotoCamera, .flash, .microphone, .lidar, .ambientLight:
					items.append(Item(id: index, kind: kind, x: centre.x, y: centre.y, width: across, height: down, label: part.label))
				default: break
			}
		}
		guard items.contains(where: \.kind.isLens) else { return nil }
		self.items = items.map { item in
			var placed = item
			placed.exit = Self.exit(of: item, among: items)
			return placed
		}
		self.plateaus = plateaus
	}

	/// The lowest point of the camera.
	var bottom: Double {
		(plateaus.map { $0.y + $0.height } + items.map { $0.y + $0.height / 2 }).max() ?? 0
	}

	/// Lines go straight out to the side where nothing's in the way, with lenses on the left if they can be. Otherwise they go up.
	private static func exit(of item: Item, among items: [Item]) -> Exit {
		func isClear(_ isLeft: Bool, by margin: Double) -> Bool {
			!items.contains { other in
				other.id != item.id && (isLeft ? other.x < item.x : other.x > item.x) && abs(other.y - item.y) < other.height / 2 + margin
			}
		}
		if item.kind.isLens {
			let first = items.filter(\.kind.isLens).map(\.x).min() ?? item.x
			if item.x - first < 1 { return .left }
			return isClear(false, by: 3) ? .right : isClear(true, by: 0) ? .left : .topLeft
		}
		return isClear(false, by: 1.2) ? .right : isClear(true, by: 0) ? .left : .topRight
	}
}

extension LayoutPart.Kind {
	/// The catalogue's camera this lens is. iPads call their main camera "Wide" or "Rear".
	func lens(in cameras: [SpecGroup]) -> SpecGroup? {
		switch self {
			case .mainCamera: cameras.first { $0.id == "main" || $0.id == "wide" || $0.id == "rear" }
			case .ultraWideCamera: cameras.first { $0.id == "ultra-wide" }
			case .telephotoCamera: cameras.first { $0.id == "telephoto" }
			default: nil
		}
	}
}
