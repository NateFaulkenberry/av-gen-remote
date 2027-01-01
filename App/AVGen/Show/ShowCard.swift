import RemoteCore
import SwiftUI

/// The projection and the show: where they are, and the buttons that are held (handoff sections 2.1 and 7.5).
struct ShowCard: View {
    let model: MacsModel
    @Environment(\.dynamicTypeSize) private var textSize

    private var readOut: ReadOut { model.readOut }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Show").font(.avgen.bodyStrong).accessibilityAddTraits(.isHeader).frame(minHeight: AVGenSpace.touch)
            if let projection = readOut.projection {
                line
                row(projection)
                line
            }
            if readOut.can?.contains(.show) == true {
                buttons.padding(.vertical, AVGenSpace.inset)
            } else {
                Text("\"Start and stop the show\" is off. Turn it on for this \(model.kind.name(typed: "")) at the Mac, in Settings, Remote access.")
                    .foregroundStyle(Color.avgen.textMuted).fixedSize(horizontal: false, vertical: true).padding(.vertical, AVGenSpace.inset)
            }
        }
        .padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.grid)
        .frame(maxWidth: .infinity, alignment: .leading).modifier(Card())
        .sheet(isPresented: Binding { model.showStart != nil } set: { if !$0 { model.closeShowStart() } }) { ShowSheet(model: model) }
    }

    private var line: some View { Rectangle().fill(Color.avgen.line).frame(height: 1) }

    private func row(_ projection: ReadOut.Projection) -> some View {
        let display = projection.display ?? "The display"
        let value = !projection.isFound ? "\(display) not found" : projection.isOn ? display : "Off"
        let isOld = model.liveness != .live
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: AVGenSpace.inset))
        return layout {
            Label { Text("Projection") } icon: { Image(systemName: "display").foregroundStyle(Color.avgen.textMuted) }
            if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
            Text(value).foregroundStyle(Color.avgen.textMuted).multilineTextAlignment(.trailing).old(isOld)
        }
        .padding(.vertical, AVGenSpace.group).frame(maxWidth: .infinity, minHeight: AVGenSpace.touch, alignment: .leading)
        .accessibilityElement(children: .ignore).accessibilityLabel("Projection").accessibilityValue(isOld ? "\(value), old" : value)
    }

    private var buttons: some View {
        VStack(spacing: AVGenSpace.inset) {
            if readOut.projection?.isOn == true {
                HoldToAct(title: "Hold to stop projection", question: "Stop the projection?", yes: "Stop projection", seconds: 2, action: model.stopProjection).disabled(!model.canStopProjection)
            } else if readOut.projection != nil {
                HoldToAct(title: "Hold to start projection", question: "Start the projection?", yes: "Start projection", seconds: 1, action: model.startProjection).disabled(!model.canStartProjection)
            }
            if readOut.isShowOn {
                HoldToAct(title: "Hold to stop show", question: "Stop the show?", yes: "Stop show", look: .danger, seconds: 2, action: model.stopShow).disabled(!model.canStopShow)
            } else {
                Button("Start show…", action: model.openShowStart).buttonStyle(.avgenPrimary).disabled(!model.canOpenShowStart)
            }
        }
    }
}

/// What is ready and what isn't, and the hold that starts the show.
private struct ShowSheet: View {
    let model: MacsModel
    @State private var height = 460.0
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AVGenSpace.inset) {
                Text("Start show").font(.avgen.title).accessibilityAddTraits(.isHeader)
                if let start = model.showStart { content(start) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(AVGenSpace.section).padding(.top, AVGenSpace.card)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: Double.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .font(.avgen.body).foregroundStyle(Color.avgen.text)
        .presentationDetents([.height(height)]).presentationDragIndicator(.visible).presentationBackground(Color.avgen.dialog)
        // Until the Mac has answered, the sheet is the only place that says so.
        .interactiveDismissDisabled(model.showStart?.isStarting == true)
    }

    @ViewBuilder private func content(_ start: MacsModel.ShowStart) -> some View {
        if let why = start.why { Notice(symbol: "exclamationmark.triangle", text: why) }
        if let check = start.check {
            VStack(spacing: 0) {
                ForEach(Array(check.lines.enumerated()), id: \.offset) { index, line in
                    if index > 0 { Rectangle().fill(Color.avgen.line).frame(height: 1) }
                    row(line)
                }
            }
            .padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.grid)
            .background(Color.avgen.dialogCard, in: RoundedRectangle(cornerRadius: AVGenRadius.card))
            if start.offersSaving {
                Toggle("Save \(model.readOut.project ?? "the project") first", isOn: Binding { model.showStart?.savesFirst ?? true } set: { model.showStart?.savesFirst = $0 })
                    .tint(Color.avgen.primary).frame(minHeight: AVGenSpace.touch).disabled(start.isStarting)
            }
            if check.offersSong { Button("Use the song", action: model.useTheSong).buttonStyle(.avgen).disabled(start.isStarting) }
            if start.isStarting {
                Button(start.isSaving ? "Saving" : "Starting") {}.buttonStyle(AVGenButton(isPrimary: true, height: 54)).disabled(true)
            } else {
                // Each answer needs a hold of its own.
                HoldToAct(title: "Hold to start", question: "Start the show?", yes: "Start show", look: .primary, seconds: 1, action: model.startShow)
                    .id(check.ticket).disabled(!check.isReady || !model.canOpenShowStart)
            }
        } else if start.why != nil {
            Button("Try again", action: model.look).buttonStyle(.avgen)
        } else {
            ProgressView().frame(maxWidth: .infinity, minHeight: 120).accessibilityLabel("Looking what is ready")
        }
    }

    private func row(_ line: ShowCheck.Line) -> some View {
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: AVGenSpace.inset))
        let name = line.title
        // With the largest text the mark stands above the words, so that "Orchestrator" fits on one line.
        let outer = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: AVGenSpace.inset))
        return outer {
            Image(systemName: line.state.symbol).foregroundStyle(line.state.color)
            layout {
                Text(name)
                if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
                Text(line.say).foregroundStyle(Color.avgen.textMuted)
            }
        }
        .padding(.vertical, AVGenSpace.group).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .accessibilityElement(children: .ignore).accessibilityLabel(name).accessibilityValue("\(line.say), \(line.state.word)")
    }
}

private extension ShowCheck.Line {
    var title: String {
        switch what {
        case .project: name ?? "Project"
        case .display: "Display"
        case .sound: "Sound"
        case .agent: "Orchestrator"
        case .renders: "Renders"
        // Not drawn (kit issue K33).
        case .microphone: "Microphone"
        case .window: "Window"
        case nil: name ?? "Also"
        }
    }
}

private extension ShowCheck.State {
    var symbol: String {
        switch self {
        case .ok: "checkmark.circle"
        case .info: "info.circle"
        case .warning, .blocker: "exclamationmark.triangle"
        }
    }

    var color: Color {
        switch self {
        case .ok: .avgen.success
        case .info: .avgen.textMuted
        case .warning: .avgen.warning
        case .blocker: .avgen.error
        }
    }

    /// The color never stands alone.
    var word: String {
        switch self {
        case .ok: "ready"
        case .info: "for information"
        case .warning: "warning"
        case .blocker: "not ready"
        }
    }
}
