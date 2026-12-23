/// How code outside the views, such as a tapped notification, reaches the running app's navigation.
enum AppBridge {
	/// Set once by the app at launch.
	static var browser: Browser?
}
