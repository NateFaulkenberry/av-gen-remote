import RemoteCore
import SwiftUI

/// Play or pause, stop, and where the song is, above the tabs. Not there without the permission "Control".
struct PositionBar: View {
    let model: MacsModel
    /// As wide as the page above it.
    var maxWidth = 700 - 2 * AVGenSpace.card, margin = AVGenSpace.card
    @State private var start = 0.0
    @State private var width = 1.0
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        if let transport = model.readOut.transport, model.readOut.can?.contains(.control) == true {
            // At the largest sizes the track is over the times, or there is no room for it.
            let isLarge = textSize.isAccessibilitySize
            let layout = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: AVGenSpace.inset))
            layout {
                HStack(spacing: 0) {
                    if transport.state == .playing { button("Pause", "pause", model.pause) } else { button("Play", "play", model.play) }
                    button("Stop", "stop", model.stop)
                }
                position(transport, isLarge).padding(.leading, isLarge ? AVGenSpace.inset : 0)
            }
            .old(!model.transportIsUsable).disabled(!model.transportIsUsable)
            .padding(.leading, AVGenSpace.group).padding(.trailing, AVGenSpace.section).padding(.vertical, AVGenSpace.grid)
            .background(Color.avgen.raised, in: shape)
            .overlay { shape.stroke(Color.avgen.line) }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .frame(maxWidth: maxWidth)
            .padding(.horizontal, margin).padding(.vertical, AVGenSpace.group)
        }
    }

    /// Round at its ends as drawn, as long as it has one line.
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 26) }

    private func button(_ name: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 20)).foregroundStyle(Color.avgen.text).frame(width: AVGenSpace.touch, height: AVGenSpace.touch).contentShape(.rect)
        }
        .accessibilityLabel(name)
    }

    private func position(_ transport: Transport, _ isLarge: Bool) -> some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            let position = model.position(at: .now) ?? 0
            let layout = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: AVGenSpace.inset))
            layout {
                Track(part: transport.length.map { $0 > 0 ? position / $0 : 0 } ?? 0, knob: CGSize(width: 8, height: 18), line: 4)
                    .frame(height: AVGenSpace.touch)
                    .onGeometryChange(for: Double.self) { $0.size.width } action: { width = max($0, 1) }
                    .contentShape(.rect)
                    .gesture(SidewaysPan(isOn: model.transportIsUsable && transport.length != nil) { start = model.position(at: .now) ?? 0 }
                        moved: { model.moveSong(to: start + $0 / width * (transport.length ?? 0)) } ended: { model.endMoveSong() })
                HStack(spacing: AVGenSpace.group) {
                    Text(Transport.text(position))
                    if let length = transport.length { Text("/ \(Transport.text(length))").foregroundStyle(Color.avgen.textMuted) }
                }
                .font(.avgen.value).fixedSize()
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("Position")
            .accessibilityValue(transport.length.map { "\(Transport.text(position)) of \(Transport.text($0))" } ?? Transport.text(position))
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityAdjustableAction { direction in
                model.moveSong(to: (model.position(at: .now) ?? 0) + (direction == .increment ? 5 : -5))
                model.endMoveSong()
            }
        }
    }
}
