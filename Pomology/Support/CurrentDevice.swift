import Darwin
import Foundation
import SwiftData
#if os(iOS)
	import UIKit
#endif

/// Identifies the device running the app so the Devices tab icon and "Devices I Own" reflect it.
nonisolated enum CurrentDevice {
	static let identifier: String? = {
		#if os(macOS)
			var size = 0
			guard sysctlbyname("hw.model", nil, &size, nil, 0) == 0, size > 0 else { return nil }
			var buffer = [CChar](repeating: 0, count: size)
			guard sysctlbyname("hw.model", &buffer, &size, nil, 0) == 0 else { return nil }
			let value = String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
			return value.isEmpty ? nil : value
		#else
			var info = utsname()
			uname(&info)
			let machine = withUnsafeBytes(of: &info.machine) { raw in
				let bytes = raw.prefix { $0 != 0 }
				return String(decoding: bytes, as: UTF8.self)
			}
			if ["i386", "x86_64", "arm64"].contains(machine) {
				return ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"]
			}
			return machine.isEmpty ? nil : machine
		#endif
	}()

	static func device(in catalogue: Catalogue) -> Device? {
		guard let identifier else { return nil }
		if let exact = catalogue.devices.first(where: { device in
			device.specs["modelIdentifier"]?.value.strings.contains {
				$0.caseInsensitiveCompare(identifier) == .orderedSame
			} == true
		}) {
			return exact
		}
		let escaped = NSRegularExpression.escapedPattern(for: identifier)
		let pattern = "(?<![A-Za-z0-9,])\(escaped)(?![A-Za-z0-9,])"
		guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return nil }
		let matches = catalogue.devices.filter { device in
			guard let spec = device.specs["modelIdentifier"] else { return false }
			let texts = [spec.note].compactMap(\.self) + (spec.evidence?.map(\.quote) ?? [])
			return texts.contains { text in
				let range = NSRange(text.startIndex ..< text.endIndex, in: text)
				return regex.firstMatch(in: text, range: range) != nil
			}
		}
		return matches.count == 1 ? matches[0] : nil
	}

	@MainActor static func symbol(in catalogue: Catalogue) -> String {
		if let matched = device(in: catalogue) {
			return matched.artSymbol
		}
		if let identifier {
			if let symbol = symbol(for: identifier) {
				return symbol
			}
		}
		#if os(macOS)
			return "macbook.gen2"
		#else
			return UIDevice.current.userInterfaceIdiom == .pad ? "ipad.gen2" : "iphone.gen3"
		#endif
	}

	@MainActor static func ensureOwned(in catalogue: Catalogue, context: ModelContext) {
		guard let device = device(in: catalogue) else { return }
		let id = device.id
		let descriptor = FetchDescriptor<SavedDevice>(predicate: #Predicate { $0.deviceID == id })
		let existing = (try? context.fetch(descriptor)) ?? []
		if existing.isEmpty {
			let record = SavedDevice(deviceID: id)
			record.isOwned = true
			context.insert(record)
		} else if !existing.contains(where: \.isOwned) {
			for record in existing {
				record.isOwned = true
			}
		}
	}

	private static func symbol(for identifier: String) -> String? {
		if let (major, _) = modelNumbers(prefix: "iPhone", from: identifier) {
			if ["iPhone14,6", "iPhone12,8"].contains(identifier) || (major <= 10 && !["iPhone10,3", "iPhone10,6"].contains(identifier)) {
				return "iphone.gen1"
			}
			if ["iPhone10,3", "iPhone10,6", "iPhone14,2", "iPhone14,3", "iPhone14,4", "iPhone14,5", "iPhone14,7", "iPhone14,8", "iPhone17,5", "iPhone18,5"].contains(identifier) || (11 ... 13).contains(major) {
				return "iphone.gen2"
			}
			if (15 ... 18).contains(major) || major >= 19 {
				return "iphone.gen3"
			}
		}
		if let (major, _) = modelNumbers(prefix: "iPad", from: identifier) {
			if major <= 7 || ["iPad11,1", "iPad11,2", "iPad11,3", "iPad11,4", "iPad11,6", "iPad11,7"].contains(identifier) || major == 12 {
				return "ipad.gen1"
			}
			if major == 8 || major >= 13 {
				return "ipad.gen2"
			}
		}
		if ["Mac16,10", "Mac16,11", "Mac18,5"].contains(identifier) {
			return "macmini.gen3"
		}
		if ["Mac14,3", "Mac14,12"].contains(identifier) || identifier.hasPrefix("Macmini") {
			return "macmini.gen2"
		}
		if ["Mac13,1", "Mac13,2", "Mac14,13", "Mac14,14", "Mac15,14", "Mac16,9", "Mac17,14"].contains(identifier) {
			return "macstudio"
		}
		if ["Mac15,4", "Mac15,5", "Mac16,2", "Mac16,3", "Mac18,4"].contains(identifier) || identifier.hasPrefix("iMac") {
			return "desktopcomputer"
		}
		if ["Mac14,8", "MacPro7,1"].contains(identifier) {
			return "macpro.gen3"
		}
		if identifier == "MacPro6,1" {
			return "macpro.gen2"
		}
		if identifier.hasPrefix("MacPro") {
			return "macpro.gen1"
		}
		if ["Mac14,7", "MacBookAir10,1", "MacBookPro17,1"].contains(identifier)
			|| ((identifier.hasPrefix("MacBookAir") || identifier.hasPrefix("MacBookPro") || identifier.hasPrefix("MacBook")) && !identifier.hasPrefix("MacBookPro18,"))
		{
			return "macbook.gen1"
		}
		if identifier.hasPrefix("MacBookPro18,") || identifier.hasPrefix("Mac") {
			return "macbook.gen2"
		}
		return nil
	}

	private static func modelNumbers(prefix: String, from identifier: String) -> (Int, Int)? {
		guard identifier.hasPrefix(prefix) else { return nil }
		let parts = identifier.dropFirst(prefix.count).split(separator: ",", maxSplits: 1)
		guard parts.count == 2, let major = Int(parts[0]), let minor = Int(parts[1]) else { return nil }
		return (major, minor)
	}
}
