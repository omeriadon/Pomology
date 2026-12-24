// Checks that every SF Symbol named in the catalogue exists on this Mac.
// Run from the repo root: swift Tools/check_symbols.swift
import AppKit

let data = URL(filePath: "Assets/Data")
let files = FileManager.default.enumerator(at: data, includingPropertiesForKeys: nil)!.compactMap { $0 as? URL }
var missing = 0
for file in files where file.pathExtension == "json" {
	let text = try String(contentsOf: file, encoding: .utf8)
	for match in text.matches(of: #/"symbol": "([^"]+)"/#) {
		let name = String(match.1)
		// Our own symbols live in the asset catalogue.
		// The withheld ones have a stand-in in BrandSymbol.swift.
		let isOurs = ["Special", "Withheld"].contains {
			FileManager.default.fileExists(atPath: "\($0)/Bundled.xcassets/Symbols/\(name).symbolset")
		}
		if !isOurs, NSImage(systemSymbolName: name, accessibilityDescription: nil) == nil {
			print("\(file.lastPathComponent): no symbol called \"\(name)\"")
			missing += 1
		}
	}
}

print(missing == 0 ? "All symbols exist" : "\(missing) missing")
exit(missing == 0 ? 0 : 1)
