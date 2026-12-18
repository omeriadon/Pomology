import Foundation
#if os(macOS)
	import AppKit
#else
	import UIKit
#endif

/// How big a millimetre is on the screen showing the app, so an outline can be drawn at its true size.
enum ScreenScale {
	enum Reading: Equatable {
		/// Points to the millimetre, and where that came from.
		case known(Double, source: String)
		case unknown(reason: String)
	}

	#if os(macOS)
		/// From the size the display reports to the Mac. A display that reports none, or one that doesn't fit its own shape, is left unknown.
		@MainActor static func reading(on screen: NSScreen?) -> Reading {
			guard let screen = screen ?? NSScreen.main,
			      let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
			else { return .unknown(reason: "This Mac didn't say which display the window is on.") }
			let id = CGDirectDisplayID(number.uint32Value)
			let millimetres = CGDisplayScreenSize(id)
			let points = screen.frame.size
			guard millimetres.width > 50, millimetres.height > 50, points.width > 0, points.height > 0 else {
				return .unknown(reason: "This display doesn't report its physical size.")
			}
			// Some displays report a made-up size. A real one has the same shape in millimetres as in pixels.
			let shape = (millimetres.width / millimetres.height) / (points.width / points.height)
			guard abs(shape - 1) < 0.05 else {
				return .unknown(reason: "This display reports a physical size that doesn't match its shape.")
			}
			return .known(points.width / millimetres.width, source: "the display's reported size, \(Int(millimetres.width.rounded())) × \(Int(millimetres.height.rounded())) mm")
		}
	#else
		/// From the catalogue's pixel density for this model, and how many of its pixels make a point. The model has to be in the
		/// catalogue and its screen has to be the size the catalogue gives.
		@MainActor static func reading(in catalogue: Catalogue) -> Reading {
			guard let device = catalogue.currentDevice else {
				return .unknown(reason: "This device isn't in the catalogue, so its pixel density isn't known.")
			}
			guard let density = device.screenNumber("pixelDensity") else {
				return .unknown(reason: "The catalogue doesn't have the pixel density of \(device.name).")
			}
			let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
			guard let screen = scenes.first?.screen else {
				return .unknown(reason: "The screen couldn't be read.")
			}
			let native = screen.nativeBounds.size
			let catalogued = device.screens.first?.specs["resolution"]?.value.numbers.sorted() ?? []
			let actual = [Double(native.width), Double(native.height)].sorted()
			guard catalogued.count == 2, zip(catalogued, actual).allSatisfy({ abs($0 - $1) / $0 < 0.01 }) else {
				return .unknown(reason: "This screen's pixels don't match the catalogue's for \(device.name).")
			}
			return .known(density / 25.4 / Double(screen.nativeScale), source: "\(device.name)'s \(density.trimmed()) pixels per inch")
		}
	#endif
}
