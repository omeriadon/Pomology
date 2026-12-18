import CryptoKit
import Foundation

/// Where the catalogue's data and photos are published, and the shapes of the files there.
/// `Tools/publish_remote.py` writes them on every push to `main`. It reads `schema` from this file.
nonisolated enum RemoteCatalogue {
	/// The data this build understands. Bump it, here only, when a data change would make older builds misread files,
	/// such as a new case in an enum. Older builds then keep the data they have and ask to be updated.
	static let schema = 1
	/// The manifest's own layout. Older builds ignore a manifest newer than this.
	static let format = 1

	private static let repository = "omeriadon/Pomology"
	private static let raw = URL(string: "https://raw.githubusercontent.com")!

	/// The manifest, on the branch CI rewrites. Raw GitHub caches it for five minutes, which is fresh enough.
	static let manifestURL = raw.appending(path: "\(repository)/data/manifest.json")

	/// A file the publish step made, such as an index or a pack. Each is named after its own hash, so it never changes.
	static func publishedURL(_ path: String) -> URL {
		raw.appending(path: "\(repository)/data/\(path)")
	}

	/// A file from the repo at the commit the manifest names, so it can't change under the app.
	static func sourceURL(_ path: String, commit: String) -> URL {
		raw.appending(path: "\(repository)/\(commit)/\(path)")
	}

	/// The small copy of a large photo.
	static func thumbURL(_ hash: String) -> URL {
		publishedURL("thumbs/\(hash).heic")
	}

	/// The hash git gives a file. CI lists every file this way, so the app can tell what it already has without asking.
	static func blobHash(_ data: Data) -> String {
		var hasher = Insecure.SHA1()
		hasher.update(data: Data("blob \(data.count)\0".utf8))
		hasher.update(data: data)
		return hasher.finalize().map { String(format: "%02x", $0) }.joined()
	}

	static func sha256(_ data: Data) -> String {
		SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
	}

	/// The tiny file the app checks first.
	struct Manifest: Codable, Equatable, Sendable {
		struct DataFiles: Codable, Equatable, Sendable {
			let index: String
			let files: Int
			let bytes: Int
			let pack: String
			let packBytes: Int
		}

		struct Images: Codable, Equatable, Sendable {
			let index: String
			let count: Int
			let bytes: Int
		}

		let format: Int
		let schema: Int
		let commit: String
		let generated: String
		let data: DataFiles
		let images: Images

		var generatedDate: Date? {
			try? Date(generated, strategy: .iso8601)
		}
	}

	/// One file of the catalogue's data.
	struct DataFile: Codable, Hashable, Sendable {
		let path: String
		let hash: String
		let size: Int

		var name: String { (path as NSString).lastPathComponent }
	}

	struct DataIndex: Codable, Sendable {
		let commit: String
		let files: [DataFile]
	}

	/// One photo, and its dark version where it has one.
	struct ImageFile: Codable, Hashable, Sendable {
		let path: String
		let hash: String
		let size: Int
		/// The hash of its small copy, when it's large enough to have one.
		let thumb: String?

		var pathExtension: String { (path as NSString).pathExtension.lowercased() }
	}

	struct ImageEntry: Codable, Hashable, Sendable {
		let asset: String
		let path: String
		let hash: String
		let size: Int
		let thumb: String?
		let dark: ImageFile?

		var light: ImageFile {
			ImageFile(path: path, hash: hash, size: size, thumb: thumb)
		}
	}

	struct ImageIndex: Codable, Sendable {
		let commit: String
		let images: [ImageEntry]
	}

	/// Every data file in one download. It's a line of JSON naming each file, then their bytes back to back, deflated.
	struct Pack {
		private struct Header: Decodable {
			struct Entry: Decodable {
				let path: String
				let hash: String
				let offset: Int
				let length: Int
			}

			let files: [Entry]
		}

		/// The files, by blob hash.
		let files: [String: (name: String, data: Data)]

		init(compressed: Data) throws {
			let payload = try (compressed as NSData).decompressed(using: .zlib) as Data
			guard let newline = payload.firstIndex(of: UInt8(ascii: "\n")) else {
				throw RemoteError.damaged
			}
			let header = try JSONDecoder().decode(Header.self, from: payload[payload.startIndex ..< newline])
			let body = payload.index(after: newline)
			var files: [String: (name: String, data: Data)] = [:]
			for entry in header.files {
				let start = body + entry.offset
				let end = start + entry.length
				guard end <= payload.endIndex else {
					throw RemoteError.damaged
				}
				files[entry.hash] = ((entry.path as NSString).lastPathComponent, Data(payload[start ..< end]))
			}
			self.files = files
		}
	}

	enum RemoteError: LocalizedError {
		case damaged
		case server(Int)
		case newerSchema
		case unreadable([String])

		var errorDescription: String? {
			switch self {
				case .damaged:
					"A download arrived damaged."
				case let .server(code):
					"GitHub answered with error \(code)."
				case .newerSchema:
					"Newer data needs a newer version of Pomology."
				case let .unreadable(files):
					"This version of Pomology can't read \(files.count == 1 ? "one new file" : "\(files.count) new files")."
			}
		}
	}
}
