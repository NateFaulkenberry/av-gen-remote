import SwiftUI

/// A button that fills while it is held and acts when it is full. Lifting early empties it, and nothing happens.
struct HoldToAct: View {
    enum Look { case primary, danger, plain }

    let title: String
    /// What VoiceOver asks before it acts, because a hold can't be felt there. And the button that says yes.
    let question: String, yes: String
    var look = Look.plain
    let seconds: Double
    /// The finger is down or up again.
    var held: (Bool) -> Void = { _ in }
    let action: () -> Void

    @State private var size = CGSize.zero
    @State private var isDown = false
    @State private var isFull = false
    @State private var hold: Task<Void, Never>?
    @State private var starts = 0
    @State private var ends = 0
    @State private var asks = false
    @Environment(\.isEnabled) private var isEnabled

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: AVGenRadius.button) }

    private var fill: Color {
        switch look {
        case .primary: .avgen.primary
        case .danger: .avgen.danger
        case .plain: .avgen.raised
        }
    }

    var body: some View {
        Text(isDown ? "Keep holding" : title)
            .font(look == .plain ? .avgen.body : .avgen.bodyStrong)
            .foregroundStyle(look == .plain ? Color.avgen.text : Color.avgen.onPrimary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.group)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background {
                ZStack(alignment: .leading) {
                    fill
                    GeometryReader { space in
                        (look == .plain ? Color.avgen.active : Color.white.opacity(0.25)).frame(width: isFull ? space.size.width : 0)
                    }
                }
                .clipShape(shape)
            }
            .overlay { if look == .plain { shape.stroke(Color.avgen.border) } }
            .contentShape(shape)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .gesture(HoldTouch(isOn: isEnabled, stillsThePage: true, size: size, down: begin, up: stop))
            .old(!isEnabled)
            .sensoryFeedback(.impact(weight: .light), trigger: starts)
            .sensoryFeedback(.impact(weight: .heavy), trigger: ends)
            .accessibilityElement(children: .ignore).accessibilityLabel(title).accessibilityAddTraits(.isButton)
            .accessibilityAction { if isEnabled { asks = true } }
            .confirmationDialog(question, isPresented: $asks, titleVisibility: .visible) {
                Button(yes, role: look == .danger ? .destructive : nil, action: action)
                Button("Cancel", role: .cancel) {}
            }
            .onDisappear(perform: stop)
    }

    private func begin() {
        isDown = true
        held(true)
        starts += 1
        withAnimation(.linear(duration: seconds)) { isFull = true }
        hold = Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            ends += 1
            action()
            stop()
        }
    }

    private func stop() {
        hold?.cancel()
        hold = nil
        guard isDown else { return }
        isDown = false
        held(false)
        withAnimation(.easeOut(duration: 0.15)) { isFull = false }
    }
}
