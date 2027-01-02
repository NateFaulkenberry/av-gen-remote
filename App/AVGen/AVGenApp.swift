import RemoteCore
import SwiftUI

@main
struct AVGenApp: App {
    @State private var model = MacsModel(
        kind: UIDevice.current.userInterfaceIdiom == .pad ? .ipad : .iphone, opener: Handshake(keys: DeviceKeys(), finder: BonjourFinder()), vault: KeychainVault(), camera: DeviceCamera(), face: DeviceFace(),
        clipboard: Self.clipboard
    )
    @Environment(\.scenePhase) private var phase

    init() {
        #if DEBUG
            // For UI tests: as on the first day.
            if ProcessInfo.processInfo.environment["AVGEN_FORGET_ALL"] != nil { try? KeychainVault().save(Kept()) }
        #endif
    }

    /// The system asks the person before it gives text that another app copied.
    private static func clipboard() -> String? {
        #if DEBUG
            // For UI tests: the simulator can't show that question and refuses at once.
            if let text = ProcessInfo.processInfo.environment["AVGEN_CLIPBOARD"] { return text }
        #endif
        return UIPasteboard.general.string
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
            #if DEBUG
                // For UI tests: dark without the rest of the simulator.
                .preferredColorScheme(ProcessInfo.processInfo.environment["AVGEN_DARK"] == nil ? nil : .dark)
            #endif
                .onChange(of: phase, initial: true) { _, new in
                    switch new {
                    case .active: model.becameActive()
                    case .inactive: model.becameInactive()
                    case .background: model.wentToBackground()
                    default: break
                    }
                }
        }
    }
}

struct RootView: View {
    private enum Opening { case onPage, sinking, overPage, over }

    let model: MacsModel
    /// Where the logo's bars dance. Nil: the app hasn't looked yet whether it knows a Mac, and shows nothing.
    @State private var opening: Opening?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        Group {
            switch model.page {
            case .start: if opening != nil { NoMacView(model: model, logoBars: opening == .onPage ? .dancing : opening == .sinking ? .sunk : .gone) }
            case .list: MacListView(model: model)
            case .naming: NameView(model: model)
            case .scanning: ScanView(model: model)
            case .connecting(let mac): WaitView(text: "Connecting to \(mac.isEmpty ? "the Mac" : mac)", cancel: model.cancel)
            case .waitingForAllow(let mac): WaitView(text: "Choose Allow on \(mac.isEmpty ? "the Mac" : mac)", cancel: model.cancel)
            case .failed(let failure, let until): FailureView(model: model, failure: failure, until: until)
            case .open: ConnectedView(model: model)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.avgen.panel.ignoresSafeArea())
        .font(.avgen.body)
        .foregroundStyle(Color.avgen.text)
        .accessibilityHidden(opening == .overPage)
        .overlay { if opening == .overPage { OpeningView(done: endOpening).transition(.opacity) } }
        .task {
            guard opening == nil else { return }
            model.start()
            if reduceMotion || voiceOver { opening = .over; return }
            opening = model.page == .start ? .onPage : .overPage
            try? await Task.sleep(for: .seconds(Logo.length + 0.15))
            endOpening()
        }
    }

    private func endOpening() {
        guard opening == .onPage else { return withAnimation(.easeOut(duration: 0.2)) { opening = .over } }
        // One after the other, so that nothing slides over the bars.
        withAnimation(.easeIn(duration: 0.25)) { opening = .sinking } completion: {
            withAnimation(.easeInOut(duration: 0.3)) { opening = .over }
        }
    }
}
