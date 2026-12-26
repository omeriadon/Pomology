//
//  AboutView.swift
//  Pomology
//
//  Created by Adon Omeri on 13/12/2026.
//

import SwiftUI

struct AboutView: View {
	@State private var showingAllSources = false

	var body: some View {
		List {
			Section {
				LabeledContent("Version") {
					Text("\(Text(version).foregroundStyle(.secondary)) \(Text("(\(build))").foregroundStyle(.tertiary))")
						.monospaced()
				}
				.findable(.version)
				Link(destination: PushConfig.privacyPolicyURL) {
					HStack {
						Text("Privacy Policy")
						Spacer()
						Image(systemName: "arrow.up.right")
							.font(.footnote)
							.foregroundStyle(.tertiary)
					}
				}
				.findable(.privacyPolicy)
			}

			Section {
				VStack(alignment: .leading, spacing: 17) {
					Text("Pomology isn't affiliated with or endorsed by Apple, Nike or Hermès.")
					Text("Product specifications, announcements, leadership profiles, photos, operating system icons and 3D models from [Apple](https://www.apple.com/au/), [Apple Support](https://support.apple.com/en-au), [Apple Developer](https://developer.apple.com) and [Apple Regulatory Information](https://regulatoryinfo.apple.com).")
					Text("Band data and images from [Bandbreite by Filip Chudzinski](https://bandbreite.watch).")
					Text("Screen corner radii and logical display resolutions from [apple-device-screen-specs](https://github.com/aryansbtloe/apple-device-screen-specs) ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)), [ScreenCorners](https://github.com/kylebshr/ScreenCorners), [device_geometry](https://github.com/bcheidemann/flutter_device_geometry) and [iOS Resolution](https://www.ios-resolution.com), converted to millimetres.")
					Text("CPU benchmark scores from [Geekbench](https://browser.geekbench.com) and [EveryMac](https://everymac.com/apple-benchmarks/), which averages Geekbench 2 to 6 results for each device. Pomology Score is Pomology's own estimate from those scores, and isn't affiliated with Geekbench.")
					Text("Wikipedia excerpts and historical release dates are used under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).")
					Text("Device identifiers, beta firmware timelines, historical pricing and archived materials from [AppleDB](https://appledb.dev), [The Apple Wiki](https://theapplewiki.com), [EveryMac](https://everymac.com), [ipsw.me](https://ipsw.me), [Apple Invite Archive](https://appleinvitearchive.com), [512 Pixels](https://512pixels.net/projects/default-mac-wallpapers-in-5k/) and the [Internet Archive](https://web.archive.org).")
					Text("Teardowns, component identifications and independent measurements from [iFixit](https://www.ifixit.com), [TechInsights](https://www.techinsights.com), [GSMArena](https://www.gsmarena.com), [WikiChip](https://en.wikichip.org), [FCC ID](https://fccid.io) and [ChargerLAB](https://www.chargerlab.com).")
				}
				.fontDesign(nil)
				.font(.system(.callout, design: .serif))
			}

			CreditsSection()

			Section("Sources") {
				DisclosureGroup(isExpanded: $showingAllSources) {
					ForEach(Self.citedSources) { source in
						Link(destination: source.url) {
							HStack {
								Text(source.name)
								Spacer()
								Image(systemName: "arrow.up.right")
									.font(.footnote)
									.foregroundStyle(.tertiary)
							}
						}
					}
				} label: {
					Text("All Cited Sources (\(Self.citedSources.count))")
						.findable(.sources)
				}
			}

			Section {
				VStack(alignment: .leading, spacing: 17) {
					Text("Apple, Apple Watch, iPad, iPhone and Mac are trademarks of Apple Inc., registered in the U.S. and other countries and regions.")
					Text("The Nike name and Swoosh design are trademarks of Nike, Inc. © 2026 Nike, Inc. All rights reserved.")
					Text("The Hermès name and logo are trademarks of Hermès International. © Hermès 2026. All rights reserved.")
				}
				.fontDesign(nil)
				.font(.system(.callout, design: .serif))
			}
		}
		.safeAreaBar(edge: .top) {
			VStack(alignment: .leading, spacing: 6) {
				Text("Pomology")
					.font(.custom("LibreCaslonText-Bold", size: 34, relativeTo: .largeTitle).scaled(by: 1.4))
					.minimumScaleFactor(0.7)
					// The window's monospaced design would otherwise swap the custom font for SF Mono.
					.fontDesign(nil)
			}
			.padding(.top, 10)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.revealsRows(on: nil) { row in
			if row == .sources { showingAllSources = true }
		}
	}

	private var build: String {
		let info = Bundle.main.infoDictionary

		return info?["CFBundleVersion"] as? String ?? ""
	}

	private var version: String {
		let info = Bundle.main.infoDictionary
		return info?["CFBundleShortVersionString"] as? String ?? ""
	}
}

private extension AboutView {
	struct CitedSource: Identifiable {
		let name: String
		let url: URL

		var id: String { name }

		init(_ name: String, _ urlString: String) {
			self.name = name
			url = URL(string: urlString)!
		}
	}

	static let citedSources: [CitedSource] = [
		CitedSource("512 Pixels", "https://512pixels.net/projects/default-mac-wallpapers-in-5k/"),
		CitedSource("9to5Mac", "https://9to5mac.com"),
		CitedSource("Alex Reviews Tech", "https://alexreviewstech.com"),
		CitedSource("All this", "https://leancrew.com/all-this/"),
		CitedSource("Anker", "https://www.anker.com"),
		CitedSource("APH Networks", "https://aphnetworks.com"),
		CitedSource("Apple", "https://www.apple.com/au/"),
		CitedSource("Apple Developer", "https://developer.apple.com"),
		CitedSource("Apple Invite Archive", "https://appleinvitearchive.com"),
		CitedSource("Apple Regulatory Information", "https://regulatoryinfo.apple.com"),
		CitedSource("Apple Sunset", "https://applesunset.com"),
		CitedSource("Apple Support", "https://support.apple.com/en-au"),
		CitedSource("AppleDB", "https://appledb.dev"),
		CitedSource("apple-device-screen-specs", "https://github.com/aryansbtloe/apple-device-screen-specs"),
		CitedSource("AppleInsider", "https://appleinsider.com"),
		CitedSource("Appleosophy", "https://appleosophy.com"),
		CitedSource("Bandbreite (Filip Chudzinski)", "https://bandbreite.watch"),
		CitedSource("Boss Hunting", "https://bosshunting.com.au"),
		CitedSource("Canstar Blue", "https://canstarblue.com.au"),
		CitedSource("CDM", "https://cdm.link"),
		CitedSource("ChargerLAB", "https://www.chargerlab.com"),
		CitedSource("CNET", "https://www.cnet.com"),
		CitedSource("Cult of Mac", "https://www.cultofmac.com"),
		CitedSource("Delimiter", "https://delimiter.com.au"),
		CitedSource("device_geometry", "https://github.com/bcheidemann/flutter_device_geometry"),
		CitedSource("Digital Trends", "https://www.digitaltrends.com"),
		CitedSource("Digitec", "https://www.digitec.ch"),
		CitedSource("eBay", "https://www.ebay.com"),
		CitedSource("EEPW", "https://www.eepw.com.cn"),
		CitedSource("Electronics360", "https://electronics360.globalspec.com"),
		CitedSource("Engadget", "https://www.engadget.com"),
		CitedSource("EveryMac", "https://everymac.com"),
		CitedSource("FCC ID", "https://fccid.io"),
		CitedSource("Finder", "https://www.finder.com.au"),
		CitedSource("Geekbench 6", "https://browser.geekbench.com"),
		CitedSource("GSMArena", "https://www.gsmarena.com"),
		CitedSource("GSMChina", "https://gsmchina.com"),
		CitedSource("heise online", "https://www.heise.de"),
		CitedSource("HMC Tech", "https://hmc-tech.com"),
		CitedSource("HotHardware", "https://hothardware.com"),
		CitedSource("iFixit", "https://www.ifixit.com"),
		CitedSource("iMore", "https://www.imore.com"),
		CitedSource("Internet Archive", "https://web.archive.org"),
		CitedSource("iOS Resolution", "https://www.ios-resolution.com"),
		CitedSource("iPhone in Canada", "https://www.iphoneincanada.ca"),
		CitedSource("iPhone Mania", "https://iphone-mania.jp"),
		CitedSource("ipsw.me", "https://ipsw.me"),
		CitedSource("iTnews", "https://www.itnews.com.au"),
		CitedSource("iTWire", "https://itwire.com"),
		CitedSource("IT之家", "https://www.ithome.com"),
		CitedSource("JB Hi-Fi", "https://www.jbhifi.com.au"),
		CitedSource("Know Your Mobile", "https://www.knowyourmobile.com"),
		CitedSource("Low End Mac", "https://lowendmac.com"),
		CitedSource("MacRumors", "https://www.macrumors.com"),
		CitedSource("Macworld", "https://www.macworld.com"),
		CitedSource("Mr. Macintosh", "https://mrmacintosh.com"),
		CitedSource("MyDrivers", "https://news.mydrivers.com"),
		CitedSource("NetEase", "https://www.163.com"),
		CitedSource("Nike", "https://www.nike.com"),
		CitedSource("Notebookcheck", "https://www.notebookcheck.net"),
		CitedSource("Officeworks", "https://www.officeworks.com.au"),
		CitedSource("OzBargain", "https://www.ozbargain.com.au"),
		CitedSource("Phone Scoop", "https://phonescoop.com"),
		CitedSource("PhoneArena", "https://www.phonearena.com"),
		CitedSource("Provantage", "https://www.provantage.com"),
		CitedSource("Reviews.org", "https://www.reviews.org"),
		CitedSource("ScreenCorners", "https://github.com/kylebshr/ScreenCorners"),
		CitedSource("Six Colors", "https://sixcolors.com"),
		CitedSource("T3", "https://www.t3.com"),
		CitedSource("Tech Advisor", "https://www.techadvisor.com"),
		CitedSource("TechInsights", "https://www.techinsights.com"),
		CitedSource("TechRadar", "https://www.techradar.com"),
		CitedSource("TelcoNews Australia", "https://telconews.com.au"),
		CitedSource("The Apple Wiki", "https://theapplewiki.com"),
		CitedSource("The Mac Observer", "https://www.macobserver.com"),
		CitedSource("The Verge", "https://www.theverge.com"),
		CitedSource("Tom's Guide", "https://www.tomsguide.com"),
		CitedSource("VibeView", "https://vibeview.io"),
		CitedSource("WhistleOut", "https://www.whistleout.com.au"),
		CitedSource("WikiChip", "https://en.wikichip.org"),
		CitedSource("apple-history.com", "https://apple-history.com"),
		CitedSource("Wikimedia Commons", "https://commons.wikimedia.org"),
		CitedSource("Wikipedia", "https://en.wikipedia.org"),
		CitedSource("Your Mac Tech", "https://yourmactech.com.au"),
	]
}

#Preview {
	NavigationStack {
		AboutView()
	}
}
