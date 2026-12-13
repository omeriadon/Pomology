//
//  AboutView.swift
//  Pomology
//
//  Created by Adon Omeri on 13/12/2026.
//

import SwiftUI

struct AboutView: View {
	@Environment(\.catalogue) private var catalogue

	var body: some View {
		List {
			if let version {
				Section {
					LabeledContent("Version") {
						Text(version).monospaced()
					}
				}
			}

			Section {
				Text("Pomology isn't affiliated with Apple.")
				Text("Wikipedia excerpts are used under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).")
			}
		}
		.safeAreaBar(edge: .top) {
			VStack(alignment: .leading, spacing: 6) {
				Text("Pomology")
					.font(.largeTitle.bold().scaled(by: 1.4))
					.minimumScaleFactor(0.7)
					.fontDesign(.monospaced)
			}
			.padding(.top, 20)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
	}

	private var version: String? {
		let info = Bundle.main.infoDictionary
		guard let short = info?["CFBundleShortVersionString"] as? String else { return nil }
		if let build = info?["CFBundleVersion"] as? String {
			return "\(short) (\(build))"
		}
		return short
	}
}

#Preview {
	NavigationStack {
		AboutView()
	}
}
