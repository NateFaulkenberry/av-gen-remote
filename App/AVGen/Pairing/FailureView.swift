import RemoteCore
import SwiftUI

/// One mark, one sentence, one button. Which ones: the table in `Failure`.
struct FailureView: View {
    let model: MacsModel
    let failure: Failure
    let until: Date?
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            if failure.extra == .otherMacs, let name = model.targetName { TitleBar(text: name) }
            CenteredPage {
                Image(systemName: symbol).font(.system(size: 40)).foregroundStyle(Color.avgen.textMuted).accessibilityHidden(true)
                if let until {
                    TimelineView(.periodic(from: .now, by: 1)) { time in page(secondsLeft: max(0, Int(until.timeIntervalSince(time.date).rounded(.up)))) }
                } else {
                    page(secondsLeft: 0)
                }
            }
        }
    }

    private func page(secondsLeft: Int) -> some View {
        VStack(spacing: AVGenSpace.section) {
            PageTitle(failure.sentence(secondsLeft: secondsLeft))
            if let detail = failure.detail { Text(detail).foregroundStyle(Color.avgen.textMuted) }
            Button(action: press) {
                switch failure.button {
                case .scanNew: Label("Scan a new code", systemImage: "qrcode")
                case .scanAgain: Label("Scan again", systemImage: "qrcode")
                case .tryAgain: Text("Try again")
                case .connect: Text("Connect")
                case .openSettings: Text("Open Settings")
                }
            }
            // Drawn so: after a "no" at the Mac, scanning again isn't the one thing to do.
            .buttonStyle(AVGenButton(fill: failure.mark == .bad ? nil : .avgen.primary)).centerButtonWidth().disabled(secondsLeft > 0)
            switch failure.extra {
            case .otherMacs: Button("Other Macs", action: model.cancel).foregroundStyle(Color.avgen.textMuted).frame(minHeight: AVGenSpace.touch)
            case .pasteCode: Button("Paste the code", action: model.paste).buttonStyle(.avgen).centerButtonWidth()
            case nil: EmptyView()
            }
        }
    }

    private func press() {
        if failure.button == .openSettings, let settings = URL(string: UIApplication.openSettingsURLString) { openURL(settings) }
        model.press(failure.button)
    }

    private var symbol: String {
        switch failure.mark {
        case .clock: "clock"
        case .warning: "exclamationmark.triangle"
        case .bad: "xmark.circle"
        case .notAllowed: "nosign"
        case .unplugged: "powerplug"
        }
    }
}
