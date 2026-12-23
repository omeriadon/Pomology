import Charts
import Defaults
import SwiftUI

/// One spec charted across the generations of a kind of device, by release date. Every generation is also listed underneath, so no value depends on the chart alone.
struct SpecHistoryView: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.units) private var units
	@State private var category: DeviceCategory = .iphone
	@State private var metricKey: String? = "launchPrice"
	@State private var lineID: String?

	/// The kinds of device that have a spec worth charting.
	private var categories: [DeviceCategory] {
		DeviceCategory.allCases.filter { category in
			!catalogue.devices(in: category).isEmpty && !SpecHistory.metrics(in: catalogue.properties, for: category).isEmpty
		}
	}

	private var metrics: [Property] {
		SpecHistory.metrics(in: catalogue.properties, for: category)
	}

	/// The chosen spec, or the first one for this kind when the choice doesn't apply to it.
	private var metric: Property? {
		metrics.first { $0.key == metricKey } ?? metrics.first
	}

	/// Product lines in this kind, in the usual order.
	private var lines: [String] {
		category.orderedFamilies(Set(catalogue.devices(in: category).map(\.line)))
	}

	/// The chosen product line, or `nil` for every line in this kind.
	private var line: String? {
		lineID.flatMap { lines.contains($0) ? $0 : nil }
	}

	private var scope: [Device] {
		let devices = catalogue.devices(in: category)
		guard let line else { return devices }
		return devices.filter { $0.line == line }
	}

	private var history: [HistoryPoint] {
		metric.map { SpecHistory.points(for: $0, in: scope) } ?? []
	}

	/// Devices in the chosen scope that have no value for the spec. They aren't plotted, and they aren't counted as zero.
	private var unknownCount: Int {
		guard let metric else { return 0 }
		return scope.count(where: { SpecHistory.value(of: metric, on: $0) == nil })
	}

	var body: some View {
		if let metric {
			let points = history
			List {
				Section {
					Picker("Kind", selection: $category) {
						ForEach(categories) { Text($0.title).tag($0) }
					}
					Picker("Spec", selection: $metricKey) {
						ForEach(metrics) { Text($0.label).tag(Optional($0.key)) }
					}
					Picker("Line", selection: $lineID) {
						Text("All Lines").tag(String?.none)
						ForEach(lines, id: \.self) { Text(category.familyTitle($0)).tag(Optional($0)) }
					}
				}

				Section {
					if points.isEmpty {
						ContentUnavailableView("No Values", systemImage: "chart.xyaxis.line", description: Text("No device here lists this spec."))
					} else {
						chart(points, metric)
					}
				}
				.listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))

				Section {
					ForEach(points) { point in
						RouteLink(route: .device(point.id)) {
							HistoryRow(point: point, value: text(point.value, metric))
						}
					}
				} header: {
					Text(points.count == 1 ? "1 Device" : "\(points.count) Devices")
				} footer: {
					Text(footer(metric))
				}
			}
			.animation(.snappy, value: category)
			.animation(.snappy, value: metricKey)
			.animation(.snappy, value: lineID)
		} else {
			ContentUnavailableView("No Specs", systemImage: "chart.xyaxis.line", description: Text("Nothing in the catalogue can be charted for this kind of device."))
		}
	}

	private func chart(_ points: [HistoryPoint], _ property: Property) -> some View {
		Chart(points) { point in
			LineMark(
				x: .value("Released", point.released),
				y: .value(property.label, point.value)
			)
			.foregroundStyle(by: .value("Line", point.family))
			PointMark(
				x: .value("Released", point.released),
				y: .value(property.label, point.value)
			)
			.foregroundStyle(by: .value("Line", point.family))
		}
		.chartYScale(domain: .automatic(includesZero: false))
		.chartXAxis {
			AxisMarks(values: .automatic(desiredCount: 4)) { _ in
				AxisGridLine()
				AxisValueLabel(format: .dateTime.year())
			}
		}
		.frame(height: 280)
		.accessibilityLabel("\(property.label) by release date, for \(points.count) devices")
	}

	private func footer(_ property: Property) -> String {
		var parts: [String] = []
		switch property.better {
			case .lower: parts.append("Lower is better.")
			case .higher: parts.append("Higher is better.")
			case nil: break
		}
		let unknown = unknownCount
		if unknown > 0 {
			parts.append(unknown == 1 ? "One device has no value for this spec, so it isn't plotted." : "\(unknown) devices have no value for this spec, so they aren't plotted.")
		}
		return parts.joined(separator: " ")
	}

	private func text(_ value: Double, _ property: Property) -> String {
		if property.type == .money {
			return value.formatted(.currency(code: Region.current.currencyCode).precision(.fractionLength(0)))
		}
		let converted = units.convert(value, from: property.unit ?? "")
		let number = converted.value.trimmed()
		return converted.unit.isEmpty ? number : "\(number) \(converted.unit)"
	}
}

private struct HistoryRow: View {
	@Environment(\.replacesDetail) private var replacesDetail
	let point: HistoryPoint
	let value: String

	var body: some View {
		HStack(alignment: .firstTextBaseline, spacing: 8) {
			VStack(alignment: .leading, spacing: 2) {
				Text(point.name)
					.font(.headline)
					.lineLimit(2)
				Text("\(point.family) · \(point.released.formatted(.dateTime.year()))")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			Spacer(minLength: 8)
			Text(value)
				.font(.headline.monospacedDigit())
			if replacesDetail {
				Image(systemName: "chevron.right")
					.font(.footnote.weight(.semibold))
					.foregroundStyle(.tertiary)
					.accessibilityHidden(true)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
		.padding(.vertical, 4)
		.accessibilityElement(children: .combine)
	}
}
