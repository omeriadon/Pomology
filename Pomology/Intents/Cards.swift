import AppIntents
import SwiftUI

// Cards are drawn ahead of time into a static archive, so everything here is ready synchronously:
// photos come from the app's asset packs or the photo cache, never from the network.

/// A device photo, or a symbol when there isn't one the app already has.
private struct CardDevicePhoto: View {
	let device: Device

	var body: some View {
		if let asset = device.imageAsset {
			Image(catalogueAsset: asset).resizable().scaledToFit()
		} else if let url = device.imageURL, let image = ImageStore.shared.image(for: url) {
			Image(decorative: image, scale: 1).resizable().scaledToFit()
		} else {
			Image(systemName: device.artSymbol).resizable().scaledToFit().foregroundStyle(.secondary)
		}
	}
}

/// The specs a card shows for a device. Siri's cards and share cards both pick them here.
enum KeyFacts {
	/// Up to `limit` of a device's simple specs that are known, one from each section where it can, in the app's order.
	static func rows(for device: Device, in catalogue: Catalogue, limit: Int) -> [SpecRow] {
		let rows = catalogue.rows(for: device).filter { $0.isKnown && $0.property.level == .simple && $0.property.section != "overview" && $0.group == nil }
		var seen = Set<String>()
		var picked = rows.filter { seen.insert($0.property.section).inserted }
		if picked.count < limit {
			picked += rows.filter { row in !picked.contains { $0.id == row.id } }
		}
		return Array(picked.prefix(limit))
	}

	fileprivate static func facts(for device: Device, in catalogue: Catalogue, formatter: SpecFormatter) -> [CardFact] {
		rows(for: device, in: catalogue, limit: 3).map { CardFact(label: $0.label, value: formatter.plain($0).replacingOccurrences(of: "\u{00A0}", with: " ")) }
	}
}

// MARK: Device

@available(iOS 27.3, macOS 27.3, *)
extension DeviceEntity: SnippetRepresentableEntity {
	static var snippet: some EntitySnippetContent<DeviceEntity> {
		CardSnippet(supportedFamilies: [.standard, .compact]) { entity, context in
			DeviceCard(entity: entity, isCompact: context.family == .compact)
		}
	}
}

@available(iOS 27.3, macOS 27.3, *)
private struct DeviceCard: View {
	let entity: DeviceEntity
	let isCompact: Bool

	var body: some View {
		let catalogue = Catalogue.bundled
		if let device = catalogue.device(entity.id) {
			Card(
				title: device.name,
				subtitle: [device.deviceCategory?.familyTitle(device.line), device.year.map(String.init)].compactMap(\.self).joined(separator: ", "),
				facts: KeyFacts.facts(for: device, in: catalogue, formatter: Answer.formatter),
				isCompact: isCompact
			) { CardDevicePhoto(device: device) }
		} else {
			Card(title: entity.name, subtitle: nil, facts: [], isCompact: isCompact) { Image(systemName: "questionmark.square.dashed") }
		}
	}
}

// MARK: Chip

@available(iOS 27.3, macOS 27.3, *)
extension ChipEntity: SnippetRepresentableEntity {
	static var snippet: some EntitySnippetContent<ChipEntity> {
		CardSnippet(supportedFamilies: [.standard, .compact]) { entity, context in
			ChipCard(entity: entity, isCompact: context.family == .compact)
		}
	}
}

@available(iOS 27.3, macOS 27.3, *)
private struct ChipCard: View {
	let entity: ChipEntity
	let isCompact: Bool

	var body: some View {
		let catalogue = Catalogue.bundled
		let part = catalogue.parts[entity.id]
		let formatter = Answer.formatter
		let facts: [CardFact] = {
			guard let part else { return [] }
			let rows = catalogue.properties.filter { $0.scope == .chip }
				.compactMap { property in
					part.specs[property.key].map { SpecRow(id: "chip.\(property.key)", label: property.label, group: nil, property: property, spec: $0, source: nil) }
				}
				.filter(\.isKnown)
			let simple = rows.filter { $0.property.level == .simple }
			return (simple + rows.filter { $0.property.level != .simple }).prefix(3)
				.map { CardFact(label: $0.label, value: formatter.plain($0).replacingOccurrences(of: "\u{00A0}", with: " ")) }
		}()
		Card(title: entity.name, subtitle: entity.summary, facts: facts, isCompact: isCompact) {
			ChipArtwork(name: entity.name, fitting: isCompact ? 48 : 84)
		}
	}
}

// MARK: Operating system

@available(iOS 27.3, macOS 27.3, *)
extension OperatingSystemEntity: SnippetRepresentableEntity {
	static var snippet: some EntitySnippetContent<OperatingSystemEntity> {
		CardSnippet(supportedFamilies: [.standard, .compact]) { entity, context in
			SystemCard(entity: entity, isCompact: context.family == .compact)
		}
	}
}

@available(iOS 27.3, macOS 27.3, *)
private struct SystemCard: View {
	let entity: OperatingSystemEntity
	let isCompact: Bool

	var body: some View {
		let catalogue = Catalogue.bundled
		let system = catalogue.system(entity.id)
		let facts: [CardFact] = system.map { system in
			[
				CardFact(label: "Announced", value: CatalogueDates.title(system.introduced.value.string ?? "—")),
				CardFact(label: "Released", value: CatalogueDates.title(system.released.value.string ?? "—")),
				CardFact(label: "Devices in the catalogue", value: String(catalogue.devices(supporting: system).count)),
			]
		} ?? []
		Card(title: entity.name, subtitle: entity.platform, facts: facts, isCompact: isCompact) {
			if let asset = system?.icon.asset {
				Image(catalogueAsset: asset).resizable().scaledToFit()
			} else if let url = system?.icon.value, let image = ImageStore.shared.image(for: url) {
				Image(decorative: image, scale: 1).resizable().scaledToFit()
			} else {
				Image(systemName: "gearshape.2").resizable().scaledToFit().foregroundStyle(.secondary)
			}
		}
	}
}

// MARK: Event

@available(iOS 27.3, macOS 27.3, *)
extension EventEntity: SnippetRepresentableEntity {
	static var snippet: some EntitySnippetContent<EventEntity> {
		CardSnippet(supportedFamilies: [.standard, .compact]) { entity, context in
			EventSnippetCard(entity: entity, isCompact: context.family == .compact)
		}
	}
}

@available(iOS 27.3, macOS 27.3, *)
private struct EventSnippetCard: View {
	let entity: EventEntity
	let isCompact: Bool

	private var facts: [CardFact] {
		let catalogue = Catalogue.bundled
		var facts = [CardFact(label: entity.isExpected ? "Expected" : "Date", value: entity.dateText)]
		if let format = entity.format { facts.append(CardFact(label: "Format", value: format)) }
		if let past = catalogue.event(entity.id) {
			facts.append(CardFact(label: "Devices announced", value: String(past.devices.count)))
		} else if let confirmed = catalogue.confirmedEvent(entity.id) {
			facts.append(CardFact(label: "Status", value: confirmed.isLive() ? "Live now" : "Confirmed"))
		} else if let upcoming = catalogue.upcomingEvent(entity.id) {
			facts.append(CardFact(label: "Products expected", value: upcoming.products.map { String($0.count) } ?? "Unknown"))
		}
		return facts
	}

	var body: some View {
		let inviteAsset = Catalogue.bundled.event(entity.id)?.invite?.asset ?? Catalogue.bundled.confirmedEvent(entity.id)?.invite?.asset
		Card(title: entity.title, subtitle: entity.isExpected ? "Expected, not announced by Apple" : entity.summary, facts: facts, isCompact: isCompact) {
			if let inviteAsset {
				Image(inviteAsset).resizable().scaledToFit().clipShape(.rect(cornerRadius: 10))
			} else {
				Image(systemName: "calendar").resizable().scaledToFit().foregroundStyle(.secondary)
			}
		}
	}
}
