import SwiftUI

/// Apple's executive team, Board of Directors and company reporting hierarchy.
struct LeadershipView: View {
	private enum Mode: String, CaseIterable, Identifiable {
		case people = "People"
		case hierarchy = "Hierarchy"

		var id: Self { self }
	}

	@Environment(\.catalogue) private var catalogue
	@State private var mode: Mode = .people
	@State private var query = ""

	private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

	private var filteredLeaders: [Leader] {
		guard !trimmedQuery.isEmpty else { return catalogue.leaders }
		return FuzzyTextSearch.filter(catalogue.leaders, query: trimmedQuery) { leader in
			[
				leader.name,
				leader.title,
				leader.subtitle ?? "",
				leader.department ?? "",
				leader.summary,
				(leader.committees ?? []).joined(separator: " "),
				(leader.priorRoles ?? []).map { "\($0.role) \($0.organisation)" }.joined(separator: " "),
			]
		}
	}

	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 24) {
				if !catalogue.leaders.isEmpty {
					Picker("View", selection: $mode) {
						ForEach(Mode.allCases) { item in
							Text(item.rawValue).tag(item)
						}
					}
					.pickerStyle(.segmented)
					.frame(maxWidth: 320)
					.frame(maxWidth: .infinity)
					.padding(.horizontal)
				}

				if !trimmedQuery.isEmpty {
					searchResults
				} else if mode == .people {
					peopleContent
				} else {
					LeadershipHierarchyView()
				}
			}
			.padding(.vertical, 16)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.overlay {
			if catalogue.leaders.isEmpty {
				ContentUnavailableView("No Leadership Data Yet", systemImage: "person.3")
			} else if !trimmedQuery.isEmpty, filteredLeaders.isEmpty {
				ContentUnavailableView.search(text: query)
			}
		}
		.searchable(text: $query, prompt: Text("Search leaders, roles or departments"))
		.commandsSearchFocus()
		.requiresCatalogue(["leadership"], title: "Apple Leadership")
		.toolbarTitleView("Apple Leadership")
	}

	@ViewBuilder private var searchResults: some View {
		let matches = filteredLeaders
		if !matches.isEmpty {
			VStack(alignment: .leading, spacing: 14) {
				Text("\(matches.count) \(matches.count == 1 ? "person" : "people")")
					.font(.footnote)
					.foregroundStyle(.secondary)
					.padding(.horizontal)
				LeaderGrid(leaders: matches)
			}
		}
	}

	@ViewBuilder private var peopleContent: some View {
		let executives = catalogue.executives
		let board = catalogue.boardOfDirectors

		if !executives.isEmpty {
			VStack(alignment: .leading, spacing: 14) {
				LeadershipSectionHeader(
					title: "Executive Profiles",
					subtitle: "\(executives.count) leaders"
				)
				if let ceo = executives.first(where: { $0.tier == .ceo }) {
					LeaderFeaturedCard(leader: ceo)
						.padding(.horizontal)
				}
				let rest = executives.filter { $0.tier != .ceo }
				if !rest.isEmpty {
					LeaderGrid(leaders: rest)
				}
			}
		}

		if !board.isEmpty {
			VStack(alignment: .leading, spacing: 14) {
				LeadershipSectionHeader(
					title: "Board of Directors",
					subtitle: "\(board.count) directors"
				)
				LeaderGrid(leaders: board, showsBoardBadge: true)
			}
		}
	}
}

private struct LeadershipSectionHeader: View {
	let title: String
	let subtitle: String?

	var body: some View {
		HStack(alignment: .firstTextBaseline) {
			Text(title)
				.font(.title2.bold())
				.accessibilityAddTraits(.isHeader)
			Spacer()
			if let subtitle {
				Text(subtitle)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
		}
		.padding(.horizontal)
	}
}

private struct LeaderGrid: View {
	let leaders: [Leader]
	var showsBoardBadge = false

	private let columns = [GridItem(.adaptive(minimum: 260, maximum: 420), spacing: 14, alignment: .top)]

	var body: some View {
		LazyVGrid(columns: columns, spacing: 14) {
			ForEach(leaders) { leader in
				RouteLink(route: .leader(leader.id)) {
					LeaderCard(leader: leader, showsBoardBadge: showsBoardBadge)
				}
			}
		}
		.padding(.horizontal)
	}
}

private struct LeaderFeaturedCard: View {
	let leader: Leader

	var body: some View {
		RouteLink(route: .leader(leader.id)) {
			HStack(spacing: 16) {
				LeaderPortrait(leader: leader, size: 78)
				VStack(alignment: .leading, spacing: 4) {
					HStack(spacing: 6) {
						Text(leader.tier.shortLabel)
							.font(.caption.weight(.semibold))
							.padding(.horizontal, 8)
							.padding(.vertical, 2)
							.background(Color.accentColor.opacity(0.14), in: Capsule())
							.foregroundStyle(Color.accentColor)
						if let joined = leader.joinedApple {
							Text("At Apple since \(String(joined))")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
					}
					Text(leader.name)
						.font(.title3.bold())
						.foregroundStyle(.primary)
					Text(leader.title)
						.font(.subheadline)
						.foregroundStyle(.secondary)
					Text(leader.summary)
						.font(.footnote)
						.foregroundStyle(.secondary)
						.lineLimit(2)
						.padding(.top, 2)
				}
				Spacer(minLength: 0)
				Image(systemName: "chevron.right")
					.font(.footnote.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
			.padding(16)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 18, style: .continuous))
			.contentShape(.rect(cornerRadius: 18, style: .continuous))
		}
	}
}

private struct LeaderCard: View {
	let leader: Leader
	var showsBoardBadge = false

	var body: some View {
		HStack(spacing: 12) {
			LeaderPortrait(leader: leader, size: 56)
			VStack(alignment: .leading, spacing: 3) {
				Text(leader.name)
					.font(.headline)
					.foregroundStyle(.primary)
					.lineLimit(1)
				Text(roleLine)
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.lineLimit(2)
				if let meta = metaLine {
					Text(meta)
						.font(.caption)
						.foregroundStyle(.tertiary)
						.lineLimit(1)
				}
			}
			Spacer(minLength: 0)
			Image(systemName: "chevron.right")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(12)
		.frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
		.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
		.contentShape(.rect(cornerRadius: 16, style: .continuous))
	}

	private var roleLine: String {
		if showsBoardBadge, leader.group == .executive {
			return "\(leader.title), Apple Inc."
		}
		if let subtitle = leader.subtitle, leader.group == .board, leader.tier == .director {
			return "\(leader.title), \(subtitle)"
		}
		return leader.title
	}

	private var metaLine: String? {
		if showsBoardBadge, let joined = leader.joinedBoard {
			return "Director since \(String(joined))"
		}
		if let joined = leader.joinedApple {
			return "Joined \(String(joined))"
		}
		if let joined = leader.joinedBoard {
			return "Director since \(String(joined))"
		}
		return nil
	}
}

/// Interactive reporting structure: Board of Directors -> CEO -> C-Suite, SVPs, VPs, dual-reporting lines and Apple Fellow.
private struct LeadershipHierarchyView: View {
	@Environment(\.catalogue) private var catalogue

	var body: some View {
		let board = catalogue.boardOfDirectors
		let ceo = catalogue.executives.first(where: { $0.tier == .ceo })
		let cSuite = catalogue.executives.filter { $0.tier == .cSuite }
		let svps = catalogue.executives.filter { $0.tier == .svp }
		let vps = catalogue.executives.filter { $0.tier == .vp }
		let fellows = catalogue.executives.filter { $0.tier == .fellow }

		VStack(alignment: .leading, spacing: 0) {
			// Level 1: Board of Directors
			if !board.isEmpty {
				HierarchyTierBox(
					label: "Board of Directors",
					caption: "Corporate governance and CEO oversight",
					symbol: "building.columns"
				) {
					let chair = board.filter { $0.tier == .chair || $0.tier == .leadDirector }
					let others = board.filter { $0.tier != .chair && $0.tier != .leadDirector }
					VStack(alignment: .leading, spacing: 10) {
						if !chair.isEmpty {
							HierarchyNodeGrid(leaders: chair, compact: false)
						}
						if !others.isEmpty {
							HierarchyNodeGrid(leaders: others, compact: true)
						}
					}
				}
			}

			// Connector: Board -> CEO
			if !board.isEmpty, ceo != nil {
				HierarchyConnector(label: "Oversees CEO")
			}

			// Level 2: CEO
			if let ceo {
				HierarchyTierBox(
					label: "Chief Executive Officer",
					caption: "\(catalogue.directReports(of: ceo).count) direct executive reports",
					symbol: "person.crop.circle.badge.checkmark"
				) {
					RouteLink(route: .leader(ceo.id)) {
						HierarchyNodeRow(leader: ceo, badge: "CEO")
					}
				}
			}

			// Connector: CEO -> Direct Reports
			if ceo != nil, !cSuite.isEmpty || !svps.isEmpty || !vps.isEmpty {
				HierarchyConnector(label: "Reports to CEO")
			}

			// Level 3: Executive Direct Reports grouped by tier
			VStack(alignment: .leading, spacing: 16) {
				if !cSuite.isEmpty {
					HierarchyTierBox(
						label: "C-Suite",
						caption: "Operations, Finance and Hardware leadership",
						symbol: "briefcase"
					) {
						VStack(alignment: .leading, spacing: 10) {
							ForEach(cSuite) { leader in
								let subReports = catalogue.directReports(of: leader)
								VStack(alignment: .leading, spacing: 6) {
									RouteLink(route: .leader(leader.id)) {
										HierarchyNodeRow(leader: leader, badge: leader.department)
									}
									if !subReports.isEmpty {
										ForEach(subReports) { report in
											HStack(spacing: 8) {
												Image(systemName: "arrow.turn.down.right")
													.font(.caption)
													.foregroundStyle(.secondary)
													.padding(.leading, 18)
												RouteLink(route: .leader(report.id)) {
													HierarchyNodeRow(
														leader: report,
														badge: report.managerIDs.count > 1 ? "Dual report" : report.department
													)
												}
											}
										}
									}
								}
							}
						}
					}
				}

				if !svps.isEmpty {
					HierarchyTierBox(
						label: "Senior Vice Presidents",
						caption: "Direct reports to the CEO",
						symbol: "person.2"
					) {
						HierarchyNodeGrid(leaders: svps, compact: false)
					}
				}

				if !vps.isEmpty {
					HierarchyTierBox(
						label: "Vice Presidents",
						caption: "Direct reports to the CEO",
						symbol: "person.3"
					) {
						HierarchyNodeGrid(leaders: vps, compact: false, showsDualReportBadge: true)
					}
				}

				if !fellows.isEmpty {
					HierarchyTierBox(
						label: "Apple Fellow",
						caption: "Executive advisory leadership",
						symbol: "star"
					) {
						HierarchyNodeGrid(leaders: fellows, compact: false)
					}
				}
			}
		}
		.padding(.horizontal)
	}
}

private struct HierarchyConnector: View {
	let label: String

	var body: some View {
		HStack(spacing: 8) {
			Rectangle()
				.fill(Color.secondary.opacity(0.35))
				.frame(width: 2, height: 24)
				.padding(.leading, 22)
			Text(label)
				.font(.caption.weight(.medium))
				.foregroundStyle(.secondary)
			Spacer()
		}
		.accessibilityHidden(true)
	}
}

private struct HierarchyTierBox<Content: View>: View {
	let label: String
	let caption: String
	let symbol: String
	@ViewBuilder let content: () -> Content

	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 8) {
				Image(systemName: symbol)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(Color.accentColor)
				VStack(alignment: .leading, spacing: 1) {
					Text(label)
						.font(.headline)
						.accessibilityAddTraits(.isHeader)
					Text(caption)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				Spacer()
			}
			content()
		}
		.padding(14)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(Color.secondary.opacity(0.06), in: .rect(cornerRadius: 18, style: .continuous))
		.overlay(
			RoundedRectangle(cornerRadius: 18, style: .continuous)
				.strokeBorder(Color.secondary.opacity(0.16), lineWidth: 1)
		)
	}
}

private struct HierarchyNodeGrid: View {
	let leaders: [Leader]
	let compact: Bool
	var showsDualReportBadge = false

	private var columns: [GridItem] {
		[GridItem(.adaptive(minimum: compact ? 210 : 250, maximum: 420), spacing: 10, alignment: .top)]
	}

	var body: some View {
		LazyVGrid(columns: columns, spacing: 10) {
			ForEach(leaders) { leader in
				RouteLink(route: .leader(leader.id)) {
					HierarchyNodeRow(
						leader: leader,
						badge: badge(for: leader)
					)
				}
			}
		}
	}

	private func badge(for leader: Leader) -> String? {
		if showsDualReportBadge, leader.managerIDs.count > 1 {
			return "CEO + COO"
		}
		if leader.group == .executive, leader.isOnBoard, compact {
			return "CEO"
		}
		return nil
	}
}

private struct HierarchyNodeRow: View {
	let leader: Leader
	let badge: String?

	var body: some View {
		HStack(spacing: 10) {
			LeaderPortrait(leader: leader, size: 42)
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 6) {
					Text(leader.name)
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					if let badge {
						Text(badge)
							.font(.caption2.weight(.semibold))
							.padding(.horizontal, 6)
							.padding(.vertical, 1)
							.background(Color.accentColor.opacity(0.14), in: Capsule())
							.foregroundStyle(Color.accentColor)
					}
				}
				Text(leader.title)
					.font(.caption)
					.foregroundStyle(.secondary)
					.lineLimit(2)
			}
			Spacer(minLength: 0)
			Image(systemName: "chevron.right")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(10)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 12, style: .continuous))
		.contentShape(.rect(cornerRadius: 12, style: .continuous))
	}
}

/// Circular portrait with a soft background and fallback symbol.
struct LeaderPortrait: View {
	let leader: Leader
	let size: CGFloat
	var quality: CatalogueImages.Quality = .thumbnail

	var body: some View {
		CatalogueImage(asset: leader.portrait, quality: quality, contentMode: .fill) {
			Image(systemName: "person.fill")
				.font(.system(size: size * 0.42))
				.foregroundStyle(.secondary)
		}
		.frame(width: size, height: size)
		.background(Color.secondary.opacity(0.12))
		.clipShape(Circle())
		.overlay(Circle().strokeBorder(Color.secondary.opacity(0.18), lineWidth: 1))
	}
}
