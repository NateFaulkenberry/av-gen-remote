import RemoteCore
import SwiftUI

/// What the Mac is doing now (handoff section 2, "Show (read-out)"). The Show card comes with section 12, step 8.
struct ShowPage: View {
    let model: MacsModel
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: AVGenSpace.inset) {
                notice
                now
                // Nothing is drawn while the window is minimized, so these say nothing then.
                if let performance = readOut.performance, !readOut.isMinimized { tiles(performance) }
            }
            .padding(AVGenSpace.card)
            .frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .onAppear { model.showMeters(true) }
        .onDisappear { model.showMeters(false) }
    }

    private var readOut: ReadOut { model.readOut }
    private var isOld: Bool { model.liveness != .live }

    /// At most one: the most important (STYLE, "Notice").
    @ViewBuilder private var notice: some View {
        switch model.liveness {
        case .lost:
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                Notice(symbol: "arrow.triangle.2.circlepath", text: "Reconnecting. Last seen \(max(0, Int(model.silence(at: .now) / .seconds(1)))) s ago.")
            }
        case .busy: Notice(symbol: "hourglass", text: "\(model.shown?.name ?? "The Mac") is busy")
        case .live: if readOut.isMinimized { Notice(symbol: "desktopcomputer", text: "AV Gen is minimized on the Mac, so nothing moves.") }
        }
    }

    private var now: some View {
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

    /// Two are drawn. What one or three are called isn't (kit issue K30).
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

    private func tiles(_ all: ReadOut.Performance) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(spacing: AVGenSpace.inset), count: textSize.isAccessibilitySize ? 1 : 2), spacing: AVGenSpace.inset) {
            if let rate = all.framesPerSecond { tile("\(Int(rate.rounded())) fps", all.frameTime.map { "\(decimal($0)) ms a frame" } ?? "frame rate") }
            if let time = all.gpuTime { tile("\(decimal(time)) ms", "GPU") }
            // Green only as drawn: 0 and 99 %. Where it ends isn't said (kit issue K29).
            if let dropped = all.dropped { tile("\(dropped)", "dropped", isGood: dropped == 0) }
            if let even = all.even { tile("\(Int(even.rounded()))%", "even", isGood: even >= 99) }
        }
    }

    private func decimal(_ number: Double) -> String { number.formatted(.number.precision(.fractionLength(1)).grouping(.never)) }

    private func tile(_ value: String, _ name: String, isGood: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.avgen.figure).foregroundStyle(isGood ? Color.avgen.success : Color.avgen.text).old(isOld)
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

/// One line with a mark. At most one on a screen.
struct Notice: View {
    let symbol: String, text: String

    var body: some View {
        HStack(spacing: AVGenSpace.inset) {
            Image(systemName: symbol).foregroundStyle(Color.avgen.warning)
            Text(text).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(AVGenSpace.inset).frame(minHeight: AVGenSpace.touch)
        .background(Color.avgen.card, in: shape).overlay { shape.stroke(Color.avgen.warning) }
        .accessibilityElement(children: .combine)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: AVGenRadius.card) }
}

extension View {
    /// An old value: 42 % (STYLE, "Old values").
    func old(_ isOld: Bool) -> some View { opacity(isOld ? 0.42 : 1) }
}
