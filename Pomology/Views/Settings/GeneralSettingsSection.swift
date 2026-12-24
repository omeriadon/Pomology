import Defaults
import SwiftUI

struct GeneralSettingsSection: View {
	@Default(.region) private var region
	@Default(.units) private var units
	@Default(.specVisibilityMode) private var specVisibilityMode

	var body: some View {
		Section("General") {
			Picker("Prices and Dates", selection: $region) {
				ForEach(Region.allCases) { Text($0.title).tag($0) }
			}
			.accessibilityHint("Picks whose prices and launch dates are shown")
			.onChange(of: region) {
				Task {
					await CatalogueStore.shared.reloadForRegion()
				}
			}
			.findable(.region)
			Picker("Units", selection: $units) {
				ForEach(UnitSystem.allCases) { Text($0.title).tag($0) }
			}
			.findable(.units)
			SettingsToggle(String(localized: "Show Advanced Specs"), isOn: $specVisibilityMode.isAdvanced)
				.findable(.advancedSpecs)
		}
	}
}
