import Defaults
import SwiftUI

struct GeneralSettingsSection: View {
	@Default(.units) private var units

	var body: some View {
		Section("General") {
			Picker("Units", selection: $units) {
				ForEach(UnitSystem.allCases) { Text($0.title).tag($0) }
			}
		}
	}
}
