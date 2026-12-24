import SwiftUI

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
