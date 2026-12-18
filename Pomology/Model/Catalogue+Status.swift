import Foundation

extension Catalogue {
	/// Where `device` is in its life on `date`. It reads the same on every screen, widget and Siri answer.
	func status(of device: Device, on date: Date = .now) -> LifecycleStatus {
		LifecycleStatus.of(device, newestOS: LifecycleStatus.newestOS(in: systems, on: date), on: date)
	}
}
