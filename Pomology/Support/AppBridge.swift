/// How code outside the views, such as a tapped notification or a Siri request, reaches the running app's navigation.
enum AppBridge {
	/// Set once by the app at launch.
	static var browser: Browser?

	/// Opens a page the same way a `pomology://` link does, so the right tab is shown and the page is pushed onto it. Opening a `Route`
	/// alone only sets the split view's detail, which doesn't show on iPhone.
	static func open(_ link: DeepLink) {
		browser?.open(link, in: .bundled)
	}

	/// Shows these devices side by side on the Compare screen. They have to be one kind of device, and at most `Browser.maximumCompared`.
	static func compare(_ devices: [Device]) {
		browser?.compare(devices)
	}

	/// Opens the Search screen and runs a query right away, used by Spotlight and search intents.
	static func search(_ query: String) {
		guard let browser else { return }
		browser.searchText = query
		browser.searchSubmitRequests += 1
		browser.open(DeepLink.search, in: .bundled)
	}
}
