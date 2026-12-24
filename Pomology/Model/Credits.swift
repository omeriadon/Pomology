//
//  Credits.swift
//  Pomology
//

import Foundation

/// A photo whose licence asks for its author to be named.
struct PhotoCredit: Identifiable {
	let subject: String
	let file: String
	let author: String
	let licence: String
	let source: URL
	let licenceURL: URL
	let backgroundRemoved: Bool

	var id: String {
		file
	}

	private init(
		_ subject: String,
		file: String,
		author: String,
		licence: String,
		source: String,
		licenceURL: String,
		backgroundRemoved: Bool
	) {
		self.subject = subject
		self.file = file
		self.author = author
		self.licence = licence
		self.source = URL(string: source)!
		self.licenceURL = URL(string: licenceURL)!
		self.backgroundRemoved = backgroundRemoved
	}

	/// Add a photo here when its licence isn't public domain or CC0.
	static let all: [PhotoCredit] = [
		PhotoCredit(
			"Apple I",
			file: "CopsonApple1 2k cropped.jpg",
			author: "Achim Baqué",
			licence: "CC BY-SA 4.0",
			source: "https://commons.wikimedia.org/wiki/File:CopsonApple1_2k_cropped.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/4.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Apple Lisa",
			file: "Apple Lisa.jpg",
			author: "Stahlkocher",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_Lisa.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"iPhone 6",
			file: "IPhone6 silver frontface.png",
			author: "Rayukk",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:IPhone6_silver_frontface.png",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: false
		),
		PhotoCredit(
			"iPhone 6 Plus",
			file: "IPhone6Plus.png",
			author: "KLPeople",
			licence: "CC BY-SA 4.0",
			source: "https://commons.wikimedia.org/wiki/File:IPhone6Plus.png",
			licenceURL: "https://creativecommons.org/licenses/by-sa/4.0/",
			backgroundRemoved: false
		),
		PhotoCredit(
			"Macintosh 512K",
			file: "Mac512k-front.jpg",
			author: "Pratyeka",
			licence: "CC BY-SA 4.0",
			source: "https://commons.wikimedia.org/wiki/File:Mac512k-front.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/4.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Color Classic",
			file: "Macintosh Colour Classic 1994 (retouched).jpg",
			author: "Mystère Martin",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_Colour_Classic_1994_(retouched).jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh II",
			file: "MacintoshII.jpg",
			author: "Ed Hurtley",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:MacintoshII.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh IIfx",
			file: "Macintosh IIfx.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_IIfx.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh SE/30",
			file: "Macintosh SE30 cropped.jpg",
			author: "Shelby Jueden",
			licence: "CC BY 4.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_SE30_cropped.jpg",
			licenceURL: "https://creativecommons.org/licenses/by/4.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"PowerBook 1400",
			file: "Macintosh PowerBook 1400cs.jpg",
			author: "ThisDoesNotComp",
			licence: "CC BY 4.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_PowerBook_1400cs.jpg",
			licenceURL: "https://creativecommons.org/licenses/by/4.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Power Macintosh 6100",
			file: "Power Macintosh 6100-60AV - front.jpg",
			author: "MIKI Yoshihito",
			licence: "CC BY 2.0",
			source: "https://commons.wikimedia.org/wiki/File:Power_Macintosh_6100-60AV_-_front.jpg",
			licenceURL: "https://creativecommons.org/licenses/by/2.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh LC 630",
			file: "630f3.jpg",
			author: "GeneralFreddy",
			licence: "CC BY 4.0",
			source: "https://commons.wikimedia.org/wiki/File:630f3.jpg",
			licenceURL: "https://creativecommons.org/licenses/by/4.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Quadra 800",
			file: "Q8002.jpg",
			author: "GeneralFreddy",
			licence: "CC BY 4.0",
			source: "https://commons.wikimedia.org/wiki/File:Q8002.jpg",
			licenceURL: "https://creativecommons.org/licenses/by/4.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Quadra 840AV",
			file: "Q84001.jpg",
			author: "GeneralFreddy",
			licence: "CC BY 4.0",
			source: "https://commons.wikimedia.org/wiki/File:Q84001.jpg",
			licenceURL: "https://creativecommons.org/licenses/by/4.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Quadra 900",
			file: "Macintosh Quadra 900.jpg",
			author: "Dusza Artysty",
			licence: "CC BY-SA 4.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_Quadra_900.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/4.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Quadra 950",
			file: "Quadra 950 hero.jpg",
			author: "Danamania",
			licence: "CC BY-SA 2.5",
			source: "https://commons.wikimedia.org/wiki/File:Quadra_950_hero.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/2.5/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Power Macintosh 9600",
			file: "Power Macintosh 9600 350.jpg",
			author: "Gona.eu",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Power_Macintosh_9600_350.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Color LaserWriter 12/600 PS",
			file: "Apple Color LaserWriter 12-600 PS.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_Color_LaserWriter_12-600_PS.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Color StyleWriter 2500",
			file: "Apple color StyleWriter 2500.jpg",
			author: "Hellis",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_color_StyleWriter_2500.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"LaserWriter II",
			file: "Apple Laserwriter II.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_Laserwriter_II.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Personal LaserWriter 320",
			file: "Apple Personal LaserWriter 320.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_Personal_LaserWriter_320.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"StyleWriter II",
			file: "Apple StyleWriter II.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_StyleWriter_II.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"AppleCD 600e",
			file: "AppleCD 600e front.png",
			author: "Sleeps-Darkly",
			licence: "CC BY-SA 4.0",
			source: "https://commons.wikimedia.org/wiki/File:AppleCD_600e_front.png",
			licenceURL: "https://creativecommons.org/licenses/by-sa/4.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"ImageWriter II",
			file: "Apple ImageWriter II.jpg",
			author: "Blake Patterson",
			licence: "CC BY 2.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_ImageWriter_II.jpg",
			licenceURL: "https://creativecommons.org/licenses/by/2.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Newton MessagePad 100",
			file: "Apple Newton MessagePad 100.jpg",
			author: "Felix Winkelnkemper",
			licence: "CC BY-SA 4.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_Newton_MessagePad_100.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/4.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Newton MessagePad 120",
			file: "Newton MessagePad 120 (52397269255).jpg",
			author: "Karl Baron",
			licence: "CC BY 2.0",
			source: "https://commons.wikimedia.org/wiki/File:Newton_MessagePad_120_(52397269255).jpg",
			licenceURL: "https://creativecommons.org/licenses/by/2.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Newton MessagePad 130",
			file: "Newton MessagePad 130 (516591533).jpg",
			author: "Thomas Conté",
			licence: "CC BY-SA 2.0",
			source: "https://commons.wikimedia.org/wiki/File:Newton_MessagePad_130_(516591533).jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/2.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Newton MessagePad 2000",
			file: "Apple Newton MessagePad 2000.jpg",
			author: "Federigo Federighi",
			licence: "CC BY-SA 4.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_Newton_MessagePad_2000.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/4.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Newton MessagePad 2100",
			file: "Apple Newton 2100 (cropped).jpg",
			author: "Blake Patterson",
			licence: "CC BY 2.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_Newton_2100_(cropped).jpg",
			licenceURL: "https://creativecommons.org/licenses/by/2.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"PowerCD",
			file: "Apple PowerCD.jpg",
			author: "Hellisp",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_PowerCD.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh IIcx",
			file: "Macintosh IIcx.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_IIcx.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh IIx",
			file: "Macintosh IIx.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_IIx.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh LC III",
			file: "Macintosh LC III.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_LC_III.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Quadra 605",
			file: "Macintosh Quadra 605.jpg",
			author: "Danamania",
			licence: "CC BY-SA 2.5",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_Quadra_605.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/2.5/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Quadra 610",
			file: "Macintosh Quadra 610.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_Quadra_610.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Quadra 650",
			file: "Macintosh Quadra 650.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_Quadra_650.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"PowerBook 150",
			file: "PowerBook 150.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:PowerBook_150.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Performa 400",
			file: "Apple-macintosh-performa-400.jpg",
			author: "Akbkuku",
			licence: "CC BY 4.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple-macintosh-performa-400.jpg",
			licenceURL: "https://creativecommons.org/licenses/by/4.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Performa 5200",
			file: "Macintosh Performa 5200.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_Performa_5200.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"PowerBook 540c",
			file: "540c open.jpg",
			author: "Danamania",
			licence: "CC BY-SA 2.5",
			source: "https://commons.wikimedia.org/wiki/File:540c_open.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/2.5/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"LaserWriter 16/600 PS",
			file: "Apple Laserwriter 16-600 PS.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_Laserwriter_16-600_PS.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"LaserWriter Pro 630",
			file: "Apple LaserWriter Pro 630.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 2.5 it",
			source: "https://commons.wikimedia.org/wiki/File:Apple_LaserWriter_Pro_630.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/2.5/it/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"LaserWriter Select 360",
			file: "Apple LaserWriter Select 360.jpg",
			author: "Knio",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_LaserWriter_Select_360.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Color StyleWriter 1500",
			file: "Apple Color Stylewriter 1500 24.jpg",
			author: "Banffy",
			licence: "CC BY-SA 4.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_Color_Stylewriter_1500_24.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/4.0",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Color StyleWriter 2200",
			file: "Color StyleWriter 2200 open.jpg",
			author: "Scott Hoffman from Rancho Bernardo, CA, USA",
			licence: "CC BY-SA 2.0",
			source: "https://commons.wikimedia.org/wiki/File:Color_StyleWriter_2200_open.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/2.0",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Color StyleWriter 2400",
			file: "Apple Color StyleWriter 2400 (5771820891).jpg",
			author: "Sunghwan Yoon from New York, USA",
			licence: "CC BY-SA 2.0",
			source: "https://commons.wikimedia.org/wiki/File:Apple_Color_StyleWriter_2400_(5771820891).jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/2.0",
			backgroundRemoved: true
		),
		PhotoCredit(
			"LaserWriter Pro 810",
			file: "Laserwriter810 large.jpg",
			author: "Cfazzio",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Laserwriter810_large.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/3.0",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Performa 200",
			file: "Macintosh Performa 200 (January 2024).jpg",
			author: "Busition",
			licence: "CC BY 4.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_Performa_200_(January_2024).jpg",
			licenceURL: "https://creativecommons.org/licenses/by/4.0",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Performa 460",
			file: "Macintosh Performa 460.jpg",
			author: "All About Apple museum",
			licence: "CC BY-SA 3.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_Performa_460.jpg",
			licenceURL: "http://creativecommons.org/licenses/by-sa/3.0/",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Performa 550",
			file: "Macintosh Performa 550.jpg",
			author: "Mondoshawan22",
			licence: "CC BY-SA 4.0",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_Performa_550.jpg",
			licenceURL: "https://creativecommons.org/licenses/by-sa/4.0",
			backgroundRemoved: true
		),
		PhotoCredit(
			"Macintosh Performa 580CD",
			file: "Macintosh Performa 580CD - front.jpg",
			author: "National Library of New Zealand",
			licence: "CC BY 3.0 nz",
			source: "https://commons.wikimedia.org/wiki/File:Macintosh_Performa_580CD_-_front.jpg",
			licenceURL: "https://creativecommons.org/licenses/by/3.0/nz/deed.en",
			backgroundRemoved: true
		),
	]
}
