import Defaults
import SwiftUI

struct GeneralSettingsSection: View {
	@Default(.units) private var units
	@Default(.specVisibilityMode) private var specVisibilityMode

	var body: some View {
		Section("General") {
			Picker("Units", selection: $units) {
				ForEach(UnitSystem.allCases) { Text($0.title).tag($0) }
			}
			SettingsToggle("Show Advanced Specs", isOn: $specVisibilityMode.isAdvanced)
		}
	}
}
