import Defaults
import SwiftUI

struct DevicePagesSettingsSection: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.showsAdvanced) private var showsAdvanced
	@Default(.showsRail) private var showsRail
	@Default(.showsWikipedia) private var showsWikipedia
	@SpecVisibilitySetting private var specVisibility
	var openCustomiser: (() -> Void)?

	private var customSummary: String {
		let count = catalogue.properties.count(where: { specVisibility.isCustomised($0) })
		return count > 0 ? "\(count) custom" : "Default"
	}

	var body: some View {
		Section {
			SettingsToggle("Show Advanced Specs", isOn: $showsAdvanced)
			if let openCustomiser {
				Button(action: openCustomiser) {
					HStack {
						Text("Customise Visible Specs")
						Spacer(minLength: 8)
						Text(customSummary)
							.foregroundStyle(.secondary)
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
							.accessibilityHidden(true)
					}
					.contentShape(.rect)
				}
				.buttonStyle(.plain)
			} else {
				NavigationLink {
					SpecVisibilityView()
				} label: {
					HStack {
						Text("Customise Visible Specs")
						Spacer(minLength: 8)
						Text(customSummary)
							.foregroundStyle(.secondary)
					}
				}
			}
			SettingsToggle("Section Shortcuts", isOn: $showsRail)
			SettingsToggle("Wikipedia Paragraph", isOn: $showsWikipedia)
		} header: {
			Text("Device Pages")
		} footer: {
			Text("Show Advanced Specs sets the default for device pages, tables and comparisons. Customise individual specs to override it.")
		}
	}
}
