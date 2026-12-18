import SwiftUI

/// A launch price in today's Australian dollars, using the ABS's Consumer Price Index.
struct PriceThenAndNowView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var device: Device?

	private var devices: [Device] {
		catalogue.devices.filter { $0.launchPriceAUD != nil && $0.released != nil }
	}

	var body: some View {
		Form {
			Section {
				DevicePickerRow(title: "Device", device: $device, devices: devices)
			}
			if let prices = ConsumerPrices.bundled {
				if let device {
					result(for: device, prices: prices)
				} else {
					Section {
						UtilityPrompt(title: "Choose a Device", symbol: "dollarsign.circle", message: "See what its Australian launch price is worth today.")
					}
				}
				source(prices)
			} else {
				Section {
					UtilityPrompt(title: "No Price Data", symbol: "exclamationmark.triangle", message: "The inflation figures couldn't be read.")
				}
			}
		}
		.formStyle(.grouped)
	}

	@ViewBuilder private func result(for device: Device, prices: ConsumerPrices) -> some View {
		if let price = device.launchPriceAUD,
		   let released = device.released,
		   let year = Int(released.prefix(4)),
		   let month = Int(released.dropFirst(5).prefix(2)),
		   let then = prices.reading(year: year, month: month),
		   let now = prices.latest
		{
			let today = price * now.index / then.index
			Section("In Today's Dollars") {
				LabeledContent("Launch price", value: money(price))
				LabeledContent("Released", value: released)
				LabeledContent("Today", value: money(today))
					.font(.headline)
				LabeledContent("Change", value: percent(today / price - 1))
			}
			Section("The Maths") {
				Text("\(money(price)) × \(now.index.trimmed(2)) ÷ \(then.index.trimmed(2)) = \(money(today))")
					.fontDesign(.monospaced)
				Text("\(now.index.trimmed(2)) is the index for \(now.period), the newest the ABS has published, with September 2025 = 100.")
					.font(.caption)
					.foregroundStyle(.secondary)
				if let published = then.published {
					Text("\(then.index.trimmed(2)) is the \(then.period) quarter's \(published.trimmed()) (2011-12 = 100) × the ABS's conversion factor of \(prices.conversion.factor.trimmed(4)).")
						.font(.caption)
						.foregroundStyle(.secondary)
				} else {
					Text("\(then.index.trimmed(2)) is the index for \(then.period).")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
		} else {
			Section {
				UtilityPrompt(title: "No Figures", symbol: "dollarsign.circle", message: "The ABS figures don't reach back to when \(device.name) launched.")
			}
		}
	}

	private func source(_ prices: ConsumerPrices) -> some View {
		Section {
			Link(destination: prices.source) {
				Label("\(prices.publisher): Consumer Price Index", systemImage: "arrow.up.right.square")
			}
		} footer: {
			Text("All groups CPI, weighted average of eight capital cities. Figures checked on \(prices.checked).")
		}
	}

	private func money(_ amount: Double) -> String {
		"A$" + amount.formatted(.number.precision(.fractionLength(0)))
	}

	private func percent(_ fraction: Double) -> String {
		fraction.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always()))
	}
}
