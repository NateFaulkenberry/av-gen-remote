import SwiftUI

/// The logo, 210 points wide as on the screens. When the app starts, its bars dance for a moment and come to rest as they are drawn.
struct Logo: View {
    /// `sunk`: not to be seen, but their place is kept. `gone`: the page has their place, and only the letters are left.
    enum Bars { case dancing, sunk, gone }

    let bars: Bars
    /// How long they dance, in seconds.
    static let length = 1.5
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(paused: bars != .dancing)) { time in
            // The file is 640 by 226 with empty sides: the picture in its middle is 494 wide.
            Image(.logo).resizable()
                .mask { LogoBars(time: bars == .dancing ? time.date.timeIntervalSince(start) / Self.length : 1, shown: bars == .dancing ? 1 : 0) }
                .frame(width: 210 * 640 / 494, height: 210 * 226 / 494)
                // The letters and their outline end at 126 of 226.
                .frame(width: 210, height: 210 * (bars == .gone ? 126 : 226) / 494, alignment: .top)
        }
        // Without this VoiceOver frames the whole file, with its empty sides and the bars.
        .contentShape(.accessibility, .rect)
        .accessibilityElement().accessibilityLabel("AV Gen").accessibilityAddTraits(.isImage)
    }
}

/// The dancing logo over a page that has none. Only at a fresh start, never when the person comes back to the app, so that it
/// can't cover the controls in a show. A tap ends it.
struct OpeningView: View {
    let done: () -> Void

    var body: some View {
        Logo(bars: .dancing)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.avgen.panel.ignoresSafeArea())
            .contentShape(.rect)
            .onTapGesture(perform: done)
            .accessibilityHidden(true)
    }
}

/// What can be seen of the logo: the letters, and each bar up to its height of the moment. So the logo itself stays the kit's file.
private struct LogoBars: Shape {
    /// 0 at the start, 1 at rest.
    let time: Double
    /// How much is left of the bars. 1: all, 0: nothing.
    var shown: Double

    var animatableData: Double {
        get { shown }
        set { shown = newValue }
    }

    /// The heights of the bars in the logo's file, from left to right. Each stands on y 214 and is 10 from the next.
    private static let heights: [Double] = [
        13.5, 34.9, 14, 36.5, 32.6, 44.3, 30.7, 14.6, 32.2, 28.3, 51.5, 17.6, 18.9, 15.5, 48.3, 27.9,
        39.9, 18.8, 24.6, 39.8, 34.9, 43, 17.2, 25, 14.8, 53.8, 20.9, 28.6, 17.2, 37.7, 40.3, 37.1,
        29.8, 15.4, 38.8, 20.9, 51.2, 15, 14.2, 21.1, 47.9, 35, 32.8, 15.7, 25.2, 46.4,
    ]

    func path(in rect: CGRect) -> Path {
        // The file's view box begins at -4, -4 and is 494 by 226.
        let scale = rect.height / 226, left = (rect.width - 494 * scale) / 2
        var path = Path(CGRect(x: 0, y: 0, width: rect.width, height: 154 * scale))
        guard shown > 0 else { return path }
        for (index, height) in Self.heights.enumerated() {
            // A little more than the bar on every side, so that nothing is cut off at rest.
            let seen = height * level(index) * shown + 1
            path.addRect(CGRect(x: left + (Double(index) * 10 + 4.5) * scale, y: (218 - seen) * scale, width: 9 * scale, height: (seen + 1) * scale))
        }
        return path
    }

    /// How much of a bar is seen, 0 to 1. Neighbors move at different speeds, and all of them less and less.
    private func level(_ index: Int) -> Double {
        let time = min(max(time, 0), 1), speed = 2.2 + 0.5 * Double(index * 7 % 5)
        let swing = 0.5 + 0.5 * cos(2 * .pi * speed * time + Double(index) * 0.9)
        return 1 - 0.85 * swing * (1 - time)
    }
}
