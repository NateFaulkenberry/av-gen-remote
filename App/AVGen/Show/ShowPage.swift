import RemoteCore
import SwiftUI

/// The show, and what the Mac is doing now (handoff section 2, "Show").
struct ShowPage: View {
    let model: MacsModel

    var body: some View {
        ScrollView {
            VStack(spacing: AVGenSpace.inset) {
                PageNotice(model: model, saysWhatTheMacAsks: true)
                if model.readOut.can != nil { ShowCard(model: model) }
                NowCard(model: model)
                SpeedTiles(model: model)
            }
            .padding(AVGenSpace.card)
            .frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
    }
}

/// What the Mac is doing now: the scene, the tempo and the meters.
struct NowCard: View {
    let model: MacsModel
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var readOut: ReadOut { model.readOut }
    private var isOld: Bool { model.liveness != .live }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Now").font(.avgen.bodyStrong).accessibilityAddTraits(.isHeader).frame(minHeight: AVGenSpace.touch)
            if let scene = readOut.scene { row("Scene", scene, font: .avgen.body) }
            if let tempo = readOut.tempo { row("Tempo", tempo.formatted(.number.precision(.fractionLength(1)).grouping(.never)), font: .avgen.value) }
            ForEach(Array(model.meters.enumerated()), id: \.offset) { index, meter in
                line
                MeterRow(name: meterName(index), meter: meter, isOld: isOld, moves: !reduceMotion)
            }
        }
        .padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.grid)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(Card())
    }

    /// Two are drawn; the others are the owner's words (K30).
    private func meterName(_ index: Int) -> String { model.meters.count == 2 ? ["Left", "Right"][index] : "Channel \(index + 1)" }

    private var line: some View { Rectangle().fill(Color.avgen.line).frame(height: 1) }

    private func row(_ name: String, _ value: String, font: Font) -> some View {
        VStack(spacing: 0) {
            line
            // At the largest sizes in two lines.
            let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: AVGenSpace.inset))
            layout {
                Text(name)
                if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
                Text(value).font(font).foregroundStyle(Color.avgen.textMuted).old(isOld)
            }
            .padding(.vertical, AVGenSpace.group)
            .frame(maxWidth: .infinity, minHeight: AVGenSpace.touch, alignment: .leading)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(name).accessibilityValue(isOld ? "\(value), old" : value)
    }

}

/// How fast the Mac draws, and how evenly.
struct SpeedTiles: View {
    let model: MacsModel
    var inARow = 2
    @Environment(\.dynamicTypeSize) private var textSize

    private var isOld: Bool { model.liveness != .live }

    var body: some View {
        // Nothing is drawn while the window is minimized, so these say nothing then.
        if let performance = model.readOut.performance, !model.readOut.isMinimized { tiles(performance) }
    }

    private func tiles(_ all: ReadOut.Performance) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(spacing: AVGenSpace.inset), count: textSize.isAccessibilitySize ? 1 : inARow), spacing: AVGenSpace.inset) {
            if let rate = all.framesPerSecond { tile("\(Int(rate.rounded())) fps", all.frameTime.map { "\(decimal($0)) ms a frame" } ?? "frame rate") }
            if let time = all.gpuTime { tile("\(decimal(time)) ms", "GPU") }
            if let dropped = all.dropped { tile("\(dropped)", "dropped", isGood: all.droppedIsGood) }
            if let even = all.even { tile("\(Int(even))%", "even", isGood: all.evenIsGood) }
        }
    }

    private func decimal(_ number: Double) -> String { number.formatted(.number.precision(.fractionLength(1)).grouping(.never)) }

    private func tile(_ value: String, _ name: String, isGood: Bool? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.avgen.figure).foregroundStyle(isGood.map { $0 ? Color.avgen.success : Color.avgen.warning } ?? Color.avgen.text).old(isOld)
            Text(name).font(.avgen.caption).foregroundStyle(Color.avgen.textMuted)
        }
        .padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .modifier(Card())
        .accessibilityElement(children: .ignore).accessibilityLabel(name).accessibilityValue(isOld ? "\(value), old" : value)
    }
}

/// The name, and a bar with a thin line at its peak.
private struct MeterRow: View {
    let name: String, meter: MacsModel.Meter, isOld: Bool, moves: Bool
    @ScaledMetric(relativeTo: .body) private var nameWidth = 45.0

    var body: some View {
        HStack(spacing: AVGenSpace.inset) {
            Text(name).foregroundStyle(Color.avgen.textMuted).fixedSize().frame(minWidth: nameWidth, alignment: .leading)
            GeometryReader { space in
                let width = space.size.width
                ZStack(alignment: .leading) {
                    Color.avgen.track
                    Color.avgen.success.frame(width: width * meter.level.part).old(isOld)
                    if meter.peak > 0 { Color.avgen.text.frame(width: 2).offset(x: min(width * meter.peak, width - 2)).old(isOld) }
                }
                .clipShape(.rect(cornerRadius: AVGenRadius.mark))
            }
            .frame(height: 8)
            // Ten come in a second; the bar glides from one to the next.
            .animation(moves ? .linear(duration: 0.1) : nil, value: meter)
        }
        .frame(minHeight: AVGenSpace.touch)
        // Its name only; it never speaks by itself (STYLE).
        .accessibilityElement(children: .ignore).accessibilityLabel("\(name) meter")
    }
}

struct Card: ViewModifier {
    func body(content: Content) -> some View {
        content.background(Color.avgen.card, in: shape).overlay { shape.stroke(Color.avgen.line) }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: AVGenRadius.card) }
}

/// What the person must know before they read the page. At most one: the most important (STYLE, "Notice").
struct PageNotice: View {
    let model: MacsModel
    /// On the page with the controls: why they are grayed.
    var saysWhoWaits = false
    /// On the page with the show: a question that only the Mac can answer (section 2.5).
    var saysWhatTheMacAsks = false
    /// What the page itself has to say.
    var more: String?

    var body: some View {
        switch model.liveness {
        case .lost:
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                Notice(symbol: "arrow.triangle.2.circlepath", text: "Reconnecting. Last seen \(ShowTime.short(model.silence(at: .now) / .seconds(1))) ago.\(model.readOut.isShowOn ? " The show goes on." : "")")
            }
        case .busy: Notice(symbol: "hourglass", text: "\(model.shown?.name ?? "The Mac") is busy")
        case .live:
            if saysWhatTheMacAsks, let question = model.readOut.macAsks {
                Notice(symbol: "questionmark.circle", text: "\(question) Answer at the Mac.")
            } else if saysWhoWaits, let wait = model.readOut.wait {
                switch wait {
                case .agentWorking: Notice(symbol: "sparkles", text: "An agent is working. Controls are back when it finishes.", isWarning: false)
                case .takePlaying: Notice(symbol: "play", text: "A take is playing. Stop it at the Mac to use the controls.", isWarning: false)
                }
            } else if model.readOut.isMinimized {
                Notice(symbol: "desktopcomputer", text: "AV Gen is minimized on the Mac, so nothing moves.")
            } else if let more {
                Notice(symbol: "exclamationmark.triangle", text: more)
            } else if let said = model.said {
                Notice(symbol: "exclamationmark.triangle", text: said).onAppear { AccessibilityNotification.Announcement(said).post() }
            }
        }
    }
}

/// One line with a mark.
struct Notice: View {
    let symbol: String, text: String
    var isWarning = true

    var body: some View {
        HStack(spacing: AVGenSpace.inset) {
            Image(systemName: symbol).foregroundStyle(isWarning ? Color.avgen.warning : Color.avgen.textMuted)
            Text(text).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(AVGenSpace.inset).frame(minHeight: AVGenSpace.touch)
        .background(Color.avgen.card, in: shape).overlay { shape.stroke(isWarning ? Color.avgen.warning : Color.avgen.border) }
        .accessibilityElement(children: .combine)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: AVGenRadius.card) }
}

extension View {
    /// An old value: 42 % (STYLE, "Old values").
    func old(_ isOld: Bool) -> some View { compositingGroup().opacity(isOld ? 0.42 : 1) }
}
