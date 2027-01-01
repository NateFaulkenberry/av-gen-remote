// Made from AV Gen's own values by the kit's script. Do not change it by hand.
// Add the three font files to the app and name them in Info.plist under UIAppFonts.
import SwiftUI

public extension Font {
    enum avgen {
        /// Notes, times, units, the line under a value. 15 pt, grows with the text size set on the phone.
        public static let caption = Font.custom("Inter-Regular", size: 15, relativeTo: .subheadline)
        /// Everything else. 17 pt, grows with the text size set on the phone.
        public static let body = Font.custom("Inter-Regular", size: 17, relativeTo: .body)
        /// Names, headings of a card, the main button. 17 pt, grows with the text size set on the phone.
        public static let bodyStrong = Font.custom("Inter-SemiBold", size: 17, relativeTo: .body)
        /// The title of a screen or sheet. 20 pt, grows with the text size set on the phone.
        public static let title = Font.custom("Inter-SemiBold", size: 20, relativeTo: .title3)
        /// The few numbers read from a distance. 26 pt, grows with the text size set on the phone.
        public static let figure = Font.custom("Inter-SemiBold", size: 26, relativeTo: .title)
        /// Values, positions, clocks. 16 pt, grows with the text size set on the phone.
        public static let value = Font.custom("JetBrainsMono-Regular", size: 16, relativeTo: .callout)
    }
}

public enum AVGenSpace {
    public static let grid: CGFloat = 4
    public static let group: CGFloat = 8
    public static let inset: CGFloat = 12
    public static let card: CGFloat = 16
    public static let section: CGFloat = 20
    public static let touch: CGFloat = 44
}

public enum AVGenRadius {
    public static let mark: CGFloat = 2
    public static let button: CGFloat = 8
    public static let card: CGFloat = 10
    public static let sheetCard: CGFloat = 6
}
