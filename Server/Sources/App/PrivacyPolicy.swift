/// The privacy policy served at `/privacy`. Change the date whenever the text changes, and change the text
/// whenever the app or server starts keeping something new.
enum PrivacyPolicy {
	static let updated = "23 December 2026"

	static func html(contactEmail: String?) -> String {
		let contact = if let contactEmail {
			"Email <a href=\"mailto:\(escape(contactEmail))\">\(escape(contactEmail))</a>."
		} else {
			"Use the support link on Pomology’s App Store page, or send feedback through TestFlight if you’re testing it."
		}
		return """
		<!DOCTYPE html>
		<html lang="en-AU">
		<head>
		<meta charset="utf-8">
		<meta name="viewport" content="width=device-width, initial-scale=1">
		<title>Pomology Privacy Policy</title>
		<style>
		:root { color-scheme: light dark; }
		body { font: 1.0625rem/1.6 -apple-system, system-ui, sans-serif; max-width: 42rem; margin: 0 auto; padding: 3rem 1.25rem 5rem; }
		h1 { font-family: ui-serif, Georgia, serif; font-size: 2.25rem; line-height: 1.2; margin: 0; }
		h2 { font-size: 1.25rem; margin: 2.5rem 0 .5rem; }
		.date { opacity: .65; margin-top: .5rem; }
		li { margin: .4rem 0; }
		</style>
		</head>
		<body>
		<h1>Pomology Privacy Policy</h1>
		<p class="date">Last updated \(updated)</p>

		<p>Pomology has no accounts, ads, analytics or tracking. It never sells your data. It keeps a small amount of information on its own server so it can send you notifications and Live Activities.</p>

		<h2>What Pomology’s server keeps</h2>
		<p>When you allow notifications, or when your iPhone or iPad gives the app permission to receive Live Activities, the app sends the server:</p>
		<ul>
		<li>the push tokens Apple gives the app, which let the server reach that device</li>
		<li>a random ID for the device, and a random ID shared by your devices through iCloud so your notification choices match on all of them</li>
		<li>which notifications you’ve chosen, and whether Live Activities are on</li>
		<li>whether the device runs the iPhone and iPad app or the Mac app, and whether it’s a development copy of the app</li>
		<li>which event a Live Activity is for, if you have one running</li>
		<li>when this was last updated</li>
		</ul>
		<p>The IDs are made up by the app. They aren’t your Apple Account, name, email address or phone number, and the server isn’t given any of those. This information is only used to send the notifications and Live Activities you’ve chosen.</p>

		<h2>What stays in your iCloud</h2>
		<p>Your collection, bookmarks, saved comparisons and some settings sync through your own iCloud account. The developer can’t see them. You can delete them in the app, or in your iCloud settings.</p>

		<h2>What stays on your device</h2>
		<p>Downloaded catalogue data and photos stay on your device. If you save a wallpaper, Pomology asks to add it to your photo library. It can’t see the photos already there.</p>

		<h2>Other companies involved</h2>
		<ul>
		<li><strong>Apple</strong> delivers notifications and Live Activities, and runs iCloud. See <a href="https://www.apple.com/au/legal/privacy/">Apple’s privacy policy</a>.</li>
		<li><strong>Cloudflare</strong> hosts the catalogue and photos the app downloads. See <a href="https://www.cloudflare.com/privacypolicy/">Cloudflare’s privacy policy</a>.</li>
		</ul>
		<p>As with any internet connection, Cloudflare and the company hosting Pomology’s server can see your IP address when the app connects to them. Pomology doesn’t save it with your notification information. Links to other websites are covered by those websites’ own policies.</p>

		<h2>How long it’s kept, and your choices</h2>
		<ul>
		<li>You can change what you’re notified about in Pomology’s settings, or turn notifications and Live Activities off in your device’s settings.</li>
		<li>When Apple reports that a push token no longer works, the server deletes that token.</li>
		<li>Other notification information is kept until it’s deleted. Turning notifications off, or deleting the app, doesn’t delete it straight away.</li>
		<li>You can ask for your information to be deleted, or ask what’s kept, using the contact details below.</li>
		</ul>

		<h2>Children</h2>
		<p>Pomology is suitable for all ages, and doesn’t ask anyone for their name, age or contact details.</p>

		<h2>Changes</h2>
		<p>If this policy changes, the new version will be on this page with a new date.</p>

		<h2>Contact</h2>
		<p>\(contact)</p>
		</body>
		</html>
		"""
	}

	private static func escape(_ text: String) -> String {
		text.replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing("\"", with: "&quot;")
	}
}
