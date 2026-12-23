import Defaults
import SwiftUI

struct GeneralSettingsSection: View {
	@Default(.region) private var region
	@Default(.units) private var units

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
			Picker("Units", selection: $units) {
				ForEach(UnitSystem.allCases) { Text($0.title).tag($0) }
			}
		}
	}
}
