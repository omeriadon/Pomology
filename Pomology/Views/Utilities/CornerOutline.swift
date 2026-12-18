import SwiftUI

/// A rectangle whose four corners follow a profile from Apple's drawing, or are rounded to a radius when there isn't one.
///
/// The profile is one corner's points, in the shape's own units, measured from its left and top edges and running from the left edge to the top edge. The other three corners mirror it. The points are joined with a smooth curve that passes through every one, and leaves the left edge and arrives at the top edge along them.
struct CornerOutline: Shape {
	var profile: [CGPoint]?
	var radius: Double

	func path(in rect: CGRect) -> Path {
		guard let profile, profile.count >= 2 else {
			return RoundedRectangle(cornerRadius: min(radius, min(rect.width, rect.height) / 2), style: .continuous).path(in: rect)
		}
		var corner = profile
		// Where the curve stops short of an edge, carry on along the edge to it.
		if let first = corner.first, first.x > 0 { corner.insert(CGPoint(x: 0, y: first.y), at: 0) }
		if let last = corner.last, last.y > 0 { corner.append(CGPoint(x: last.x, y: 0)) }
		let width = rect.width, height = rect.height
		func place(_ point: CGPoint, flipX: Bool, flipY: Bool) -> CGPoint {
			CGPoint(x: rect.minX + (flipX ? width - point.x : point.x), y: rect.minY + (flipY ? height - point.y : point.y))
		}
		// Clockwise from the top left corner's start on the left edge.
		let corners: [(points: [CGPoint], flipX: Bool, flipY: Bool)] = [
			(corner, false, false),
			(corner.reversed(), true, false),
			(corner, true, true),
			(corner.reversed(), false, true),
		]
		var path = Path()
		for (index, item) in corners.enumerated() {
			let placed = item.points.map { place($0, flipX: item.flipX, flipY: item.flipY) }
			if index == 0 { path.move(to: placed[0]) } else { path.addLine(to: placed[0]) }
			addCurve(through: placed, to: &path)
		}
		path.closeSubpath()
		return path
	}

	/// Adds a smooth curve through the points, with a tangent at each found from its neighbours and a tangent along the edge at each end.
	private func addCurve(through points: [CGPoint], to path: inout Path) {
		func unit(_ from: CGPoint, _ to: CGPoint) -> CGVector {
			let dx = to.x - from.x, dy = to.y - from.y
			let length = (dx * dx + dy * dy).squareRoot()
			return length == 0 ? CGVector(dx: 0, dy: 0) : CGVector(dx: dx / length, dy: dy / length)
		}
		let tangents = points.indices.map { index -> CGVector in
			if index == 0 { return unit(points[0], points[1]) }
			if index == points.count - 1 { return unit(points[index - 1], points[index]) }
			return unit(points[index - 1], points[index + 1])
		}
		for index in 0 ..< points.count - 1 {
			let start = points[index], end = points[index + 1]
			let length = ((end.x - start.x) * (end.x - start.x) + (end.y - start.y) * (end.y - start.y)).squareRoot()
			if length == 0 { continue }
			let first = CGPoint(x: start.x + tangents[index].dx * length / 3, y: start.y + tangents[index].dy * length / 3)
			let second = CGPoint(x: end.x - tangents[index + 1].dx * length / 3, y: end.y - tangents[index + 1].dy * length / 3)
			path.addCurve(to: end, control1: first, control2: second)
		}
	}
}
