import SwiftUI

/// Line drawings of AirPods, HomePod and Apple Vision Pro, traced from Apple's 3D models and product photos.
extension DeviceDrawing {
	// MARK: AirPods

	/// How an AirPod is shaped. The buds are traced in shares of their own size, then fitted to the size Apple gives.
	private struct Bud {
		let width: Double
		let height: Double
		/// Where the ear part ends and the stem runs on, measured down from the top.
		let head: Double

		/// The traced drawings are 700 units tall with a 399 unit head. Below the head only the stem changes length.
		func place(_ x: Double, _ y: Double, traced: (left: Double, width: Double, height: Double)) -> (Double, Double) {
			let down = y <= traced.height
				? y / traced.height * head
				: head + (y - traced.height) / (700 - traced.height) * (height - head)
			return ((x - traced.left) / traced.width * width, down)
		}
	}

	private static func isEarly(_ device: Device) -> Bool {
		device.id == "airpods-1st-generation" || device.id == "airpods-2nd-generation"
	}

	/// The left AirPod, looking at the side that faces the ear.
	static func airPodFront(_ device: Device, width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		if device.line == "pro" {
			func at(_ x: Double, _ y: Double) -> (Double, Double) { ((x - 32) / 455 * width, (y - 22) / 668 * height) }
			func size(_ units: Double) -> Double { units / 668 * height }
			let stemLeft = at(79, 0).0, stemWidth = at(221, 0).0 - stemLeft
			art.body(art.uneven(stemLeft, at(0, 250).1, stemWidth, height - at(0, 250).1, topLeft: 0, bottomLeft: stemWidth * 0.36, bottomRight: stemWidth * 0.36, topRight: 0))
			art.dark(art.capsule(at(150, 0).0, at(0, 664).1, size(74), size(24)), fill: 0.26)
			art.body(art.curve([(32, 170), (44, 115), (74, 68), (125, 33), (190, 22), (262, 40), (330, 82), (385, 135), (392, 240), (350, 350), (300, 373), (250, 376), (185, 357), (118, 309), (62, 247), (38, 208)].map { at($0.0, $0.1) }))
			art.dark(art.capsule(at(153, 0).0, at(0, 121).1, size(86), size(56), degrees: 32), fill: 0.3)
			// The ear tip sits in front of the bud.
			art.body(art.curve([(375, 123), (424, 137), (463, 175), (487, 245), (478, 305), (446, 352), (400, 382), (345, 392), (292, 375), (250, 336), (230, 282), (230, 228), (252, 178), (290, 143), (332, 126)].map { at($0.0, $0.1) }))
			art.detail(art.ellipse(at(404, 0).0, at(0, 266).1, size(78), size(108), degrees: 17), fill: 0.05, stroke: 0.3)
			art.dark(art.ellipse(at(390, 0).0, at(0, 264).1, size(42), size(88), degrees: 17), fill: 0.32)
			return art
		}
		let early = isEarly(device)
		let bud = Bud(width: width, height: height, head: early ? 17 : height * 0.57)
		func at(_ x: Double, _ y: Double) -> (Double, Double) { bud.place(x, y, traced: (1223, 427, 399)) }
		func size(_ units: Double) -> Double { units / 399 * bud.head }
		let stemLeft = at(early ? 1272 : 1263, 0).0, stemWidth = at(early ? 1408 : 1418, 0).0 - stemLeft
		art.body(art.uneven(stemLeft, bud.head * 0.6, stemWidth, height - bud.head * 0.6, topLeft: 0, bottomLeft: stemWidth * (early ? 0.18 : 0.34), bottomRight: stemWidth * (early ? 0.18 : 0.34), topRight: 0))
		if early {
			// The metal ring around the microphone.
			art.detail(art.line([(stemLeft + 0.2, height - 1.9), (stemLeft + stemWidth - 0.2, height - 1.9)]), stroke: 0.42)
		} else {
			art.dark(art.ellipse(at(1303, 0).0, at(0, 672).1, size(46), size(34), degrees: 20), fill: 0.26)
		}
		art.body(art.curve([(1223, 175), (1232, 118), (1256, 62), (1300, 22), (1365, 1), (1432, 10), (1520, 53), (1597, 108), (1640, 160), (1650, 212), (1638, 278), (1609, 338), (1565, 379), (1520, 395), (1470, 398), (1400, 380), (1325, 334), (1262, 272), (1232, 222)].map { at($0.0, $0.1) }))
		art.detail(art.ellipse(at(1597, 0).0, at(0, 258).1, size(84), size(186), degrees: 14), fill: 0.05, stroke: 0.3)
		art.dark(art.ellipse(at(1583, 0).0, at(0, 256).1, size(48), size(166), degrees: 14), fill: 0.32)
		art.dark(art.capsule(at(1435, 0).0, at(0, 190).1, size(early ? 56 : 82), size(early ? 40 : 56), degrees: 35), fill: 0.3)
		if !early {
			art.dark(art.curve([(1273, 66), (1310, 28), (1362, 8), (1420, 4), (1426, 12), (1370, 22), (1322, 42), (1284, 74)].map { at($0.0, $0.1) }), fill: 0.3)
		}
		return art
	}

	/// The same AirPod from the front of the head: stem on the left, ear part on the right.
	static func airPodSide(_ device: Device, width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		if device.line == "pro" {
			func at(_ x: Double, _ y: Double) -> (Double, Double) { ((x - 608) / 545 * width, (y - 22) / 668 * height) }
			art.body(art.curve([(1035, 126), (1085, 140), (1126, 176), (1149, 226), (1153, 275), (1140, 325), (1112, 362), (1072, 386), (1025, 392), (965, 375), (960, 240)].map { at($0.0, $0.1) }))
			art.body(Path { path in
				path.addPath(art.curve([(608, 340), (613, 285), (630, 210), (664, 145), (712, 95), (780, 55), (850, 32), (915, 22), (968, 34), (1010, 75), (1034, 130), (1043, 195), (1036, 262), (1012, 325), (975, 367), (936, 376), (893, 361), (850, 330), (812, 310), (783, 318), (762, 350), (755, 430), (725, 500), (640, 500), (608, 430)].map { at($0.0, $0.1) }))
			}.union(art.uneven(at(608, 0).0, at(0, 330).1, at(755, 0).0, height - at(0, 330).1, topLeft: 0, bottomLeft: at(655, 0).0, bottomRight: at(655, 0).0, topRight: 0)))
			art.detail(art.curve([(868, 30), (897, 90), (910, 170), (909, 250), (900, 310), (884, 354)].map { at($0.0, $0.1) }, closed: false), stroke: 0.2)
			art.dark(art.curve([(733, 81), (720, 112), (680, 160), (650, 212), (626, 235), (628, 205), (656, 148), (694, 104)].map { at($0.0, $0.1) }), fill: 0.3)
			return art
		}
		let early = isEarly(device)
		let bud = Bud(width: width, height: height, head: early ? 17 : height * 0.57)
		func at(_ x: Double, _ y: Double) -> (Double, Double) { bud.place(x, y, traced: (1777, 421, 399)) }
		let stem = at(early ? 1905 : 1936, 0).0
		let inner: [(Double, Double)] = early
			? [(2000, 316), (1962, 294), (1932, 292), (1910, 322), (1905, 420), (1885, 480), (1800, 480), (1777, 420)]
			: [(2002, 307), (1970, 287), (1948, 294), (1938, 328), (1936, 420), (1912, 480), (1802, 480), (1777, 420)]
		art.body(art.curve(([(1777, 330), (1782, 262), (1797, 205), (1832, 138), (1890, 72), (1965, 27), (2040, 5), (2098, 3), (2146, 27), (2180, 82), (2196, 165), (2197, 245), (2184, 322), (2158, 380), (2122, 399), (2084, 389), (2042, 348)] + inner).map { at($0.0, $0.1) })
			.union(art.uneven(0, at(0, 322).1, stem, height - at(0, 322).1, topLeft: 0, bottomLeft: stem * (early ? 0.18 : 0.32), bottomRight: stem * (early ? 0.18 : 0.32), topRight: 0)))
		art.detail(art.curve([(2072, 4), (2084, 90), (2082, 190), (2072, 280), (2054, 356)].map { at($0.0, $0.1) }, closed: false), stroke: 0.2)
		if early {
			art.detail(art.line([(0.2, height - 1.9), (stem - 0.2, height - 1.9)]), stroke: 0.42)
		} else {
			art.dark(art.curve([(1897, 71), (1888, 100), (1850, 152), (1822, 202), (1800, 218), (1802, 190), (1828, 138), (1862, 95)].map { at($0.0, $0.1) }), fill: 0.3)
			art.dark(art.curve([(2099, 5), (2130, 18), (2147, 48), (2148, 72), (2128, 70), (2108, 42)].map { at($0.0, $0.1) }), fill: 0.3)
		}
		return art
	}

	/// The closed charging case. Its corners are long, soft curves: from the front only the middle of the top and bottom is flat, and the sides are straight only from the lid's seam to a little below the middle.
	static func airPodsCase(_ device: Device, width: Double, height: Double, isSide: Bool, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		let early = isEarly(device)
		let seam = height * (early ? 0.255 : 0.33)
		if isSide {
			art.body(art.capsule(width / 2, height / 2, width, height))
		} else {
			let flat = width * (early ? 0.32 : 0.42) / 2, middle = width / 2
			let upper = early ? seam : seam * 0.97, lower = early ? height * 0.66 : height * 0.56
			let bend = 0.62
			func corner(_ path: inout Path, from start: (Double, Double), to end: (Double, Double), around corner: (Double, Double)) {
				func toward(_ point: (Double, Double)) -> CGPoint { art.point(point.0 + (corner.0 - point.0) * bend, point.1 + (corner.1 - point.1) * bend) }
				path.addLine(to: art.point(start.0, start.1))
				path.addCurve(to: art.point(end.0, end.1), control1: toward(start), control2: toward(end))
			}
			art.body(Path { path in
				path.move(to: art.point(middle - flat, 0))
				corner(&path, from: (middle + flat, 0), to: (width, upper), around: (width, 0))
				corner(&path, from: (width, lower), to: (middle + flat, height), around: (width, height))
				corner(&path, from: (middle - flat, height), to: (0, lower), around: (0, height))
				corner(&path, from: (0, upper), to: (middle - flat, 0), around: (0, 0))
				path.closeSubpath()
			})
		}
		art.detail(art.line([(0.3, seam), (width - 0.3, seam)]), stroke: 0.34)
		if !isSide, let light = device.part(.statusLight, on: .front, state: .chargingCase), let centre = light.centre, let size = light.width {
			art.dark(art.circle(centre.x, centre.y, diameter: max(size, 1.6 / scale)), fill: 0.4)
		}
		return art
	}

	// MARK: AirPods Max

	static func airPodsMaxFront(width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		func at(_ x: Double, _ y: Double) -> (Double, Double) { ((x - 4) / 339 * width, (y - 797) / 375 * height) }
		func mirrored(_ points: [(Double, Double)]) -> [(Double, Double)] { points.map { (347 - $0.0, $0.1) } }
		let sides: [([(Double, Double)]) -> [(Double, Double)]] = [{ $0 }, mirrored]
		for side in sides {
			// Stem, cushion, then the cup in front of both.
			art.body(art.polygon(side([(10, 966), (21, 966), (21, 1012), (10, 1012)]).map { at($0.0, $0.1) }), fill: 0.14)
			art.body(art.curve(side([(48, 984), (62, 976), (76, 984), (92, 1012), (124, 1072), (150, 1122), (154, 1138), (144, 1150), (126, 1150), (98, 1110), (62, 1040), (46, 1004)]).map { at($0.0, $0.1) }), fill: 0.12)
			art.body(art.curve(side([(10, 1012), (16, 996), (30, 991), (44, 998), (60, 1022), (94, 1088), (122, 1142), (121, 1160), (106, 1172), (88, 1168), (66, 1144), (36, 1092), (16, 1044)]).map { at($0.0, $0.1) }))
		}
		// The knitted canopy hangs under the frame.
		let canopy: [(Double, Double)] = [(50, 884), (76, 860), (112, 842), (150, 834), (173.5, 833), (197, 834), (235, 842), (271, 860), (297, 884)]
		art.detail(art.curve(canopy.map { at($0.0, $0.1) }, closed: false), stroke: 0.3)
		let outer: [(Double, Double)] = [(4, 966), (8, 928), (22, 892), (48, 852), (86, 820), (128, 802), (173.5, 797), (219, 802), (261, 820), (299, 852), (325, 892), (339, 928), (343, 966)]
		let inner: [(Double, Double)] = [(321, 966), (318, 932), (307, 902), (286, 866), (256, 836), (217, 817), (173.5, 811), (130, 817), (91, 836), (61, 866), (40, 902), (29, 932), (26, 966)]
		let band = art.curve(outer.map { at($0.0, $0.1) }, closed: false)
		let under = art.curve(inner.map { at($0.0, $0.1) }, closed: false)
		art.body(joined(band, under))
		return art
	}

	/// One line from two open curves, the second starting where the first ends up. Closed unless there's more to add.
	private static func joined(_ first: Path, _ second: Path, isClosed: Bool = true) -> Path {
		var path = first
		// swiftformat:disable:next preferForLoop
		second.forEach { element in
			switch element {
				case let .move(to), let .line(to): path.addLine(to: to)
				case let .quadCurve(to, control): path.addQuadCurve(to: to, control: control)
				case let .curve(to, control1, control2): path.addCurve(to: to, control1: control1, control2: control2)
				case .closeSubpath: break
			}
		}
		if isClosed { path.closeSubpath() }
		return path
	}

	/// The right cup from outside, with the Digital Crown towards the back of the head and the button towards the front.
	static func airPodsMaxSide(_ device: Device, width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		func at(_ x: Double, _ y: Double) -> (Double, Double) { ((x - 1180) / 161 * width, (y - 797) / 375 * height) }
		// The canopy between the two arms of the frame.
		art.detail(art.curve([(1229, 818), (1244, 832), (1261, 836), (1278, 832), (1293, 818)].map { at($0.0, $0.1) }, closed: false), stroke: 0.3)
		art.body(art.polygon([(1256, 960), (1266, 960), (1266, 1000), (1256, 1000)].map { at($0.0, $0.1) }), fill: 0.14)
		let left: [(Double, Double)] = [(1219, 797), (1219, 830), (1221, 858), (1232, 876), (1247, 888), (1251, 906), (1251, 966)]
		let right = left.reversed().map { (2522 - $0.0, $0.1) }
		let innerRight: [(Double, Double)] = [(1290, 797), (1290, 832), (1285, 852), (1274, 864), (1261, 868)]
		let innerLeft = innerRight.reversed().dropFirst().map { (2522 - $0.0, $0.1) }
		art.body(joined(
			joined(art.curve(left.map { at($0.0, $0.1) }, closed: false), art.curve(right.map { at($0.0, $0.1) }, closed: false), isClosed: false),
			art.curve((innerRight + innerLeft).map { at($0.0, $0.1) }, closed: false)
		))
		// The cushion shows just past the cup, then the cup with its two controls on top.
		art.body(art.curve([(1200, 1012), (1222, 992), (1261, 984), (1300, 992), (1322, 1012), (1316, 1060), (1206, 1060)].map { at($0.0, $0.1) }), fill: 0.12)
		for part in device.parts(on: .right) where part.kind == .crown || part.kind == .listeningMode {
			guard let centre = part.centre, let across = part.width, let down = part.height else { continue }
			art.body(art.capsule(centre.x, centre.y, across, down, degrees: centre.x < width / 2 ? -14 : 14), fill: 0.24)
		}
		art.body(art.curve([(1180, 1082), (1183, 1042), (1194, 1012), (1220, 997), (1261, 993), (1302, 997), (1328, 1012), (1338, 1042), (1341, 1082), (1336, 1122), (1319, 1152), (1292, 1168), (1261, 1172), (1230, 1168), (1203, 1152), (1186, 1122)].map { at($0.0, $0.1) }))
		return art
	}

	// MARK: HomePod

	static func homePod(_ device: Device, width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		let middle = width / 2
		if device.line == "mini" {
			// A ball with its top and bottom sliced off flat.
			let radius = width / 2
			let foot = 5.2
			let bottom = height - 1.6
			let centre = bottom - (radius - foot)
			let topHalf = (radius * radius - centre * centre).squareRoot()
			let bottomHalf = (radius * radius - (bottom - centre) * (bottom - centre)).squareRoot()
			art.body(art.rounded(middle - bottomHalf + 1.5, bottom - 2, bottomHalf * 2 - 3, 3.6, radius: 1), fill: 0.18)
			let top = asin(centre / radius) * 180 / .pi, base = asin((bottom - centre) / radius) * 180 / .pi
			art.body(Path { path in
				path.move(to: art.point(middle - topHalf, 0))
				path.addLine(to: art.point(middle + topHalf, 0))
				path.addArc(center: art.point(middle, centre), radius: radius * scale, startAngle: .degrees(-top), endAngle: .degrees(base), clockwise: false)
				path.addLine(to: art.point(middle - bottomHalf, bottom))
				path.addArc(center: art.point(middle, centre), radius: radius * scale, startAngle: .degrees(180 - base), endAngle: .degrees(180 + top), clockwise: false)
				path.closeSubpath()
			})
			art.dark(art.rounded(middle - topHalf * 0.86, 0, topHalf * 1.72, max(1.4, 1.6 / scale), radius: 0.6), fill: 0.3)
			return art
		}
		// A cylinder that rounds over into a flat glass top and a small foot.
		art.body(art.rounded(middle - 42, height - 6, 84, 6, radius: 2), fill: 0.18)
		let wall = height - 2.6
		let flat = 40.0
		art.body(Path { path in
			path.move(to: art.point(middle - flat, 0))
			path.addLine(to: art.point(middle + flat, 0))
			path.addCurve(to: art.point(width, 44), control1: art.point(middle + flat + 21, 0.4), control2: art.point(width, 14))
			path.addLine(to: art.point(width, wall - 46))
			path.addCurve(to: art.point(middle + 42, wall), control1: art.point(width, wall - 14), control2: art.point(middle + 62, wall - 1.6))
			path.addLine(to: art.point(middle - 42, wall))
			path.addCurve(to: art.point(0, wall - 46), control1: art.point(middle - 62, wall - 1.6), control2: art.point(0, wall - 14))
			path.addLine(to: art.point(0, 44))
			path.addCurve(to: art.point(middle - flat, 0), control1: art.point(0, 14), control2: art.point(middle - flat - 21, 0.4))
			path.closeSubpath()
		})
		art.dark(art.rounded(middle - flat * 0.9, 0, flat * 1.8, max(2, 1.6 / scale), radius: 0.8), fill: 0.3)
		return art
	}

	// MARK: Apple Vision Pro

	static func visionFront(_ device: Device, width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		func at(_ x: Double, _ y: Double) -> (Double, Double) { (x * width, y * height) }
		func both(_ half: [(Double, Double)]) -> [(Double, Double)] {
			// `half` runs down the right side from the top middle to the nose.
			(half + half.reversed().dropFirst().dropLast().map { (1 - $0.0, $0.1) }).map { at($0.0, $0.1) }
		}
		// The audio straps, seen end on.
		for x in [0.0, 0.93] { art.body(art.rounded(x * width, height * 0.31, width * 0.07, height * 0.34, radius: 4), fill: 0.12) }
		for part in device.parts(on: .front) where part.kind == .crown || part.kind == .top {
			guard let centre = part.centre, let across = part.width, let down = part.height else { continue }
			// They follow the curve of the frame's top edge.
			let shape = art.rounded(centre.x - across / 2, centre.y - down / 2 - 0.6, across, down, radius: part.kind == .crown ? 2 : down / 2)
			art.body(art.turned(shape, about: centre, degrees: centre.x < width / 2 ? -24 : 24), fill: 0.22)
		}
		// Aluminium frame, then the glass inset in it.
		art.body(art.curve(both([(0.5, 0), (0.64, 0.012), (0.775, 0.06), (0.885, 0.165), (0.95, 0.33), (0.962, 0.52), (0.935, 0.72), (0.87, 0.88), (0.775, 0.972), (0.685, 0.985), (0.612, 0.93), (0.555, 0.845), (0.5, 0.812)])))
		art.detail(art.curve(both([(0.5, 0.05), (0.635, 0.062), (0.76, 0.108), (0.86, 0.205), (0.918, 0.35), (0.928, 0.52), (0.903, 0.695), (0.845, 0.83), (0.768, 0.905), (0.7, 0.915), (0.636, 0.866), (0.575, 0.782), (0.5, 0.745)])), fill: 0.09, stroke: 0.3)
		return art
	}

	/// From the side, facing left: glass, frame, light seal, audio strap and the band around the back.
	static func visionSide(width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		func at(_ x: Double, _ y: Double) -> (Double, Double) { (x * width, y * height) }
		// The knitted band, widest at the back of the head.
		art.body(art.curve([(0.6, 0.33), (0.7, 0.27), (0.84, 0.17), (0.95, 0.12), (0.985, 0.2), (1, 0.45), (0.985, 0.7), (0.95, 0.79), (0.84, 0.72), (0.7, 0.62), (0.6, 0.57)].map { at($0.0, $0.1) }), fill: 0.1)
		for step in 0 ..< 7 {
			let x = 0.75 + Double(step) * 0.034
			let top = 0.265 - Double(step) * 0.018, bottom = 0.63 + Double(step) * 0.0175
			art.detail(art.curve([(x, top), (x + 0.012, (top + bottom) / 2), (x, bottom)].map { at($0.0, $0.1) }, closed: false), stroke: 0.2)
		}
		// The light seal behind the frame.
		art.body(art.curve([(0.12, 0.03), (0.24, 0), (0.32, 0.1), (0.375, 0.27), (0.385, 0.5), (0.375, 0.72), (0.32, 0.93), (0.24, 1), (0.12, 0.95)].map { at($0.0, $0.1) }), fill: 0.12)
		// The audio strap and its speaker pod.
		art.body(art.rounded(width * 0.17, height * 0.33, width * 0.46, height * 0.23, radius: height * 0.115))
		art.body(art.rounded(width * 0.33, height * 0.355, width * 0.185, height * 0.3, radius: height * 0.13))
		// The frame and the curved glass in front.
		art.body(art.curve([(0.06, 0.04), (0.15, 0.06), (0.19, 0.2), (0.205, 0.45), (0.19, 0.76), (0.15, 0.93), (0.08, 0.96), (0.04, 0.8), (0.03, 0.3)].map { at($0.0, $0.1) }), fill: 0.12)
		art.body(art.curve([(0.1, 0.05), (0.145, 0.17), (0.162, 0.45), (0.148, 0.76), (0.1, 0.93), (0.045, 0.9), (0.012, 0.7), (0, 0.45), (0.01, 0.2), (0.045, 0.07)].map { at($0.0, $0.1) }))
		return art
	}
}
