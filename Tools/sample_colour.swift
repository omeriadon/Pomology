// Reads colours off a product photo, for a finish's `appearance`.
// swift Tools/sample_colour.swift photo.heic view out.png          a copy to look at, with a grid in tenths
// swift Tools/sample_colour.swift photo.heic 0.4,0.3,0.1,0.05 ...  the colours in each area: x,y,width,height as fractions from the top left
import AppKit

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count > 1, let source = NSImage(contentsOfFile: arguments[0])?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
	print("Usage: swift Tools/sample_colour.swift photo (view out.png | x,y,width,height ...)")
	exit(2)
}

let viewing = arguments[1] == "view"
let scale = viewing ? min(1, 1400 / Double(max(source.width, source.height))) : 1
let width = Int(Double(source.width) * scale), height = Int(Double(source.height) * scale)
let context = CGContext(
	data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
	space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!
if viewing {
	context.setFillColor(CGColor(gray: 1, alpha: 1))
	context.fill(CGRect(x: 0, y: 0, width: width, height: height))
}

context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))

if viewing, arguments.count > 2 {
	context.setStrokeColor(CGColor(srgbRed: 1, green: 0, blue: 1, alpha: 0.35))
	for step in 1 ..< 10 {
		let x = Double(width * step) / 10, y = Double(height * step) / 10
		context.strokeLineSegments(between: [CGPoint(x: x, y: 0), CGPoint(x: x, y: Double(height)), CGPoint(x: 0, y: y), CGPoint(x: Double(width), y: y)])
	}
	let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
	try png.write(to: URL(filePath: arguments[2]))
	exit(0)
}

let pixels = context.data!.bindMemory(to: UInt8.self, capacity: width * height * 4)
for area in arguments.dropFirst() {
	let parts = area.split(separator: ",").compactMap { Double($0) }
	guard parts.count == 4 else {
		print("\(area): needs x,y,width,height")
		continue
	}
	let columns = max(0, Int(parts[0] * Double(width))) ..< min(width, max(Int(parts[0] * Double(width)) + 1, Int((parts[0] + parts[2]) * Double(width))))
	let rows = max(0, Int(parts[1] * Double(height))) ..< min(height, max(Int(parts[1] * Double(height)) + 1, Int((parts[1] + parts[3]) * Double(height))))
	var found: [(light: Double, red: Double, green: Double, blue: Double)] = []
	for y in rows {
		for x in columns {
			let at = (y * width + x) * 4
			// See-through pixels are background.
			guard pixels[at + 3] > 250 else { continue }
			let red = Double(pixels[at]), green = Double(pixels[at + 1]), blue = Double(pixels[at + 2])
			found.append((0.2126 * red + 0.7152 * green + 0.0722 * blue, red, green, blue))
		}
	}
	guard !found.isEmpty else {
		print("\(area): only background")
		continue
	}
	found.sort { $0.light < $1.light }
	// The average of the pixels around one point in the order from dark to light, which leaves out stray ones.
	func colour(at point: Double) -> String {
		let middle = Int(point * Double(found.count - 1)), spread = found.count / 20
		let near = found[max(0, middle - spread) ... min(found.count - 1, middle + spread)]
		let total = near.reduce((0.0, 0.0, 0.0)) { ($0.0 + $1.red, $0.1 + $1.green, $0.2 + $1.blue) }
		let count = Double(near.count)
		return String(format: "#%02X%02X%02X", Int((total.0 / count).rounded()), Int((total.1 / count).rounded()), Int((total.2 / count).rounded()))
	}
	print("\(area): shadow \(colour(at: 0.08))  middle \(colour(at: 0.5))  highlight \(colour(at: 0.92))")
}
