import RemoteCore
import SwiftUI

/// The pages of section 12, step 11, until they are built: which permission is off, and where to turn it on.
struct PlannedPage: View {
    enum Kind { case orchestrator, messages }

    let model: MacsModel, kind: Kind

    private var permission: Permission { kind == .orchestrator ? .prompt : .approve }
    private var symbol: String { kind == .orchestrator ? "sparkles" : "message" }

    var body: some View {
        if let can = model.readOut.can {
            if can.contains(permission) {
                // Not in the kit (issue K35): it is on, so "is off" would be wrong.
                WordsPage(symbol: symbol, title: "Not in this version yet", text: kind == .orchestrator ? "Write to the orchestrator at the Mac." : "Approve messages at the Mac.")
            } else {
                PermissionOff(name: kind == .orchestrator ? "Write to the orchestrator" : "Approve messages", symbol: symbol, kind: model.kind)
            }
        } else {
            Color.clear
        }
    }
}

/// The pages of a wide window, in the middle of the header (screens/8).
struct PageSwitch: View {
    static let height = AVGenSpace.touch + 2 * AVGenSpace.grid

    let names: [String]
    @Binding var chosen: Int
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
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(name).accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .padding(AVGenSpace.grid)
        .background(Color.avgen.dialogCard, in: .capsule).overlay { Capsule().stroke(Color.avgen.line) }
        .fixedSize()
        .accessibilityElement(children: .contain).accessibilityLabel("Pages")
    }
}
