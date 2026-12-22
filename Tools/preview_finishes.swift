// Draws finishes with the app's shader, compiled as it runs. See preview_finishes.sh.
import AppKit
import Metal

private struct Sample: Decodable {
	let device: String
	let finish: String
	let appearance: FinishAppearance
}

private struct Record: Decodable {
	struct Finish: Decodable {
		let id: String
		let name: String
		let appearance: FinishAppearance?
	}

	struct Photo: Decodable {
		let finish: String?
		let asset: String?
	}

	let id: String
	let name: String
	let finishes: [Finish]?
	let images: [Photo]?
}

private struct Row {
	let title: String
	let name: String
	let photo: NSImage?
	let appearance: FinishAppearance
}

/// Runs `finishSurface` over a grid of pixels, standing in for SwiftUI.
private final class Renderer {
	private let device = MTLCreateSystemDefaultDevice()!
	private let queue: any MTLCommandQueue
	private let pipeline: any MTLComputePipelineState

	init() throws {
		let shader = try String(contentsOfFile: "Pomology/Views/Shared/FinishSurface.metal", encoding: .utf8)
			.replacing("[[stitchable]]", with: "") // Only SwiftUI can call it with the marker on.
		let kernel = """
		kernel void preview(device float4 *out [[buffer(0)]], device const float *values [[buffer(1)]],
			constant float4 &info [[buffer(2)]], uint2 at [[thread_position_in_grid]]) {
			float2 p = (float2(at) + 0.5) / info.z, middle = info.xy / 2;
			float radius = min(middle.x, middle.y);
			float inside = radius - length(p - clamp(p, float2(radius), info.xy - radius));
			out[at.y * uint(info.w) + at.x] = float4(finishSurface(p, half4(saturate(inside * info.z + 0.5)), info.xy, values, 35));
		}
		"""
		queue = device.makeCommandQueue()!
		let library = try device.makeLibrary(source: shader + kernel, options: nil)
		pipeline = try device.makeComputePipelineState(function: library.makeFunction(name: "preview")!)
	}

	func image(_ appearance: FinishAppearance, size: CGSize, scale: CGFloat) -> CGImage {
		let width = Int(size.width * scale), height = Int(size.height * scale)
		let output = device.makeBuffer(length: width * height * 16)!
		let values = appearance.shaderValues
		var info = SIMD4<Float>(Float(size.width), Float(size.height), Float(scale), Float(width))
		let commands = queue.makeCommandBuffer()!
		let encoder = commands.makeComputeCommandEncoder()!
		encoder.setComputePipelineState(pipeline)
		encoder.setBuffer(output, offset: 0, index: 0)
		encoder.setBytes(values, length: values.count * 4, index: 1)
		encoder.setBytes(&info, length: 16, index: 2)
		encoder.dispatchThreads(MTLSize(width: width, height: height, depth: 1), threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1))
		encoder.endEncoding()
		commands.commit()
		commands.waitUntilCompleted()
		let floats = output.contents().bindMemory(to: Float.self, capacity: width * height * 4)
		let bytes = Data((0 ..< width * height * 4).map { UInt8(max(0, min(1, floats[$0])) * 255) })
		return CGImage(
			width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
			space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
			provider: CGDataProvider(data: bytes as CFData)!, decode: nil, shouldInterpolate: true, intent: .defaultIntent
		)!
	}
}

@main
private struct PreviewFinishes {
	static func main() throws {
		let arguments = Array(CommandLine.arguments.dropFirst())
		guard arguments.count > 1 else {
			print("Usage: Tools/preview_finishes.sh out.png <device or sample JSON>...")
			exit(2)
		}
		let rows = try arguments.dropFirst().flatMap(rows(in:))
		guard !rows.isEmpty else {
			print("None of those finishes has an appearance yet.")
			exit(1)
		}
		try draw(rows).write(to: URL(filePath: arguments[0]))
		print("Drew \(rows.count) finishes in \(arguments[0])")
	}

	private static func rows(in path: String) throws -> [Row] {
		let data = try Data(contentsOf: URL(filePath: path))
		if let samples = try? JSONDecoder().decode([Sample].self, from: data) {
			let records = try allRecords()
			return samples.map { sample in
				let record = records[sample.device]
				let finish = record?.finishes?.first { $0.id == sample.finish }
				if finish == nil { print("There's no \(sample.finish) finish on \(sample.device)") }
				return row(record, name: finish?.name ?? sample.finish, appearance: sample.appearance)
			}
		}
		let record = try JSONDecoder().decode(Record.self, from: data)
		return (record.finishes ?? []).compactMap { finish in
			finish.appearance.map { row(record, name: finish.name, appearance: $0) }
		}
	}

	private static func allRecords() throws -> [String: Record] {
		let walk = FileManager.default.enumerator(at: URL(filePath: "Assets/Data/Devices"), includingPropertiesForKeys: nil)
		let files = (walk?.compactMap { $0 as? URL } ?? []).filter { $0.pathExtension == "json" }
		let records = files.compactMap { try? JSONDecoder().decode(Record.self, from: Data(contentsOf: $0)) }
		return Dictionary(records.map { ($0.id, $0) }) { first, _ in first }
	}

	private static func row(_ record: Record?, name: String, appearance: FinishAppearance) -> Row {
		let asset = record?.images?.first { $0.finish == name }?.asset
		let photo = asset.flatMap { asset in
			["heic", "png"].lazy.compactMap { NSImage(contentsOfFile: "Assets/Photos/\(asset).\($0)") }.first
		}
		return Row(title: record?.name ?? "?", name: name, photo: photo, appearance: appearance)
	}

	/// Each finish: its photo, then the capsule on white and on black, and close up.
	private static func draw(_ rows: [Row]) throws -> Data {
		let renderer = try Renderer()
		let columns = rows.count > 8 ? 2 : 1
		let cell = CGSize(width: 760, height: 132)
		let lines = (rows.count + columns - 1) / columns
		let size = CGSize(width: cell.width * CGFloat(columns), height: cell.height * CGFloat(lines))
		let bitmap = NSBitmapImageRep(
			bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8,
			samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
		)!.retagging(with: .sRGB)!
		bitmap.size = size
		NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
		NSColor.white.setFill()
		NSRect(origin: .zero, size: size).fill()
		for (index, row) in rows.enumerated() {
			let x = CGFloat(index % columns) * cell.width
			let y = size.height - CGFloat(index / columns + 1) * cell.height
			NSColor.black.setFill()
			NSRect(x: x + 330, y: y, width: 190, height: cell.height).fill()
			if let photo = row.photo {
				let scale = min(110 / photo.size.width, 110 / photo.size.height)
				let fitted = CGSize(width: photo.size.width * scale, height: photo.size.height * scale)
				photo.draw(in: NSRect(x: x + 65 - fitted.width / 2, y: y + 66 - fitted.height / 2, width: fitted.width, height: fitted.height))
			}
			text(row.title, size: 10, colour: .darkGray, centre: CGPoint(x: x + 225, y: y + 112), width: 200)
			capsule(row, renderer, in: NSRect(x: x + 150, y: y + 46, width: 150, height: 38))
			capsule(row, renderer, in: NSRect(x: x + 350, y: y + 46, width: 150, height: 38))
			let close = CGRect(x: x + 540, y: y + 26, width: 200, height: 80)
			NSGraphicsContext.current?.cgContext.draw(renderer.image(row.appearance, size: CGSize(width: 100, height: 40), scale: 4), in: close)
		}
		return bitmap.representation(using: .png, properties: [:])!
	}

	private static func capsule(_ row: Row, _ renderer: Renderer, in rect: NSRect) {
		NSGraphicsContext.current?.cgContext.draw(renderer.image(row.appearance, size: rect.size, scale: 2), in: rect)
		text(row.name, size: 13, colour: row.appearance.prefersLightText ? .white : .black, centre: CGPoint(x: rect.midX, y: rect.midY), width: rect.width)
	}

	private static func text(_ string: String, size: CGFloat, colour: NSColor, centre: CGPoint, width: CGFloat) {
		let text = NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: size, weight: .medium), .foregroundColor: colour])
		let bounds = text.size()
		text.draw(at: CGPoint(x: centre.x - min(bounds.width, width) / 2, y: centre.y - bounds.height / 2))
	}
}
