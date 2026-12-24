import SwiftUI

/// Detailed profile for one member of Apple's executive team or Board of Directors.
struct LeaderView: View {
	@Environment(\.catalogue) private var catalogue
	let leader: Leader

	var body: some View {
		let managers = catalogue.managers(of: leader)
		let reports = catalogue.directReports(of: leader)
		let events = catalogue.events(for: leader)

		ScrollView {
			LazyVStack(alignment: .leading, spacing: 26) {
				LeaderHeader(leader: leader)

				LeaderSection {
					VStack(alignment: .leading, spacing: 12) {
						ForEach(Array(leader.bio.enumerated()), id: \.offset) { _, paragraph in
							Text(paragraph)
								.font(.body)
								.lineSpacing(4)
								.textSelection(.enabled)
						}
					}
				}

				LeaderFactsSection(leader: leader)

				if !managers.isEmpty || !reports.isEmpty || leader.tier == .ceo {
					LeaderReportingSection(leader: leader, managers: managers, reports: reports)
				}

				if let committees = leader.committees, !committees.isEmpty {
					LeaderSection(title: "Board Committees") {
						VStack(alignment: .leading, spacing: 8) {
							ForEach(committees, id: \.self) { committee in
								Label(committee, systemImage: "building.columns")
									.font(.subheadline)
									.frame(maxWidth: .infinity, alignment: .leading)
							}
						}
						.padding(14)
						.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
					}
				}

				if let priorRoles = leader.priorRoles, !priorRoles.isEmpty {
					LeaderSection(title: "Career History") {
						VStack(spacing: 0) {
							ForEach(Array(priorRoles.enumerated()), id: \.offset) { index, item in
								if index > 0 { Divider() }
								HStack(alignment: .top, spacing: 12) {
									VStack(alignment: .leading, spacing: 2) {
										Text(item.role)
											.font(.subheadline.weight(.semibold))
										Text(item.organisation)
											.font(.caption)
											.foregroundStyle(.secondary)
									}
									Spacer(minLength: 8)
									if let period = item.period {
										Text(period)
											.font(.caption)
											.foregroundStyle(.secondary)
											.monospacedDigit()
									}
								}
								.padding(.vertical, 10)
								.padding(.horizontal, 14)
							}
						}
						.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
					}
				}

				if let education = leader.education, !education.isEmpty {
					LeaderSection(title: "Education") {
						VStack(alignment: .leading, spacing: 8) {
							ForEach(education, id: \.self) { degree in
								Label(degree, systemImage: "graduationcap")
									.font(.subheadline)
									.frame(maxWidth: .infinity, alignment: .leading)
							}
						}
						.padding(14)
						.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
					}
				}

				if !events.isEmpty {
					LeaderSection(title: "Apple Events") {
						VStack(spacing: 0) {
							ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
								if index > 0 { Divider() }
								RouteLink(route: .event(event.id)) {
									HStack(spacing: 12) {
										EventIcon(event: event, size: 32)
										VStack(alignment: .leading, spacing: 2) {
											Text(event.name?.value.string ?? event.title)
												.font(.subheadline.weight(.semibold))
												.foregroundStyle(.primary)
												.lineLimit(1)
											Text(event.title)
												.font(.caption)
												.foregroundStyle(.secondary)
												.lineLimit(1)
										}
										Spacer(minLength: 8)
										Text(String(event.day.prefix(4)))
											.font(.caption)
											.foregroundStyle(.secondary)
											.monospacedDigit()
										Image(systemName: "chevron.right")
											.font(.caption2.weight(.semibold))
											.foregroundStyle(.tertiary)
									}
									.padding(.vertical, 10)
									.padding(.horizontal, 14)
									.contentShape(Rectangle())
								}
							}
						}
						.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
					}
				}

				LeaderSection(title: "Source") {
					Link(destination: leader.profileURL) {
						HStack {
							Label("Apple Leadership Profile", systemImage: "safari")
								.font(.subheadline.weight(.medium))
							Spacer()
							Image(systemName: "arrow.up.right")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
						}
						.padding(14)
						.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
					}
				}
			}
			.padding(.bottom, 24)
		}
		.detailHeaderScroll(isWhite: Cleared.photo(leader.portrait))
		.returnsToTop(for: leader.id)
		.shareCardToolbar(.leader(leader.id), title: leader.name, artwork: .asset(leader.portrait)) {
			LeaderShareCard(leader: leader)
		}
	}
}

private struct LeaderHeader: View {
	let leader: Leader

	var body: some View {
		DetailHeader(isWhite: Cleared.photo(leader.portrait), bottomPadding: 0, title: leader.name) {
			CatalogueImage(asset: leader.portrait, quality: .large, contentMode: .fit) {
				Image(systemName: "person.fill")
					.font(.system(size: 110))
					.foregroundStyle(.secondary)
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
		} subtitle: {
			VStack(spacing: 6) {
				Text(leader.title)
					.foregroundStyle(.primary)
					.multilineTextAlignment(.center)
				if let subtitle = leader.subtitle {
					Text(subtitle)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
				}
				HStack(spacing: 8) {
					if leader.isExecutive {
						LeaderBadge(text: "Executive Team")
					}
					if leader.isOnBoard {
						LeaderBadge(text: "Board of Directors")
					}
				}
				.padding(.top, 4)
			}
		}
	}
}

private struct LeaderBadge: View {
	let text: String

	var body: some View {
		Text(text)
			.font(.caption.weight(.semibold))
			.padding(.horizontal, 10)
			.padding(.vertical, 4)
			.background(Color.secondary.opacity(0.14), in: Capsule())
			.foregroundStyle(.secondary)
	}
}

private struct LeaderFactsSection: View {
	let leader: Leader

	var body: some View {
		let facts = rows
		if !facts.isEmpty {
			LeaderSection(title: "At a Glance") {
				VStack(spacing: 0) {
					ForEach(Array(facts.enumerated()), id: \.offset) { index, row in
						if index > 0 { Divider() }
						HStack(alignment: .firstTextBaseline) {
							Text(row.label)
								.font(.subheadline)
								.foregroundStyle(.secondary)
							Spacer(minLength: 12)
							Text(row.value)
								.font(.subheadline.weight(.medium))
								.multilineTextAlignment(.trailing)
						}
						.padding(.vertical, 10)
						.padding(.horizontal, 14)
					}
				}
				.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
			}
		}
	}

	private var rows: [(label: String, value: String)] {
		var result: [(String, String)] = []
		if let department = leader.department {
			result.append(("Organisation", department))
		}
		result.append(("Level", leader.tier.title))
		if let joinedApple = leader.joinedApple {
			result.append(("Joined Apple", String(joinedApple)))
		}
		if let joinedBoard = leader.joinedBoard {
			result.append(("Board Member Since", String(joinedBoard)))
		}
		return result
	}
}

private struct LeaderReportingSection: View {
	@Environment(\.catalogue) private var catalogue
	let leader: Leader
	let managers: [Leader]
	let reports: [Leader]

	var body: some View {
		LeaderSection(title: "Reporting Structure") {
			VStack(alignment: .leading, spacing: 14) {
				if leader.tier == .ceo {
					VStack(alignment: .leading, spacing: 6) {
						Text("Reports To")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
							.textCase(.uppercase)
						if let chair = catalogue.boardOfDirectors.first(where: { $0.tier == .chair }) {
							LeaderLinkRow(leader: chair, note: "Board of Directors")
						} else {
							Text("Board of Directors")
								.font(.subheadline.weight(.medium))
								.padding(12)
								.frame(maxWidth: .infinity, alignment: .leading)
								.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 14, style: .continuous))
						}
					}
				} else if !managers.isEmpty {
					VStack(alignment: .leading, spacing: 6) {
						Text("Reports To")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
							.textCase(.uppercase)
						VStack(spacing: 8) {
							ForEach(managers) { manager in
								LeaderLinkRow(leader: manager, note: nil)
							}
						}
					}
				}

				if !reports.isEmpty {
					VStack(alignment: .leading, spacing: 6) {
						Text("Direct Reports (\(reports.count))")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
							.textCase(.uppercase)
						VStack(spacing: 8) {
							ForEach(reports) { report in
								LeaderLinkRow(
									leader: report,
									note: report.managerIDs.count > 1 ? "Dual report" : nil
								)
							}
						}
					}
				}
			}
		}
	}
}

private struct LeaderLinkRow: View {
	let leader: Leader
	let note: String?

	var body: some View {
		RouteLink(route: .leader(leader.id)) {
			HStack(spacing: 12) {
				LeaderPortrait(leader: leader, size: 40)
				VStack(alignment: .leading, spacing: 2) {
					Text(leader.name)
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
					Text(note.map { "\(leader.title) · \($0)" } ?? leader.title)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				Spacer(minLength: 0)
				Image(systemName: "chevron.right")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
			.padding(10)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 14, style: .continuous))
			.contentShape(.rect(cornerRadius: 14, style: .continuous))
		}
	}
}

private struct LeaderSection<Content: View>: View {
	var title: String?
	@ViewBuilder let content: () -> Content

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			if let title {
				Text(title)
					.font(.title3.bold())
					.accessibilityAddTraits(.isHeader)
			}
			content()
		}
		.frame(maxWidth: 680, alignment: .leading)
		.padding(.horizontal, 20)
		.frame(maxWidth: .infinity)
	}
}
