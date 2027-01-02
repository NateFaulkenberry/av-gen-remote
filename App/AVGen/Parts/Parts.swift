import RemoteCore
import SwiftUI

/// A button as the screens have it. At most one primary button on a screen.
struct AVGenButton: ButtonStyle {
    /// The color of a button that stands out.
    var fill: Color?
    var height = AVGenSpace.touch
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(fill != nil ? .avgen.bodyStrong : .avgen.body)
            .foregroundStyle(fill != nil ? Color.avgen.onPrimary : isEnabled ? Color.avgen.text : Color.avgen.textDisabled)
            .multilineTextAlignment(.center)
            .padding(.horizontal, AVGenSpace.card)
            .padding(.vertical, AVGenSpace.group)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(configuration.isPressed ? Color.avgen.active : fill ?? Color.avgen.raised, in: shape)
            .overlay { if fill == nil { shape.stroke(Color.avgen.border) } }
            .opacity(fill != nil && !isEnabled ? 0.5 : 1)
            .contentShape(shape)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: AVGenRadius.button) }
}

extension ButtonStyle where Self == AVGenButton {
    static var avgen: AVGenButton { AVGenButton() }
    static var avgenPrimary: AVGenButton { AVGenButton(fill: .avgen.primary) }
    static var avgenDanger: AVGenButton { AVGenButton(fill: .avgen.danger) }
}

extension View {
    /// The width that the screens draw for a button in the middle. It grows with the text, so that no word is broken.
    func centerButtonWidth() -> some View { modifier(CenterButtonWidth()) }
}

private struct CenterButtonWidth: ViewModifier {
    @ScaledMetric(relativeTo: .body) private var width = 210.0
    func body(content: Content) -> some View { content.frame(maxWidth: width) }
}

/// Something in the middle of the screen. It scrolls when the text is too large for it.
struct CenteredPage<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { space in
            ScrollView {
                VStack(spacing: AVGenSpace.section) { content }
                    .padding(AVGenSpace.section)
                    .frame(maxWidth: 420)
                    .frame(maxWidth: .infinity, minHeight: space.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

struct PageTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.avgen.title).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
    }
}

/// The Mac's name over a line, as on the list and on two of the failure screens.
struct TitleBar: View {
    let text: String
    var body: some View {
        VStack(spacing: 0) {
            Text(text).font(.avgen.title).accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, AVGenSpace.section).padding(.vertical, AVGenSpace.inset)
            Rectangle().fill(Color.avgen.line).frame(height: 1)
        }
    }
}

/// How the Mac is reached, with a dot. The word says it too, so the color never stands alone.
struct LinkLabel: View {
    let link: LinkKind?
    var liveness = MacsModel.Liveness.live

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(liveness == .live ? Color.avgen.success : Color.avgen.warning).frame(width: 8, height: 8)
            if let symbol { Image(systemName: symbol) }
            Text(name ?? "Connected")
        }
        .font(.avgen.caption).foregroundStyle(Color.avgen.textMuted)
        .accessibilityElement(children: .ignore).accessibilityLabel([said, name].compactMap(\.self).joined(separator: ", "))
    }

    private var said: String {
        switch liveness {
        case .live: "Connected"
        case .busy: "Busy"
        case .lost: "Reconnecting"
        }
    }

    private var name: String? {
        switch link {
        case .wifi: "Wi-Fi"
        case .cable: "Cable"
        case .bluetooth: "Bluetooth"
        // Only from a stand-in on the same Mac (kit issue K19).
        case .local: "Local"
        case nil: nil
        }
    }

    private var symbol: String? {
        switch link {
        case .wifi: "wifi"
        case .cable: "cable.connector"
        case .bluetooth: "wave.3.right"
        case .local: "desktopcomputer"
        case nil: nil
        }
    }
}
