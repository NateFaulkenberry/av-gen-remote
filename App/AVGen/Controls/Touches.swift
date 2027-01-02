import SwiftUI

/// A finger that goes sideways. Up and down still scrolls the page under it.
struct SidewaysPan: UIGestureRecognizerRepresentable {
    let isOn: Bool
    let began: () -> Void
    /// Points from where it began.
    let moved: (CGFloat) -> Void
    /// Also when the system takes the touch away.
    let ended: () -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let speed = pan.velocity(in: pan.view)
            return abs(speed.x) > abs(speed.y)
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        pan.isEnabled = isOn
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) { if pan.isEnabled != isOn { pan.isEnabled = isOn } }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        switch pan.state {
        case .began:
            // The way until it was clear that it goes sideways doesn't count, so nothing jumps.
            pan.setTranslation(.zero, in: pan.view)
            began()
        case .changed: moved(pan.translation(in: pan.view).x)
        case .ended, .cancelled, .failed: ended()
        default: break
        }
    }
}

/// Down when the finger touches, up when it lifts. Up as well when the finger turns out to scroll the page.
struct HoldTouch: UIGestureRecognizerRepresentable {
    let isOn: Bool
    /// The page stands still once the finger has rested for a moment, because no finger stays on one point.
    var stillsThePage = false
    /// Of the button. A finger that leaves it lets go.
    var size = CGSize.zero
    let down: () -> Void, up: () -> Void

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private var still: Task<Void, Never>?
        private var stopped: [UIScrollView] = []
        /// Under the finger when it touched.
        private var pages: [UIScrollView] = []
        /// In the window, because the page may move under the finger.
        private var start = CGPoint.zero
        private var rests = false

        var isScrolling: Bool { pages.contains(where: \.isDragging) }

        /// SwiftUI puts the recognizer on the whole screen, so the pages aren't above its view. They are above what was touched.
        func findPages(_ press: UIGestureRecognizer) {
            let touched = press.view?.hitTest(press.location(in: press.view), with: nil)
            pages = sequence(first: touched, next: { $0?.superview }).compactMap { $0 as? UIScrollView }
        }

        func hold(from point: CGPoint) {
            start = point
            rests = false
            still = Task {
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled else { return }
                rests = true
                stopped = pages.filter { !$0.isDragging && $0.panGestureRecognizer.isEnabled }
                for page in stopped { page.panGestureRecognizer.isEnabled = false }
            }
        }

        /// Moved before it rested: a swipe. The page itself says so only after this, and not at all once the finger is still.
        func swiped(to point: CGPoint) -> Bool { !rests && hypot(point.x - start.x, point.y - start.y) > 10 }

        /// The button may be gone before the finger lifts, and then nobody says that it lifted.
        isolated deinit { letGo() }

        func letGo() {
            still?.cancel()
            for page in stopped { page.panGestureRecognizer.isEnabled = true }
            stopped = []
        }

        func gestureRecognizer(_: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith _: UIGestureRecognizer) -> Bool { true }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        press.minimumPressDuration = 0
        press.delegate = context.coordinator
        press.isEnabled = isOn
        return press
    }

    func updateUIGestureRecognizer(_ press: UILongPressGestureRecognizer, context: Context) { if press.isEnabled != isOn { press.isEnabled = isOn } }

    func handleUIGestureRecognizerAction(_ press: UILongPressGestureRecognizer, context: Context) {
        switch press.state {
        case .began:
            context.coordinator.findPages(press)
            if stillsThePage { context.coordinator.hold(from: press.location(in: nil)) }
            down()
        case .changed:
            let left = stillsThePage && (context.coordinator.swiped(to: press.location(in: nil)) || !isOver(context.converter.localLocation))
            if left || context.coordinator.isScrolling {
                context.coordinator.letGo()
                up()
            }
        case .ended, .cancelled, .failed:
            context.coordinator.letGo()
            up()
        default: break
        }
    }

    /// Over the button, or next to it: a finger is broad.
    private func isOver(_ point: CGPoint) -> Bool {
        CGRect(origin: .zero, size: size).insetBy(dx: -24, dy: -24).contains(point)
    }
}
