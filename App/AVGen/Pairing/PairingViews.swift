import RemoteCore
import SwiftUI

struct NoMacView: View {
    let model: MacsModel
    /// The bars are there only while they dance. After that the page has the letters alone (K27).
    let logoBars: Logo.Bars

    var body: some View {
        CenteredPage {
            Logo(bars: logoBars)
            PageTitle("No Mac yet")
            Button { model.add(by: .camera) } label: { Label("Scan the code", systemImage: "qrcode") }.buttonStyle(.avgenPrimary).centerButtonWidth()
            Button("Paste the code") { model.add(by: .clipboard) }.buttonStyle(.avgen).centerButtonWidth()
        }
    }
}

/// Asked before the camera opens, so that the code's two minutes don't run while the person types.
struct NameView: View {
    @Bindable var model: MacsModel
    @FocusState private var isTyping: Bool

    var body: some View {
        CenteredPage {
            PageTitle(model.kind == .ipad ? "Name this iPad" : "Name this iPhone")
            VStack(spacing: AVGenSpace.group) {
                TextField("Name", text: $model.typedName)
                    .focused($isTyping).submitLabel(.continue).onSubmit(model.nameGiven)
                    .padding(.horizontal, AVGenSpace.inset).frame(minHeight: AVGenSpace.touch)
                    .background(Color.avgen.control, in: field).overlay { field.stroke(Color.avgen.border) }
                Text("The Mac shows this name.").font(.avgen.caption).multilineTextAlignment(.center).foregroundStyle(Color.avgen.textMuted)
            }
            Button("Continue", action: model.nameGiven).buttonStyle(.avgenPrimary)
        }
    }

    private var field: RoundedRectangle { RoundedRectangle(cornerRadius: AVGenRadius.button) }
}

struct ScanView: View {
    let model: MacsModel
    @State private var torch = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraPicture(torch: torch, found: model.read).ignoresSafeArea().accessibilityHidden(true)
            VStack(spacing: 0) {
                HStack {
                    Button("Cancel", action: model.cancel).buttonStyle(.avgen).fixedSize()
                    Spacer()
                    if CameraPicture.hasTorch {
                        Button { torch.toggle() } label: { Image(systemName: torch ? "flashlight.on.fill" : "flashlight.off.fill") }
                            .buttonStyle(.avgen).frame(width: 52).accessibilityLabel("Light").accessibilityValue(torch ? "On" : "Off")
                    }
                }
                Spacer()
                RoundedRectangle(cornerRadius: 28).stroke(.white, lineWidth: 3).aspectRatio(1, contentMode: .fit).frame(maxWidth: 270).accessibilityHidden(true)
                PageTitle("Scan the code on the Mac").foregroundStyle(.white).padding(.top, 2 * AVGenSpace.section)
                Spacer()
                Button("Paste the code", action: model.paste).buttonStyle(.avgen).fixedSize()
            }
            .padding(AVGenSpace.section)
        }
        // The camera's picture is dark in both modes, as drawn.
        .environment(\.colorScheme, .dark)
    }
}

struct WaitView: View {
    let text: String
    let cancel: () -> Void

    var body: some View {
        CenteredPage {
            ProgressView().controlSize(.large).tint(Color.avgen.textMuted).accessibilityHidden(true)
            PageTitle(text)
            Button("Cancel", action: cancel).buttonStyle(.avgen).centerButtonWidth()
        }
    }
}
