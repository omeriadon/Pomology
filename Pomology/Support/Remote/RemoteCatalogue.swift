import CryptoKit
import Foundation

/// Where the catalogue's data and photos are published, and the shapes of the files there.
/// `.github/workflows/publish-data.yml` uploads them to Cloudflare R2 whenever `Assets` changes on `main`,
/// using `Tools/publish_remote.py`, which reads `schema` from this file.
nonisolated enum RemoteCatalogue {
	/// The data this build understands. Bump it, here only, when a data change would make older builds misread files,
	/// such as a new case in an enum. Older builds then keep the data they have and ask to be updated.
	static let schema = 4
	/// The manifest's own layout. Older builds ignore a manifest newer than this.
	static let format = 2

	/// The R2 bucket's public address: its custom domain, or the r2.dev address Cloudflare gives it.
	/// It must match the repository variable `R2_PUBLIC_URL` the publish workflow reads.
	static let baseURL = URL(string: "https://pub-1286e87d0e564d2499ed67163d194f64.r2.dev")!

	/// The one file that changes. The bucket serves it with a short cache, so a check is never stale for long.
	static let manifestURL = baseURL.appending(path: "manifest.json")

	/// An index or a pack. Each is named after its own hash, so it never changes.
	static func publishedURL(_ path: String) -> URL {
		baseURL.appending(path: path)
	}

	/// One data file or full photo, by its git hash.
	static func objectURL(_ hash: String) -> URL {
		baseURL.appending(path: "objects/\(hash)")
	}

	/// The small copy of a large photo.
	static func thumbURL(_ hash: String) -> URL {
		baseURL.appending(path: "thumbs/\(hash).heic")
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

		struct Models: Codable, Equatable, Sendable {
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
		let models: Models?
		let collections: [Collection]

		var generatedDate: Date? {
			try? Date(generated, strategy: .iso8601)
		}
	}

	/// Something people can choose to download, such as iPhone or Mac Wallpapers.
	struct Collection: Codable, Equatable, Hashable, Identifiable, Sendable {
		struct Amount: Codable, Equatable, Hashable, Sendable {
			let files: Int
			let bytes: Int
		}

		struct Photos: Codable, Equatable, Hashable, Sendable {
			let count: Int
			let bytes: Int
		}

		struct Models: Codable, Equatable, Hashable, Sendable {
			let count: Int
			let bytes: Int
		}

		let id: String
		let title: String
		/// The heading it's listed under, such as Devices or Wallpapers.
		let group: String
		let symbol: String
		/// Everything else needs it, so it's always downloaded and never listed.
		let required: Bool
		let data: Amount
		let photos: Photos
		let models: Models?
	}

	/// One file of the catalogue's data.
	struct DataFile: Codable, Hashable, Sendable {
		let path: String
		let hash: String
		let size: Int
		let collection: String

		var name: String { (path as NSString).lastPathComponent }
	}

	struct DataIndex: Codable, Sendable {
		let commit: String
		let files: [DataFile]
	}

	/// One photo file.
	struct ImageFile: Codable, Hashable, Sendable {
		let hash: String
		let size: Int
		let ext: String
		/// The hash of its small copy, when it's large enough to have one.
		let thumb: String?

		var pathExtension: String { ext }
	}

	/// One photo, and its dark version where it has one.
	struct ImageEntry: Codable, Hashable, Sendable {
		let asset: String
		let collection: String
		let hash: String
		let size: Int
		let ext: String
		let thumb: String?
		let dark: ImageFile?

		var light: ImageFile {
			ImageFile(hash: hash, size: size, ext: ext, thumb: thumb)
		}

		/// Both versions, for downloading or measuring them together.
		var files: [ImageFile] {
			[light] + (dark.map { [$0] } ?? [])
		}
	}

	struct ImageIndex: Codable, Sendable {
		let commit: String
		let images: [ImageEntry]
	}

	/// One 3D model file.
	struct ModelEntry: Codable, Hashable, Sendable {
		let asset: String
		let collection: String
		let hash: String
		let size: Int
		let ext: String
	}

	struct ModelIndex: Codable, Sendable {
		let commit: String
		let models: [ModelEntry]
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
					"The catalogue server answered with error \(code)."
				case .newerSchema:
					"Newer data needs a newer version of Pomology."
				case let .unreadable(files):
					"This version of Pomology can't read \(files.count == 1 ? "one new file" : "\(files.count) new files")."
			}
		}
	}
}

nonisolated extension Cleared {
	/// How much a collection downloads. The sizes published with it count every photo and model, and hidden ones are never fetched.
	static func pictureBytes(_ collection: RemoteCatalogue.Collection) -> (photos: Int, models: Int) {
		(anyPhotos ? collection.photos.bytes : 0, anyModels ? collection.models?.bytes ?? 0 : 0)
	}
}
