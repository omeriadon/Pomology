#if DEBUG
	import SwiftUI

	/// Finishes recorded for testing, beside their photos. They're in FinishSamples.json until the look is settled and they join the catalogue.
	struct FinishesDebugView: View {
		@Environment(\.catalogue) private var catalogue
		@State private var samples: [Sample] = []
		@State private var problem: String?
		@State private var selectedID: String?

		private struct Sample: Decodable, Identifiable {
			let device: String
			let finish: String
			let appearance: FinishAppearance

			var id: String { "\(device)/\(finish)" }
		}

		var body: some View {
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 28) {
					if let problem { Text(problem).foregroundStyle(.red) }
					ForEach(samples) { sample in
						if let device = catalogue.device(sample.device), let finish = device.finishes.first(where: { $0.id == sample.finish }) {
							row(sample, device: device, finish: finish)
						} else {
							Text("\(sample.id) isn't in the catalogue").foregroundStyle(.secondary)
						}
					}
				}
				.frame(maxWidth: 680, alignment: .leading)
				.padding(20)
				.frame(maxWidth: .infinity)
			}
			.scrollEdgeEffectStyle(.soft, for: .all)
			.navigationTitle("Finishes")
			.toolbarTitleView("Finishes")
			.task { load() }
		}

		private func row(_ sample: Sample, device: Device, finish: Finish) -> some View {
			var recorded = finish
			recorded.appearance = sample.appearance
			return HStack(spacing: 20) {
				DevicePhoto(device: device, finish: finish)
					.frame(width: 130, height: 130)
				VStack(alignment: .leading, spacing: 12) {
					Text(device.name)
						.font(.headline)
					FinishCapsule(finish: recorded, isSelected: selectedID == sample.id) {
						selectedID = selectedID == sample.id ? nil : sample.id
					}
					FinishFill(appearance: sample.appearance)
						.frame(maxWidth: 260)
						.frame(height: 72)
					Text(summary(sample.appearance))
						.font(.caption.monospaced())
						.foregroundStyle(.secondary)
				}
			}
		}

		private func summary(_ appearance: FinishAppearance) -> String {
			let hex = ColourSwatch(hex: appearance.colour.hex).hexString
			return "\(hex) \(appearance.material.rawValue), \(appearance.treatment.rawValue)"
		}

		private func load() {
			guard let url = Bundle.main.url(forResource: "FinishSamples", withExtension: "json") else {
				problem = "FinishSamples.json isn't in the app."
				return
			}
			do {
				samples = try JSONDecoder().decode([Sample].self, from: Data(contentsOf: url))
			} catch {
				problem = "Couldn't read FinishSamples.json: \(error)"
			}
		}
	}
#endif
