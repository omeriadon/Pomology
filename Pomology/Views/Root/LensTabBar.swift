#if os(iOS)
	import UIKit

	/// One button in the tab bar.
	struct LensTabBarItem {
		let id: String
		let title: String
		let image: UIImage?
		var isEnabled = true
	}

	/// The app's own tab bar: a glass circle, a glass capsule of tabs and another glass circle.
	///
	/// It's UIKit, so gestures can be added to it without fighting SwiftUI's. The selection is UIKit's private liquid lens,
	/// the same view the system's bar uses. It isn't App Store safe.
	final class LensTabBar: UIView {
		static let height: CGFloat = 62
		/// How small the middle shape gets once condensed. The bar's own frame never changes, so the room for it doesn't either.
		private static let condensedScale: CGFloat = 0.62
		/// How far the side shapes drop as they leave, on top of sliding off to the side.
		private static let sideDrop: CGFloat = 70
		private static let spacing: CGFloat = 8

		/// Whether the bar is condensed, for a page scrolled down.
		private(set) var isCondensed = false

		/// A button was picked, by a tap or by letting go of a drag over it.
		var onSelect: ((String) -> Void)?
		/// A finger went down on the bar, which is when it opens back up.
		var onTouchDown: (() -> Void)?

		private let container = UIVisualEffectView()
		/// Only the middle shape has the lens. The two side buttons take a tint instead.
		private let leading = LensGroup(hasLens: false)
		private let middle = LensGroup(hasLens: true)
		private let trailing = LensGroup(hasLens: false)

		override init(frame: CGRect) {
			super.init(frame: frame)
			let effect = UIGlassContainerEffect()
			// Small enough that the three shapes stay apart.
			effect.spacing = 0
			container.effect = effect
			addSubview(container)
			for group in [leading, middle, trailing] {
				container.contentView.addSubview(group)
				group.onSelect = { [weak self] in self?.onSelect?($0) }
				group.onTouchDown = { [weak self] in self?.onTouchDown?() }
			}
			addInteraction(UILargeContentViewerInteraction())
		}

		@available(*, unavailable)
		required init?(coder _: NSCoder) {
			fatalError("init(coder:) is unavailable")
		}

		func update(leading first: LensTabBarItem, middle tabs: [LensTabBarItem], trailing last: LensTabBarItem, selected: String?, animated: Bool) {
			leading.update([first], selected: selected, animated: animated)
			middle.update(tabs, selected: selected, animated: animated)
			// All is never the selection, so it never takes the tint.
			trailing.update([last], selected: nil, animated: animated)
		}

		/// Condenses the middle shape, and sends the two side shapes off the screen, or brings them all back. Inside an
		/// animation block, it animates.
		func setCondensed(_ condensed: Bool, animated: Bool) {
			guard condensed != isCondensed else { return }
			isCondensed = condensed
			let apply = {
				self.middle.setCondensed(condensed)
				self.setNeedsLayout()
				self.layoutIfNeeded()
			}
			if animated, window != nil {
				UIView.animate(springDuration: 0.4, bounce: 0.1, options: [.beginFromCurrentState, .allowUserInteraction], animations: apply)
			} else {
				apply()
			}
		}

		/// The image of one button, for one that's animated frame by frame.
		func setImage(_ image: UIImage, for id: String) {
			for group in [leading, middle, trailing] {
				group.setImage(image, for: id)
			}
		}

		override func layoutSubviews() {
			super.layoutSubviews()
			container.frame = bounds
			let side = bounds.height
			// Bounds and centre, not frame, so a shape can keep its transform while it's laid out.
			let rests = [
				CGRect(x: 0, y: 0, width: side, height: side),
				CGRect(x: side + Self.spacing, y: 0, width: max(bounds.width - 2 * (side + Self.spacing), 0), height: side),
				CGRect(x: bounds.width - side, y: 0, width: side, height: side),
			]
			for (index, group) in [leading, middle, trailing].enumerated() {
				let rest = rests[index]
				group.bounds = CGRect(origin: .zero, size: rest.size)
				group.center = CGPoint(x: rest.midX, y: rest.midY)
				group.transform = condensedTransform(at: index, rest: rest)
			}
		}

		/// The transform for one shape. The middle shrinks onto the bar's bottom edge. The sides shrink and drop off
		/// diagonally, out past the screen's edges.
		private func condensedTransform(at index: Int, rest: CGRect) -> CGAffineTransform {
			guard isCondensed else { return .identity }
			if index == 1 {
				return scaled(rest, by: Self.condensedScale, about: CGPoint(x: rest.midX, y: rest.maxY), offset: .zero)
			}
			// Where the bar's edges are on the screen, so a side shape clears them whatever the safe area.
			let barLeft = window == nil ? 0 : convert(.zero, to: nil).x
			let screenWidth = window?.bounds.width ?? bounds.width
			let barRight = barLeft + bounds.width
			let clear = rest.width + 12
			let dx = index == 0 ? -(barLeft + clear) : (screenWidth - barRight) + clear
			return scaled(rest, by: 0.5, about: CGPoint(x: rest.midX, y: rest.midY), offset: CGVector(dx: dx, dy: Self.sideDrop))
		}

		/// Scales a shape about a point, then moves it by an offset. The point and offset are in this view's coordinates.
		private func scaled(_ rest: CGRect, by scale: CGFloat, about anchor: CGPoint, offset: CGVector) -> CGAffineTransform {
			// Transforms move a view about its centre, so the anchor is measured from there.
			let fromCentre = CGPoint(x: anchor.x - rest.midX, y: anchor.y - rest.midY)
			return CGAffineTransform(
				a: scale, b: 0, c: 0, d: scale,
				tx: (1 - scale) * fromCentre.x + offset.dx,
				ty: (1 - scale) * fromCentre.y + offset.dy
			)
		}

		/// Touches between the shapes go through to the page. A lifted lens sits above the shapes, so it can't block them.
		override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
			for group in [leading, middle, trailing] where group.frame.contains(point) {
				return group.hitTest(convert(point, to: group), with: event)
			}
			return nil
		}
	}

	/// One glass shape with a row of buttons and a lens over the selected one.
	///
	/// The buttons are drawn twice: plain, and tinted. The lens shows the tinted copy and punches the plain one out from
	/// under itself, so a button takes the tint exactly as far as the lens covers it.
	private final class LensGroup: UIView, UIGestureRecognizerDelegate {
		/// The gap between the glass and its buttons. Condensed, the whole shape is scaled down, so the gap is wider in
		/// points here to still read as a gap once it's small.
		private var inset: CGFloat { isCondensed ? 6.5 : 4 }
		private var isCondensed = false

		var onSelect: ((String) -> Void)?
		/// A finger went down on the shape.
		var onTouchDown: (() -> Void)?

		/// The title's font, which is the tinted copy's, so the widest a title gets is measured.
		private static let labelFont = UIFont.systemFont(ofSize: 10, weight: .semibold)
		/// Room either side of a title, inside its button.
		private static let labelPadding: CGFloat = 6

		/// Whether this shape has the lens. Without it, the shape's glass takes a tint while its button is selected.
		private let hasLens: Bool

		private let glass = UIVisualEffectView()
		private let plain = UIView()
		private let tinted = UIView()
		private lazy var lens = Lens()
		private var items: [LensTabBarItem] = []
		private var selected: String?
		/// The button under the finger, while one is down.
		private var tracked: Int?

		init(hasLens: Bool) {
			self.hasLens = hasLens
			super.init(frame: .zero)
			glass.effect = makeGlass(tinted: false)
			glass.cornerConfiguration = .capsule()
			addSubview(glass)

			plain.isUserInteractionEnabled = false
			glass.contentView.addSubview(plain)
			if hasLens {
				tinted.isUserInteractionEnabled = false
				tinted.accessibilityElementsHidden = true
				glass.contentView.addSubview(tinted)
				glass.contentView.addSubview(lens.view)
				// Lifted, the lens moves out here, where the glass can't clip it.
				lens.connect(liftedContainer: self, tinted: tinted, plain: plain)
			}

			let press = UILongPressGestureRecognizer(target: self, action: #selector(pressed(_:)))
			press.minimumPressDuration = 0
			press.allowableMovement = .greatestFiniteMagnitude
			press.cancelsTouchesInView = false
			press.delegate = self
			addGestureRecognizer(press)
		}

		@available(*, unavailable)
		required init?(coder _: NSCoder) {
			fatalError("init(coder:) is unavailable")
		}

		/// The glass reacts to the same touch.
		func gestureRecognizer(_: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith _: UIGestureRecognizer) -> Bool {
			true
		}

		func update(_ new: [LensTabBarItem], selected newSelection: String?, animated: Bool) {
			let changedItems = new.map(\.id) != items.map(\.id)
			let movedSelection = newSelection != selected
			items = new
			selected = newSelection

			let apply = { self.fill() }
			if changedItems, animated, window != nil {
				UIView.transition(with: glass, duration: 0.3, options: [.transitionCrossDissolve, .allowUserInteraction], animations: apply)
			} else {
				apply()
			}
			setNeedsLayout()
			guard hasLens else {
				setSideTint(isSelected: items.contains { $0.id == newSelection }, animated: animated && movedSelection && window != nil)
				return
			}
			guard movedSelection, animated, window != nil, tracked == nil else { return }
			// A lens that wasn't showing is moved to where it belongs before it fades in, rather than flying in or popping on.
			if lens.view.alpha == 0, let index = items.firstIndex(where: { $0.id == newSelection }) {
				UIView.performWithoutAnimation { lens.move(to: itemFrame(index)) }
			}
			UIView.animate(springDuration: 0.4, bounce: 0.15, options: [.beginFromCurrentState, .allowUserInteraction]) {
				self.layoutIfNeeded()
				self.placeLens()
			}
		}

		/// The glass for a shape. A side button's glass takes a light tint of the label colour while it's selected.
		private func makeGlass(tinted: Bool) -> UIGlassEffect {
			// Condensed, the middle shape turns to regular glass, which holds up better once it's small.
			let effect = UIGlassEffect(style: isCondensed ? .regular : .clear)
			effect.isInteractive = true
			if !hasLens, tinted { effect.tintColor = UIColor.label.withAlphaComponent(0.25) }
			return effect
		}

		private func setSideTint(isSelected: Bool, animated: Bool) {
			let effect = makeGlass(tinted: isSelected)
			if animated {
				UIView.animate(springDuration: 0.4, bounce: 0.1) { self.glass.effect = effect }
			} else {
				glass.effect = effect
			}
		}

		/// Puts the items into both sets of button views, making or removing views to match. A shape without a lens
		/// has only the plain set.
		private func fill() {
			let sets = hasLens ? [(plain, false), (tinted, true)] : [(plain, false)]
			for (content, isTinted) in sets {
				while content.subviews.count > items.count {
					content.subviews.last?.removeFromSuperview()
				}
				while content.subviews.count < items.count {
					content.addSubview(LensTabBarButton(isTinted: isTinted))
				}
				for (index, view) in content.subviews.enumerated() {
					guard let button = view as? LensTabBarButton else { continue }
					let item = items[index]
					button.show(item, showsTitle: items.count > 1, isSelected: item.id == selected)
					button.activate = isTinted ? nil : { [weak self] in self?.onSelect?(item.id) }
				}
			}
		}

		/// Fades the titles out and centres the icons, for a condensed bar.
		func setCondensed(_ condensed: Bool) {
			isCondensed = condensed
			// Set inside the bar's animation block, so the glass changes style along with the shrink.
			glass.effect = makeGlass(tinted: false)
			for content in [plain, tinted] {
				for case let button as LensTabBarButton in content.subviews {
					button.isCondensed = condensed
				}
			}
			setNeedsLayout()
		}

		func setImage(_ image: UIImage, for id: String) {
			guard let index = items.firstIndex(where: { $0.id == id }) else { return }
			for content in [plain, tinted] where content.subviews.indices.contains(index) {
				(content.subviews[index] as? LensTabBarButton)?.imageView.image = image
			}
		}

		/// Each button's frame, left to right. A button is as wide as its title needs, plus padding, and never narrower
		/// than it is tall. Spare room is shared out equally, so short titles stay narrower than long ones.
		private func itemFrames() -> [CGRect] {
			let count = items.count
			guard count > 0 else { return [] }
			let height = max(bounds.height - 2 * inset, 0)
			let available = max(bounds.width - 2 * inset, 0)
			let minimum = height
			let wants = items.map { item -> CGFloat in
				let title = (item.title as NSString).size(withAttributes: [.font: Self.labelFont]).width
				return max(minimum, ceil(title) + 2 * Self.labelPadding)
			}
			let total = wants.reduce(0, +)
			let widths: [CGFloat]
			if total <= available {
				let spare = (available - total) / CGFloat(count)
				widths = wants.map { $0 + spare }
			} else if minimum * CGFloat(count) <= available {
				// Too long for the room: each button keeps its height and the rest is shared by how much each title wants.
				let extra = wants.map { $0 - minimum }
				let extraTotal = extra.reduce(0, +)
				let remaining = available - minimum * CGFloat(count)
				widths = extra.map { minimum + (extraTotal > 0 ? remaining * $0 / extraTotal : remaining / CGFloat(count)) }
			} else {
				// Not even a square each fits, so they're shared out equally.
				widths = Array(repeating: available / CGFloat(count), count: count)
			}
			var x = inset
			var frames: [CGRect] = []
			for width in widths {
				frames.append(CGRect(x: x, y: inset, width: width, height: height))
				x += width
			}
			return frames
		}

		private func itemFrame(_ index: Int) -> CGRect {
			let frames = itemFrames()
			return frames[min(max(index, 0), frames.count - 1)]
		}

		override func layoutSubviews() {
			super.layoutSubviews()
			glass.frame = bounds
			plain.frame = bounds
			tinted.frame = bounds
			let frames = itemFrames()
			for content in [plain, tinted] {
				for (index, button) in content.subviews.enumerated() where frames.indices.contains(index) {
					button.frame = frames[index]
				}
			}
			if hasLens, tracked == nil { placeLens() }
		}

		/// Rests the lens on the selected button, or hides it when the selection is somewhere else.
		private func placeLens() {
			guard hasLens, bounds.width > 0 else { return }
			guard let index = items.firstIndex(where: { $0.id == selected }) else {
				lens.setShown(false)
				return
			}
			lens.setShown(true)
			lens.move(to: itemFrame(index))
		}

		/// Lifts the lens to the finger, carries it along, and picks the button it's let go over.
		@objc private func pressed(_ press: UILongPressGestureRecognizer) {
			if press.state == .began { onTouchDown?() }
			let point = press.location(in: self)
			guard hasLens else {
				// The side buttons are plain buttons: a release over one picks it, and a release anywhere else does nothing.
				if press.state == .ended, bounds.contains(point), let index = index(at: point), items[index].isEnabled {
					onSelect?(items[index].id)
				}
				return
			}
			switch press.state {
				case .began:
					guard let index = index(at: point), items[index].isEnabled else { return }
					tracked = index
					// A hidden lens is put in place and lifted before it shows, so it never appears unlifted.
					if lens.view.alpha == 0 {
						UIView.performWithoutAnimation {
							lens.move(to: itemFrame(index))
							lens.setLifted(true, animated: false)
						}
					}
					lens.setShown(true)
					lens.setLifted(true)
					carryLens(to: point)
				case .changed:
					guard tracked != nil else { return }
					tracked = index(at: point) ?? tracked
					carryLens(to: point)
				case .ended:
					guard tracked != nil else { return }
					tracked = nil
					// Wherever the lens is when the finger lifts, it goes to the nearest enabled button and picks it.
					let frames = itemFrames()
					let lensX = lens.view.frame.midX
					let nearest = frames.indices
						.filter { items[$0].isEnabled }
						.min { abs(frames[$0].midX - lensX) < abs(frames[$1].midX - lensX) }
					let picked = nearest.map { items[$0].id }
					UIView.animate(springDuration: 0.4, bounce: 0.2, options: [.beginFromCurrentState, .allowUserInteraction]) {
						if let nearest {
							self.lens.move(to: frames[nearest])
						} else {
							self.placeLens()
						}
					}
					lens.setLifted(false)
					if let picked {
						onSelect?(picked)
					}
					// Whatever the pick changed, the lens ends up on the selection. A button that isn't selectable, such as
					// one that opens a sheet, lets the lens go.
					Task { @MainActor [weak self] in
						guard let self, tracked == nil else { return }
						UIView.animate(springDuration: 0.4, bounce: 0.15, options: [.beginFromCurrentState, .allowUserInteraction]) {
							self.placeLens()
						}
					}
				case .cancelled, .failed:
					guard tracked != nil else { return }
					tracked = nil
					lens.setLifted(false)
					UIView.animate(springDuration: 0.4, bounce: 0) { self.placeLens() }
				default:
					break
			}
		}

		private func index(at point: CGPoint) -> Int? {
			let frames = itemFrames()
			guard !frames.isEmpty else { return nil }
			return frames.firstIndex { point.x < $0.maxX } ?? frames.count - 1
		}

		/// A lifted lens is bigger than the button, and follows the finger along the row with a little give past the ends.
		private func carryLens(to point: CGPoint) {
			let frames = itemFrames()
			guard let first = frames.first?.midX, let last = frames.last?.midX else { return }
			var x = min(max(point.x, first), last)
			x += (point.x - x) * 0.12
			let width = itemFrame(tracked ?? 0).width
			let size = CGSize(width: width + 14, height: bounds.height + 12)
			UIView.animate(springDuration: 0.3, bounce: 0.2, options: [.beginFromCurrentState, .allowUserInteraction]) {
				self.lens.move(to: CGRect(x: x - size.width / 2, y: self.bounds.midY - size.height / 2, width: size.width, height: size.height))
			}
		}
	}

	/// An icon over its title, or an icon alone.
	private final class LensTabBarButton: UIView {
		let imageView = UIImageView()
		private let label = UILabel()
		private let isTinted: Bool
		var activate: (() -> Void)?
		/// The title fades out and the icon centres. Set inside an animation block, it animates.
		var isCondensed = false {
			didSet {
				label.alpha = isCondensed ? 0 : 1
				setNeedsLayout()
			}
		}

		init(isTinted: Bool) {
			self.isTinted = isTinted
			super.init(frame: .zero)
			imageView.contentMode = .center
			label.textAlignment = .center
			label.font = .systemFont(ofSize: 10, weight: isTinted ? .semibold : .medium)
			// A title shrinks a little to fit, and only then truncates.
			label.adjustsFontSizeToFitWidth = true
			label.minimumScaleFactor = 0.9
			label.lineBreakMode = .byTruncatingTail
			label.baselineAdjustment = .alignCenters
			addSubview(imageView)
			addSubview(label)
		}

		@available(*, unavailable)
		required init?(coder _: NSCoder) {
			fatalError("init(coder:) is unavailable")
		}

		func show(_ item: LensTabBarItem, showsTitle: Bool, isSelected: Bool) {
			imageView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: showsTitle ? 18 : 22, weight: .medium)
			imageView.image = item.image
			label.text = item.title
			label.isHidden = !showsTitle
			let colour: UIColor = isTinted ? tintColor : .label
			imageView.tintColor = colour
			label.textColor = colour
			alpha = item.isEnabled ? 1 : 0.35
			// The tinted copy is only for the lens to show.
			isAccessibilityElement = !isTinted
			accessibilityLabel = item.title
			accessibilityTraits = isSelected ? [.button, .selected] : .button
			if !item.isEnabled { accessibilityTraits.insert(.notEnabled) }
			showsLargeContentViewer = !isTinted
			largeContentTitle = item.title
			largeContentImage = item.image
			setNeedsLayout()
		}

		override func tintColorDidChange() {
			super.tintColorDidChange()
			guard isTinted else { return }
			imageView.tintColor = tintColor
			label.textColor = tintColor
		}

		override func layoutSubviews() {
			super.layoutSubviews()
			if label.isHidden || isCondensed {
				imageView.frame = bounds
			} else {
				imageView.frame = CGRect(x: 0, y: 5, width: bounds.width, height: 29)
				label.frame = CGRect(x: 1, y: 35, width: bounds.width - 2, height: 13)
			}
		}

		override func accessibilityActivate() -> Bool {
			guard let activate else { return false }
			activate()
			return true
		}
	}

	/// UIKit's private `_UILiquidLensView`, reached by name. If a new OS takes it away, a plain pill does the job.
	@MainActor private final class Lens {
		let view: UIView
		private let isLiquid: Bool
		/// Without the liquid lens, this clips the tinted buttons to the pill.
		private let fallbackMask = UIView()
		private var isLifted = false

		init() {
			if let liquid = Self.makeLiquidLens() {
				view = liquid
				isLiquid = true
			} else {
				view = UIView()
				view.backgroundColor = .tertiarySystemFill
				isLiquid = false
			}
			view.isUserInteractionEnabled = false
		}

		/// `alloc` then `initWithRestingBackground:`, which `perform` handles the ownership of.
		private static func makeLiquidLens() -> UIView? {
			let initialiser = NSSelectorFromString("initWithRestingBackground:")
			guard let type = NSClassFromString("_UILiquidLensView") as? UIView.Type,
			      type.instancesRespond(to: initialiser),
			      let allocated = (type as AnyObject).perform(NSSelectorFromString("alloc"))
			else { return nil }
			// `init` consumes what `alloc` returned and hands back an object this code owns.
			return (allocated.takeUnretainedValue() as AnyObject).perform(initialiser, with: nil)?.takeRetainedValue() as? UIView
		}

		func connect(liftedContainer: UIView, tinted: UIView, plain: UIView) {
			guard isLiquid else {
				fallbackMask.backgroundColor = .black
				tinted.mask = fallbackMask
				return
			}
			set("setLiftedContainerView:", liftedContainer)
			set("setLiftedContentView:", tinted)
			set("setOverridePunchoutView:", plain)
			set("setLiftedContentMode:", integer: 1)
			set("setStyle:", integer: 1)
			set("setWarpsContentBelow:", flag: true)
		}

		func setShown(_ shown: Bool) {
			view.alpha = shown ? 1 : 0
			if !isLiquid { fallbackMask.alpha = view.alpha }
		}

		/// Inside an animation block, this animates, and the lens stretches with its speed.
		func move(to frame: CGRect) {
			// Lifted, the lens has moved to the group, whose coordinates are the same as the glass's.
			view.frame = frame
			if isLiquid {
				view.layoutIfNeeded()
				// UIKit leaves the hole in the plain buttons at the origin, so it's moved along with the lens.
				let hole = NSSelectorFromString("liftedContentPunchout")
				if view.responds(to: hole), let punchout = view.perform(hole)?.takeUnretainedValue() as? UIView {
					punchout.frame = frame
					punchout.layoutIfNeeded()
				}
			} else {
				view.layer.cornerRadius = frame.height / 2
				fallbackMask.frame = frame
				fallbackMask.layer.cornerRadius = frame.height / 2
			}
		}

		/// Animated unless Reduce Motion is on, or the caller says not to (a lens that's being shown for the first time).
		func setLifted(_ lifted: Bool, animated: Bool = true) {
			guard lifted != isLifted else { return }
			isLifted = lifted
			guard isLiquid else { return }
			let selector = NSSelectorFromString("setLifted:animated:alongsideAnimations:completion:")
			guard view.responds(to: selector), let implementation = view.method(for: selector) else { return }
			typealias Function = @convention(c) (AnyObject, Selector, Bool, Bool, (@convention(block) () -> Void)?, (@convention(block) (Bool) -> Void)?) -> Void
			let isAnimated = animated && !UIAccessibility.isReduceMotionEnabled
			unsafeBitCast(implementation, to: Function.self)(view, selector, lifted, isAnimated, {}, nil)
		}

		private func set(_ name: String, _ value: UIView) {
			let selector = NSSelectorFromString(name)
			guard view.responds(to: selector) else { return }
			view.perform(selector, with: value)
		}

		private func set(_ name: String, integer value: Int) {
			let selector = NSSelectorFromString(name)
			guard view.responds(to: selector), let implementation = view.method(for: selector) else { return }
			typealias Function = @convention(c) (AnyObject, Selector, Int) -> Void
			unsafeBitCast(implementation, to: Function.self)(view, selector, value)
		}

		private func set(_ name: String, flag value: Bool) {
			let selector = NSSelectorFromString(name)
			guard view.responds(to: selector), let implementation = view.method(for: selector) else { return }
			typealias Function = @convention(c) (AnyObject, Selector, Bool) -> Void
			unsafeBitCast(implementation, to: Function.self)(view, selector, value)
		}
	}
#endif
