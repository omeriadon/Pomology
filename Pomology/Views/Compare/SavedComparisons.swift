import SwiftUI

/// The sheets Compare can show. Each knows the button it zooms out of.
enum CompareSheet: Identifiable, Hashable {
	/// Names the comparison on screen, or renames it if it's already saved.
	case save
	/// Every saved comparison. `source` is the button that opened it.
	case saved(source: String)

	var id: String {
		switch self {
			case .save:
				"save"
			case let .saved(source):
				"saved.\(source)"
		}
	}

	var sourceID: String {
		switch self {
			case .save:
				CompareSheet.saveSourceID
			case let .saved(source):
				source
		}
	}

	static let saveSourceID = "compare.save"
	static let savedHeaderSourceID = "compare.saved.header"
	static let savedEmptySourceID = "compare.saved.empty"
}

extension View {
	/// The sheet grows out of the button that opened it. The Mac has no zoom transition, so it keeps its own.
	func compareSheetSource(_ id: String, in namespace: Namespace.ID) -> some View {
		matchedTransitionSource(id: id, in: namespace)
	}

	func compareSheetZoom(from id: String, in namespace: Namespace.ID) -> some View {
		#if os(iOS)
			navigationTransition(.zoom(sourceID: id, in: namespace))
		#else
			self
		#endif
	}
}
