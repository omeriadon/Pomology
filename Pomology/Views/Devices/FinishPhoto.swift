import SwiftUI

/// A photo, which swaps to another finish when `finish` changes.
///
/// Two photos trade places. The hidden one takes the new finish, then they cross over, so a swap never replaces a view.
struct FinishPhoto<Photo: View>: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var photoA: Finish?
	@State private var photoB: Finish?
	@State private var showsA = true
	let finish: Finish?
	let photo: (Finish?) -> Photo

	init(finish: Finish?, @ViewBuilder photo: @escaping (Finish?) -> Photo) {
		self.finish = finish
		self.photo = photo
		_photoA = State(initialValue: finish)
		_photoB = State(initialValue: finish)
	}

	var body: some View {
		ZStack {
			layer(photoA, isVisible: showsA)
			layer(photoB, isVisible: !showsA)
		}
		.onChange(of: finish) { _, finish in
			if showsA {
				photoB = finish
			} else {
				photoA = finish
			}
			withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.62)) {
				showsA.toggle()
			}
		}
	}

	private func layer(_ finish: Finish?, isVisible: Bool) -> some View {
		photo(finish)
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.scaleEffect(isVisible || reduceMotion ? 1 : 0.88)
			.blur(radius: isVisible || reduceMotion ? 0 : 10)
			.opacity(isVisible ? 1 : 0)
			.accessibilityHidden(!isVisible)
	}
}

extension FinishPhoto where Photo == DevicePhoto {
	init(device: Device, finish: Finish?) {
		self.init(finish: finish) { DevicePhoto(device: device, finish: $0) }
	}
}
