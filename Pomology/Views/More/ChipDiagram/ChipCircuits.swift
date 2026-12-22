import SwiftUI

/// The fine lines inside each block, in the manner of Apple's schematics. They're decoration.
nonisolated enum ChipCircuits {
	static func path(for pattern: ChipSchematic.Pattern, in frame: CGRect) -> Path {
		var pen = Pen(frame: frame.insetBy(dx: min(2, frame.width * 0.08), dy: min(2, frame.height * 0.08)))
		guard pen.frame.width > 6, pen.frame.height > 6 else { return pen.path }
		switch pattern {
			case .tallCore: tall(&pen)
			case .mediumCore: medium(&pen)
			case .wideCore: wide(&pen)
			case .gpu: gpu(&pen)
			case .neural: neural(&pen)
			case .media: media(&pen)
			case .display, .memoryController: ladder(&pen)
			case .thunderbolt, .usb: ports(&pen)
			case .enclave: enclave(&pen)
			case .imageSignal: imageSignal(&pen)
			case .storage: storage(&pen)
			case .motion: medium(&pen)
		}
		return pen.path
	}

	/// Draws in shares of a block, so every pattern fits any size.
	private struct Pen {
		var frame: CGRect
		var path = Path()

		func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
			CGPoint(x: frame.minX + x * frame.width, y: frame.minY + y * frame.height)
		}

		mutating func across(_ y: CGFloat, from: CGFloat = 0, to: CGFloat = 1) {
			path.move(to: point(from, y))
			path.addLine(to: point(to, y))
		}

		mutating func down(_ x: CGFloat, from: CGFloat = 0, to: CGFloat = 1) {
			path.move(to: point(x, from))
			path.addLine(to: point(x, to))
		}

		mutating func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
			path.addRect(CGRect(origin: point(x, y), size: CGSize(width: width * frame.width, height: height * frame.height)))
		}

		/// Short upright lines side by side.
		mutating func comb(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, spacing: CGFloat = 3) {
			let count = max(2, min(12, Int(width * frame.width / spacing)))
			for index in 0 ... count {
				down(x + width * CGFloat(index) / CGFloat(count), from: y, to: y + height)
			}
		}
	}

	private static func tall(_ pen: inout Pen) {
		pen.across(0.04)
		pen.across(0.11)
		pen.across(0.89)
		pen.across(0.95)
		pen.box(0.18, 0.11, 0.64, 0.78)
		pen.box(0.32, 0.3, 0.36, 0.4)
		pen.comb(0.32, 0.31, 0.36, 0.08)
		pen.comb(0.32, 0.61, 0.36, 0.08)
		for y in [0.44, 0.5, 0.56] as [CGFloat] {
			pen.across(y, from: 0.32, to: 0.68)
		}
	}

	private static func medium(_ pen: inout Pen) {
		pen.across(0.08)
		pen.across(0.92)
		pen.box(0.22, 0.2, 0.56, 0.6)
		pen.box(0.36, 0.34, 0.28, 0.32)
		for y in [0.35, 0.5, 0.65] as [CGFloat] {
			pen.across(y, to: 0.22)
			pen.across(y, from: 0.78)
		}
		pen.down(0.5, from: 0.08, to: 0.2)
		pen.down(0.5, from: 0.8, to: 0.92)
	}

	private static func wide(_ pen: inout Pen) {
		pen.down(0.07)
		pen.down(0.93)
		pen.box(0.4, 0.1, 0.2, 0.8)
		pen.box(0.45, 0.28, 0.1, 0.44)
		for y in [0.3, 0.5, 0.7] as [CGFloat] {
			pen.across(y, from: 0.13, to: 0.34)
			pen.across(y, from: 0.66, to: 0.87)
		}
		pen.across(0.5, from: 0.34, to: 0.4)
		pen.across(0.5, from: 0.6, to: 0.66)
	}

	private static func gpu(_ pen: inout Pen) {
		pen.across(0.06)
		pen.box(0.14, 0.13, 0.72, 0.38)
		pen.box(0.32, 0.18, 0.36, 0.28)
		pen.down(0.5, from: 0.51, to: 0.62)
		pen.box(0.22, 0.62, 0.56, 0.24)
		pen.across(0.94)
		for y in [0.22, 0.32, 0.42] as [CGFloat] {
			pen.across(y, to: 0.14)
			pen.across(y, from: 0.86)
		}
	}

	private static func neural(_ pen: inout Pen) {
		pen.comb(0.1, 0, 0.8, 0.22, spacing: 2.5)
		pen.comb(0.1, 0.78, 0.8, 0.22, spacing: 2.5)
		pen.box(0.2, 0.36, 0.6, 0.28)
		pen.down(0.5, from: 0.22, to: 0.36)
		pen.down(0.5, from: 0.64, to: 0.78)
	}

	private static func media(_ pen: inout Pen) {
		pen.across(0.1)
		pen.across(0.9)
		pen.box(0.14, 0.22, 0.72, 0.56)
		pen.box(0.3, 0.34, 0.4, 0.32)
		pen.comb(0.3, 0.22, 0.4, 0.12, spacing: 4)
		pen.comb(0.3, 0.66, 0.4, 0.12, spacing: 4)
		for y in [0.4, 0.5, 0.6] as [CGFloat] {
			pen.across(y, to: 0.3)
			pen.across(y, from: 0.7)
		}
	}

	private static func ladder(_ pen: inout Pen) {
		pen.down(0.3)
		pen.down(0.45)
		pen.down(0.55)
		pen.down(0.7)
		let count = max(2, min(12, Int(pen.frame.height / 5)))
		for index in 1 ..< count {
			let y = CGFloat(index) / CGFloat(count)
			pen.across(y, to: 0.3)
			pen.across(y, from: 0.7)
		}
	}

	private static func ports(_ pen: inout Pen) {
		for index in 0 ..< 4 {
			let x = 0.04 + CGFloat(index) * 0.245
			pen.box(x, 0.18, 0.18, 0.64)
			pen.comb(x + 0.04, 0, 0.1, 0.18, spacing: 2.5)
			pen.comb(x + 0.04, 0.82, 0.1, 0.18, spacing: 2.5)
		}
	}

	private static func enclave(_ pen: inout Pen) {
		pen.box(0.06, 0.08, 0.88, 0.84)
		pen.box(0.18, 0.22, 0.64, 0.56)
		pen.box(0.32, 0.36, 0.36, 0.28)
		pen.down(0.5, from: 0.08, to: 0.22)
		pen.down(0.5, from: 0.78, to: 0.92)
		pen.across(0.5, from: 0.06, to: 0.18)
		pen.across(0.5, from: 0.82, to: 0.94)
	}

	private static func imageSignal(_ pen: inout Pen) {
		for column in 0 ..< 4 {
			for row in 0 ..< 3 {
				pen.box(0.06 + CGFloat(column) * 0.23, 0.08 + CGFloat(row) * 0.3, 0.17, 0.22)
			}
		}
	}

	private static func storage(_ pen: inout Pen) {
		pen.comb(0.06, 0.08, 0.3, 0.84, spacing: 4)
		pen.comb(0.64, 0.08, 0.3, 0.84, spacing: 4)
		pen.box(0.42, 0.2, 0.16, 0.6)
	}
}
