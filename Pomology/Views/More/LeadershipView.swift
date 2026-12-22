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
		// Searched once here, for both the results and the empty state.
		let matches = filteredLeaders
		Group {
			if !trimmedQuery.isEmpty || mode == .people {
				ScrollView {
					VStack(alignment: .leading, spacing: 24) {
						if !catalogue.leaders.isEmpty {
							modePicker
						}

						if !trimmedQuery.isEmpty {
							searchResults(matches)
						} else {
							peopleContent
						}
					}
					.padding(.vertical, 16)
				}
				.scrollEdgeEffectStyle(.soft, for: .all)
			} else {
				VStack(spacing: 0) {
					if !catalogue.leaders.isEmpty {
						modePicker
							.padding(.vertical, 12)
					}
					LeadershipDiagramView()
						.frame(maxWidth: .infinity, maxHeight: .infinity)
				}
			}
		}
		.overlay {
			if catalogue.leaders.isEmpty {
				ContentUnavailableView("No Leadership Data Yet", systemImage: "person.3")
			} else if !trimmedQuery.isEmpty, matches.isEmpty {
				ContentUnavailableView.search(text: query)
			}
		}
		.searchable(text: $query, prompt: Text("Search leaders, roles or departments"))
		.commandsSearchFocus()
		.requiresCatalogue(["leadership"], title: "Apple Leadership")
		.toolbarTitleView("Apple Leadership")
	}

	private var modePicker: some View {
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

	@ViewBuilder private func searchResults(_ matches: [Leader]) -> some View {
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
							.background(Color.secondary.opacity(0.14), in: Capsule())
							.foregroundStyle(.secondary)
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
