import RemoteCore
import SwiftUI

/// Where the song is, above the tabs. Play, pause, stop and moving it come with section 12, step 5; until then it only shows.
struct PositionBar: View {
    let model: MacsModel
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        if let transport = model.readOut.transport {
            TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                let position = model.position(at: .now) ?? 0
                // At the largest sizes the track is over the times, or there is no room for it.
                let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: AVGenSpace.card))
                layout {
                    track(transport.length.map { $0 > 0 ? position / $0 : 0 } ?? 0)
                    HStack(spacing: AVGenSpace.group) {
                        Text(Transport.text(position))
                        if let length = transport.length { Text("/ \(Transport.text(length))").foregroundStyle(Color.avgen.textMuted) }
                    }
                    .font(.avgen.value).fixedSize()
                }
                .old(model.liveness != .live || model.readOut.isMinimized)
                .padding(.horizontal, AVGenSpace.section).padding(.vertical, AVGenSpace.group).frame(minHeight: 52)
                .background(Color.avgen.raised, in: shape)
                .overlay { shape.stroke(Color.avgen.line) }
                .accessibilityElement(children: .ignore).accessibilityLabel("Position")
                .accessibilityValue(transport.length.map { "\(Transport.text(position)) of \(Transport.text($0))" } ?? Transport.text(position))
                .accessibilityAddTraits(.updatesFrequently)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .frame(maxWidth: 700 - 2 * AVGenSpace.card)
            .padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.group)
        }
    }

    /// Round at its ends as drawn, as long as it has one line.
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 26) }

    private func track(_ part: Double) -> some View {
        GeometryReader { space in
            let end = space.size.width * min(max(part, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.avgen.track).frame(height: 4)
                Capsule().fill(Color.avgen.accent).frame(width: end, height: 4)
                RoundedRectangle(cornerRadius: AVGenRadius.mark).fill(Color.avgen.accent).frame(width: 8, height: 18).offset(x: min(max(end - 4, 0), space.size.width - 8))
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 20)
    }
}
