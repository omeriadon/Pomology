//
//  CreditsSection.swift
//  Pomology
//

import SwiftUI

/// The photo, code and font credits shown in About.
struct CreditsSection: View {
	@State private var showingPhotos = false
	@State private var showingLicences = false

	var body: some View {
		Section("Photo Credits") {
			Text("These photos are used under Creative Commons licences. Cut-outs of ShareAlike photos are shared under the same licence.")
				.font(.callout)
				.foregroundStyle(.secondary)

			DisclosureGroup("Credited Photos (\(PhotoCredit.all.count))", isExpanded: $showingPhotos) {
				ForEach(PhotoCredit.all) { credit in
					PhotoCreditRow(credit: credit)
				}
			}
		}

		Section("Open Source Licences") {
			DisclosureGroup("Code and Fonts (\(SoftwareLicence.all.count))", isExpanded: $showingLicences) {
				ForEach(SoftwareLicence.all) { licence in
					SoftwareLicenceRow(licence: licence)
				}
			}
		}
	}
}

private struct PhotoCreditRow: View {
	let credit: PhotoCredit

	var body: some View {
		VStack(alignment: .leading, spacing: 6) {
			Text(verbatim: credit.subject)
				.font(.headline)

			Text("Photo by \(credit.author)")

			if credit.backgroundRemoved {
				Text("Background removed")
					.font(.footnote)
					.foregroundStyle(.secondary)
			}

			Link(destination: credit.source) {
				Label {
					Text(verbatim: credit.file)
				} icon: {
					Image(systemName: "photo")
				}
			}
			.accessibilityLabel(Text("Original photo of \(credit.subject) on Wikimedia Commons"))

			Link(destination: credit.licenceURL) {
				Label {
					Text(verbatim: credit.licence)
				} icon: {
					Image(systemName: "doc.text")
				}
			}
			.accessibilityLabel(Text("\(credit.licence) licence"))
		}
		.buttonStyle(.borderless)
		.padding(.vertical, 4)
	}
}

private struct SoftwareLicenceRow: View {
	let licence: SoftwareLicence

	@State private var showingText = false

	var body: some View {
		DisclosureGroup(isExpanded: $showingText) {
			Link(destination: licence.source) {
				Label("Source Code", systemImage: "chevron.left.forwardslash.chevron.right")
			}
			.accessibilityLabel(Text("Source code of \(licence.name)"))

			Text(verbatim: licence.text)
				.font(.footnote)
				.foregroundStyle(.secondary)
				.textSelection(.enabled)
		} label: {
			VStack(alignment: .leading, spacing: 4) {
				Text(verbatim: licence.name)
					.font(.headline)

				Text(verbatim: licence.copyright)
					.font(.footnote)

				Text(verbatim: licence.licence)
					.font(.footnote)
					.foregroundStyle(.secondary)
			}
			.accessibilityElement(children: .combine)
		}
	}
}
