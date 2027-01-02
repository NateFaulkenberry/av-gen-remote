import SwiftUI

/// The pages of a wide window, in the middle of the header (screens/8).
struct PageSwitch: View {
    static let height = AVGenSpace.touch + 2 * AVGenSpace.grid

    let names: [String]
    @Binding var chosen: Int
    /// The one with a dot, because something waits there. Never a number.
    var dotted: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var space

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                let isChosen = index == chosen
                Button { withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) { chosen = index } } label: {
                    // As wide as in bold, so that nothing moves when another is chosen.
                    Text(name).font(.avgen.bodyStrong).hidden().overlay { Text(name).font(isChosen ? .avgen.bodyStrong : .avgen.body).fixedSize() }
                        .foregroundStyle(isChosen ? Color.avgen.onPicked : Color.avgen.textMuted)
                        .padding(.horizontal, AVGenSpace.card).frame(minHeight: AVGenSpace.touch)
                        .background { if isChosen { Capsule().fill(Color.avgen.picked).matchedGeometryEffect(id: "chosen", in: space) } }
                        // Over the corner, so that nothing gets wider.
                        .overlay(alignment: .topTrailing) { if index == dotted { Circle().fill(Color.avgen.accent).frame(width: 8, height: 8).padding(AVGenSpace.group) } }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(name).accessibilityValue(index == dotted ? "Something waits" : "").accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .padding(AVGenSpace.grid)
        .background(Color.avgen.dialogCard, in: .capsule).overlay { Capsule().stroke(Color.avgen.line) }
        .fixedSize()
        .accessibilityElement(children: .contain).accessibilityLabel("Pages")
    }
}
