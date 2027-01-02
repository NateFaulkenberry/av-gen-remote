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
    let down: () -> Void, up: () -> Void

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        /// Under the finger when it touched.
        private var pages: [UIScrollView] = []

        var isScrolling: Bool { pages.contains(where: \.isDragging) }

        /// SwiftUI puts the recognizer on the whole screen, so the pages aren't above its view. They are above what was touched.
        func findPages(_ press: UIGestureRecognizer) {
            let touched = press.view?.hitTest(press.location(in: press.view), with: nil)
            pages = sequence(first: touched, next: { $0?.superview }).compactMap { $0 as? UIScrollView }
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
            down()
        case .changed: if context.coordinator.isScrolling { up() }
        case .ended, .cancelled, .failed: up()
        default: break
        }
    }
}
