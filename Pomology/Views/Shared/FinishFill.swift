import SwiftUI

/// A capsule made of a finish's own material. A square frame makes it a disc.
struct FinishFill: View {
	let appearance: FinishAppearance

	var body: some View {
		let values = appearance.shaderValues
		Capsule()
			.fill(.white)
			.visualEffect { content, proxy in
				content.colorEffect(ShaderLibrary.finishSurface(.float2(proxy.size), .floatArray(values)))
			}
	}
}
