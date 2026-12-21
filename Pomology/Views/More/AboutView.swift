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
			Section {
				LabeledContent("Version") {
					Text("\(Text(version).foregroundStyle(.secondary)) \(Text("(\(build))").foregroundStyle(.tertiary))")
						.monospaced()
				}
			}

			Section {
				VStack(alignment: .leading, spacing: 17) {
					Text("Pomology isn't affiliated with or endorsed by Apple, Nike or Hermès.")
					Text("Band data and images from [Bandbreite by Filip Chudzinski](https://bandbreite.watch).")
					Text("Some screen corner radii from [apple-device-screen-specs](https://github.com/aryansbtloe/apple-device-screen-specs), used under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) and converted to millimetres.")
					Text("CPU benchmark scores from [Geekbench](https://browser.geekbench.com), with Geekbench 2, 4 and 5 averages for older iPhones from [EveryMac](https://everymac.com/apple-benchmarks/all-iphone-benchmarks.html).")
					Text("Wikipedia excerpts are used under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).")
				}
				.fontDesign(nil)
				.font(.system(.callout, design: .serif))
			}

			Section {
				VStack(alignment: .leading, spacing: 17) {
					Text("Apple, Apple Watch, iPad, iPhone and Mac are trademarks of Apple Inc., registered in the U.S. and other countries and regions.")
					Text("The Nike name and Swoosh design are trademarks of Nike, Inc. © 2026 Nike, Inc. All rights reserved.")
					Text("The Hermès name and logo are trademarks of Hermès International. © Hermès 2026. All rights reserved.")
				}
				.fontDesign(nil)
				.font(.system(.callout, design: .serif))
			}
		}
		.safeAreaBar(edge: .top) {
			VStack(alignment: .leading, spacing: 6) {
				Text("Pomology")
					.font(.custom("LibreCaslonText-Bold", size: 34, relativeTo: .largeTitle).scaled(by: 1.4))
					.minimumScaleFactor(0.7)
					// The window's monospaced design would otherwise swap the custom font for SF Mono.
					.fontDesign(nil)
			}
			.padding(.top, 10)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
	}

	private var build: String {
		let info = Bundle.main.infoDictionary

		return info?["CFBundleVersion"] as? String ?? ""
	}

	private var version: String {
		let info = Bundle.main.infoDictionary
		return info?["CFBundleShortVersionString"] as? String ?? ""
	}
}

#if os(macOS)
	/// "About Pomology" in the app menu, in place of the system's panel.
	struct AboutCommand: View {
		@Environment(\.openWindow) private var openWindow

		var body: some View {
			Button("About Pomology") { openWindow(id: "about") }
		}
	}
#endif

#Preview {
	NavigationStack {
		AboutView()
	}
}
