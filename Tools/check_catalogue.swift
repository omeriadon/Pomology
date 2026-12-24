// Reads the catalogue's JSON files with the app's own reading code, so a file the app
// can't read stops the build instead of the app at launch.
// Run from the repo root with: Tools/check_catalogue.sh
import Foundation

@main
struct CheckCatalogue {
	static func main() {
		let here = URL(filePath: #filePath).standardizedFileURL
		let root = here.deletingLastPathComponent().deletingLastPathComponent().resolvingSymlinksInPath()
		let folder = root.appending(path: "Assets/Data")
		guard let walk = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil) else {
			fail("Can't read \(folder.path)")
		}
		let files = walk.compactMap { $0 as? URL }
			.filter { $0.pathExtension == "json" }
			.sorted { $0.path < $1.path }
		guard !files.isEmpty else { fail("There are no JSON files in \(folder.path)") }

		let contents = CatalogueContents(files: files)
		var errors: [String] = []

		for problem in contents.unreadable {
			errors.append(describe(problem.error, in: relative(problem.file, to: root)))
		}
		for file in contents.unknown where relative(file, to: root).hasPrefix("Assets/Data/") {
			let path = relative(file, to: root)
			errors.append("\(path): the app can't tell what this file is, so it would skip it. Give it a kind of properties, device, part, system, event, confirmedEvent, upcomingEvent, betaTimeline, glossary, wordOfTheDay, wallpaperCollection, environmentCollection, leadership, service or repairPrices")
		}
		errors += duplicates(in: contents.devices, id: \.id, name: \.name)
		errors += duplicates(in: contents.parts.values.sorted { $0.id < $1.id }, id: \.id, name: \.name)
		errors += duplicates(in: contents.systems, id: \.id, name: \.title)
		errors += duplicates(in: contents.events, id: \.id, name: \.title)
		errors += duplicates(in: contents.confirmedEvents, id: \.id, name: \.title)
		errors += duplicates(in: contents.upcomingEvents, id: \.id, name: \.title)
		errors += duplicates(in: contents.betaTimelines, id: \.id, name: \.title)
		errors += duplicates(in: contents.glossary, id: \.id, name: \.letter)
		errors += duplicates(in: contents.leadership.flatMap(\.leaders), id: \.id, name: \.name)
		errors += duplicates(in: contents.environments, id: \.id, name: \.name)
		errors += duplicates(in: contents.services, id: \.id, name: \.name)
		errors += duplicates(in: contents.repairs.flatMap(\.items), id: \.id, name: \.id)
		var seenTerms: [String: String] = [:]
		for page in contents.glossary {
			for term in page.terms {
				let key = term.term.lowercased()
				if let first = seenTerms[key] { errors.append("Glossary term \"\(term.term)\" is on both \(first) and \(page.id)") } else { seenTerms[key] = page.id }
			}
		}
		if contents.list.properties.isEmpty, contents.unreadable.isEmpty {
			errors.append("No properties. The app would show no specs at all")
		}

		guard errors.isEmpty else {
			for error in errors { report(error) }
			print("\(files.count) files checked, \(errors.count) error\(errors.count == 1 ? "" : "s")")
			exit(1)
		}

		let newest = LifecycleStatus.newestOS(in: contents.systems)
		var statuses: [LifecycleStatus: Int] = [:]
		for device in contents.devices { statuses[LifecycleStatus.of(device, newestOS: newest), default: 0] += 1 }
		print("Lifecycle: " + LifecycleStatus.allCases.map { "\($0.title) \(statuses[$0] ?? 0)" }.joined(separator: ", "))
		print("\(files.count) files checked, 0 errors")
		print("Every file decodes with the app's own code: \(contents.devices.count) devices, \(contents.parts.count) parts, \(contents.systems.count) systems, \(contents.services.count) services, \(contents.environments.count) environments, \(contents.events.count) events, \(contents.confirmedEvents.count) confirmed events, \(contents.upcomingEvents.count) predictions, \(contents.betaTimelines.count) beta timelines, \(contents.glossary.reduce(0) { $0 + $1.terms.count }) glossary terms, \(contents.leadership.reduce(0) { $0 + $1.leaders.count }) leaders, \(contents.list.properties.count) properties")
	}
}

/// The app keeps one entry per id, so two entries with one id would trap it.
private func duplicates<T>(in records: [T], id: (T) -> String, name: (T) -> String) -> [String] {
	var seen: [String: String] = [:]
	var errors: [String] = []
	for record in records {
		let identifier = id(record)
		if let first = seen[identifier] {
			errors.append("\"\(identifier)\" is the id of both \(first) and \(name(record))")
		} else {
			seen[identifier] = name(record)
		}
	}
	return errors
}

/// A short version of a decoding error, with the position in the file that the app reports.
private func describe(_ error: any Error, in path: String) -> String {
	let at: ([any CodingKey]) -> String = { codingPath in
		let text = codingPathText(codingPath)
		return text.isEmpty ? path : "\(path): \(text)"
	}
	switch error {
		case let DecodingError.dataCorrupted(context):
			return "\(at(context.codingPath)): \(context.debugDescription)"
		case let DecodingError.keyNotFound(key, context):
			return "\(at(context.codingPath)): no \"\(key.stringValue)\""
		case let DecodingError.typeMismatch(_, context):
			return "\(at(context.codingPath)): \(context.debugDescription)"
		case let DecodingError.valueNotFound(_, context):
			return "\(at(context.codingPath)): \(context.debugDescription)"
		default:
			return "\(path): \(error.localizedDescription)"
	}
}

private func codingPathText(_ path: [any CodingKey]) -> String {
	var text = ""
	for key in path {
		if let index = key.intValue {
			text += "[\(index)]"
		} else if text.isEmpty {
			text += key.stringValue
		} else {
			text += ".\(key.stringValue)"
		}
	}
	return text
}

/// The path as it reads in the repo, even when the checkout goes through a symlink.
private func relative(_ file: URL, to root: URL) -> String {
	let path = file.resolvingSymlinksInPath().path
	let prefix = root.path + "/"
	return path.hasPrefix(prefix) ? String(path.dropFirst(prefix.count)) : path
}

private func report(_ message: String) {
	FileHandle.standardError.write(Data("ERROR  \(message)\n".utf8))
}

private func fail(_ message: String) -> Never {
	report(message)
	exit(1)
}
