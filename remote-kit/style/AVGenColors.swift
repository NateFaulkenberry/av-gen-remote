// Made from AV Gen's own values by the kit's script. Do not change it by hand.
import SwiftUI
import UIKit

public extension Color {
    enum avgen {
        /// Behind everything.
        public static let ground = pair(0x0e1014, 1, 0xe2e5ea, 1)
        /// The screen.
        public static let panel = pair(0x13161b, 1, 0xf0f2f5, 1)
        /// A strip on the screen.
        public static let lane = pair(0x181c23, 1, 0xe7eaef, 1)
        /// A plain button; something lifted.
        public static let raised = pair(0x262c37, 1, 0xfafbfd, 1)
        /// A text field.
        public static let control = pair(0x2e3542, 1, 0xffffff, 1)
        /// Edge of a button or field.
        public static let border = pair(0x464e5e, 1, 0x969eab, 1)
        /// Edge that must be seen.
        public static let borderStrong = pair(0x788498, 0.922, 0x5c6676, 0.922)
        /// Words.
        public static let text = pair(0xe6eaf2, 1, 0x181c24, 1)
        /// Second-rank words, units, times.
        public static let textMuted = pair(0x969faf, 1, 0x5a6270, 1)
        /// Words of something that can't be used.
        public static let textDisabled = pair(0x7a8292, 1, 0x787f8c, 1)
        /// A pressed row.
        public static let hover = pair(0x343c4a, 1, 0xd6dde7, 1)
        /// The chosen row.
        public static let selected = pair(0x2a4e7e, 1, 0xb2cbeb, 1)
        /// A button while it is pressed.
        public static let active = pair(0x3868a8, 1, 0x8cb2e2, 1)
        /// Behind the project that is open.
        public static let playing = pair(0x527aac, 0.18, 0x5e8cc8, 0.157)
        /// The one button that goes on with the work.
        public static let primary = pair(0x3c70b4, 1, 0x1e6ac8, 1)
        /// Words on primary.
        public static let onPrimary = pair(0xffffff, 1, 0xffffff, 1)
        /// The top bar.
        public static let bar = pair(0x0e1014, 1, 0xfafbfd, 1)
        /// A card.
        public static let card = pair(0x181c23, 1, 0xfafbfd, 1)
        /// Lines in and around a card.
        public static let line = pair(0x262c37, 1, 0xd7dce4, 1)
        /// The empty part of a slider or meter; a switch that is off.
        public static let track = pair(0x2e3542, 1, 0xd7dce4, 1)
        /// A sheet.
        public static let dialog = pair(0x191d25, 1, 0xf0f2f5, 1)
        /// A card in a sheet.
        public static let dialogCard = pair(0x1f242e, 1, 0xffffff, 1)
        /// The tab that is open.
        public static let picked = pair(0x2c4f80, 1, 0xdbe8fa, 1)
        /// Words on picked.
        public static let onPicked = pair(0xffffff, 1, 0x134f99, 1)
        /// A button that stops the show or removes something.
        public static let danger = pair(0xc42c30, 1, 0xb8282c, 1)
        /// The filled part of a slider; a link.
        public static let accent = pair(0x529ef5, 1, 0x1e6ac8, 1)
        /// Accent at rest.
        public static let accentMuted = pair(0x3c689e, 1, 0x7aa0d2, 1)
        /// Something is being worked on.
        public static let processing = pair(0x5ca4ec, 1, 0x2674d0, 1)
        /// A warning mark.
        public static let warning = pair(0xe2a848, 1, 0xa0680a, 1)
        /// A fault mark.
        public static let error = pair(0xe26058, 1, 0xb83630, 1)
        /// Good; connected; a meter.
        public static let success = pair(0x68be80, 1, 0x28783e, 1)
        /// The position in the song.
        public static let playhead = pair(0xffc45c, 1, 0xb06400, 1)
        /// A show is running, and nothing else: the only red fill.
        public static let live = pair(0xc42c30, 1, 0xb8282c, 1)
        /// Not used on the phone.
        public static let draft = pair(0xba96ff, 1, 0x7648c4, 1)
        /// The orchestrator's mark.
        public static let agent = pair(0xb48ae8, 1, 0x7a46b8, 1)
        /// A fill under white words, for the orchestrator.
        public static let agentFill = pair(0x7c52b8, 1, 0x7a46b8, 1)
        /// Not used on the phone.
        public static let art = pair(0xe0a06a, 1, 0x9a5a1c, 1)
        /// Unsaved changes.
        public static let dirty = pair(0xe8b45a, 1, 0xa06408, 1)
        /// Held or paused.
        public static let held = pair(0xa096c8, 1, 0x645896, 1)
        /// Waiting for something outside.
        public static let waiting = pair(0x96a5be, 1, 0x58647c, 1)
        /// The keyboard focus ring.
        public static let focus = pair(0x78b4ff, 1, 0x1e6ac8, 1)
        /// Not used on the phone.
        public static let pen = pair(0xff2424, 1, 0xff2424, 1)
        /// Not used on the phone.
        public static let penOutline = pair(0x0e0e0e, 1, 0x0e0e0e, 1)
        /// A scroll bar.
        public static let scroll = pair(0x262c37, 1, 0xb2b9c5, 1)

        private static func pair(_ dark: UInt32, _ darkAlpha: CGFloat, _ light: UInt32, _ lightAlpha: CGFloat) -> Color {
            func c(_ v: UInt32, _ a: CGFloat) -> UIColor {
                UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: a)
            }
            return Color(uiColor: UIColor { $0.userInterfaceStyle == .light ? c(light, lightAlpha) : c(dark, darkAlpha) })
        }
    }
}
