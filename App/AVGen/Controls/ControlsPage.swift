import RemoteCore
import SwiftUI

/// The project's own controls, its states and its presets (handoff section 2, "Controls"; docs/drawings/k6).
struct ControlsPage: View {
    let model: MacsModel

    var body: some View {
        if let can = model.readOut.can {
            if !can.contains(.control) {
                PermissionOff(name: "Control", symbol: "slider.horizontal.3", kind: model.kind)
            } else if model.readOut.controls.isEmpty, model.readOut.states.isEmpty, model.readOut.presets.isEmpty {
                CenteredPage {
                    Image(systemName: "slider.horizontal.3").font(.system(size: 40)).foregroundStyle(Color.avgen.textMuted).accessibilityHidden(true)
                    PageTitle("No controls in this project")
                }
            } else {
                page
            }
        } else {
            // The Mac hasn't said yet what this device may do.
            Color.clear
        }
    }

    private var page: some View {
        ScrollView {
            VStack(spacing: AVGenSpace.inset) {
                PageNotice(model: model, saysWhoWaits: true)
                ControlsCards(model: model)
            }
            .padding(AVGenSpace.card)
            .frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// The controls, and the states and presets under them (docs/drawings/k6).
struct ControlsCards: View {
    let model: MacsModel
    /// Where they stand beside other cards.
    var title: String?

    var body: some View {
        VStack(spacing: AVGenSpace.inset) {
            if !model.readOut.controls.isEmpty { ControlsCard(model: model, title: title) }
            names("States", model.readOut.states) { model.go(toState: $0) }
            names("Presets", model.readOut.presets) { model.recall(preset: $0) }
        }
    }

    /// Nothing is marked as chosen: the Mac doesn't say which one is.
    @ViewBuilder private func names(_ title: String, _ all: [ReadOut.Named], choose: @escaping (String) -> Void) -> some View {
        if !all.isEmpty {
            VStack(alignment: .leading, spacing: AVGenSpace.inset) {
                Text(title).font(.avgen.bodyStrong).accessibilityAddTraits(.isHeader)
                ButtonGrid { ForEach(all) { one in Button(one.name) { choose(one.id) }.buttonStyle(AVGenButton(height: 54)) } }
            }
            .old(!model.isUsable).disabled(!model.isUsable)
            .padding(AVGenSpace.card).frame(maxWidth: .infinity, alignment: .leading).modifier(Card())
        }
    }
}

/// Which permission is off, and where to turn it on. Never an empty page.
struct PermissionOff: View {
    let name: String, symbol: String, kind: DeviceKind

    var body: some View {
        WordsPage(symbol: symbol, title: "\"\(name)\" is off", text: "Turn it on for this \(kind.name(typed: "")) at the Mac, in Settings, Remote access.")
    }
}

/// A page with nothing but its words, in the middle.
struct WordsPage: View {
    let symbol: String, title: String, text: String
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        CenteredPage {
            Image(systemName: symbol).font(.system(size: 40)).foregroundStyle(Color.avgen.textMuted).accessibilityHidden(true)
            VStack(spacing: AVGenSpace.card) {
                PageTitle(title)
                // At the largest sizes the words need all the room there is, or they break.
                Text(text).foregroundStyle(Color.avgen.textMuted).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: textSize.isAccessibilitySize ? nil : 300)
            }
        }
    }
}

/// The same beside other cards, where a whole page doesn't fit.
struct EmptyCard: View {
    let title: String, text: String, more: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CardTitle(title)
            Rectangle().fill(Color.avgen.line).frame(height: 1)
            VStack(alignment: .leading, spacing: AVGenSpace.grid) {
                Text(text).fixedSize(horizontal: false, vertical: true)
                if let more { Text(more).foregroundStyle(Color.avgen.textMuted).fixedSize(horizontal: false, vertical: true) }
            }
            .padding(.vertical, AVGenSpace.inset)
        }
        .padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.grid)
        .frame(maxWidth: .infinity, alignment: .leading).modifier(Card())
    }
}

struct CardTitle: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View { Text(title).font(.avgen.bodyStrong).accessibilityAddTraits(.isHeader).frame(minHeight: AVGenSpace.touch) }
}

/// Two in a row, and one at the largest text sizes.
private struct ButtonGrid<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(spacing: AVGenSpace.inset, alignment: .top), count: textSize.isAccessibilitySize ? 1 : 2), spacing: AVGenSpace.inset) { content }
    }
}

private struct ControlsCard: View {
    private enum Row: Identifiable {
        case one(Control), buttons([Control])
        var id: String {
            switch self {
            case .one(let control): control.id
            case .buttons(let all): "buttons \(all.first?.id ?? "")"
            }
        }

        var isButtons: Bool { if case .buttons = self { true } else { false } }
    }

    let model: MacsModel, title: String?

    /// In the Mac's order. Buttons that follow each other share a grid.
    private var rows: [Row] {
        model.readOut.controls.reduce(into: []) { rows, control in
            guard control.kind == .button else { return rows.append(.one(control)) }
            if case .buttons(let all) = rows.last { rows[rows.count - 1] = .buttons(all + [control]) } else { rows.append(.buttons([control])) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title { CardTitle(title) }
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 || title != nil, !row.isButtons { Rectangle().fill(Color.avgen.line).frame(height: 1) }
                switch row {
                case .one(let control): ControlRow(model: model, control: control)
                case .buttons(let all):
                    ButtonGrid { ForEach(all) { HoldButton(model: model, control: $0) } }.padding(.vertical, AVGenSpace.inset)
                }
            }
        }
        .padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.grid)
        .frame(maxWidth: .infinity, alignment: .leading).modifier(Card())
    }
}

/// Who else has it, under a control that is grayed for that.
private struct HolderLine: View {
    let holder: Control.Holder?

    var body: some View {
        if let words = holder?.words {
            Label(words, systemImage: holder == .mac ? "desktopcomputer" : "iphone")
                .font(.avgen.caption).foregroundStyle(Color.avgen.textMuted).accessibilityHidden(true)
                .padding(.bottom, AVGenSpace.group)
        }
    }
}

private extension Control.Holder {
    /// Nothing for this device itself.
    var words: String? {
        switch self {
        case .mac: "Held at the Mac"
        case .you: nil
        case .other(let name): "\(name ?? "Another device") is moving this"
        }
    }
}

private struct ControlRow: View {
    let model: MacsModel, control: Control

    private var isOn: Bool { model.isUsable && control.isFree }
    private var value: Double { model.value(of: control) }

    var body: some View {
        VStack(alignment: .leading, spacing: AVGenSpace.grid) {
            Group {
                switch control.kind {
                case .slider(let min, let max, let digits): SliderRow(model: model, control: control, min: min, max: max, digits: digits, isOn: isOn)
                case .toggle:
                    Toggle(control.label, isOn: Binding { value != 0 } set: { model.set(control.id, to: $0 ? 1 : 0) })
                        .tint(Color.avgen.primary).frame(minHeight: AVGenSpace.touch)
                        .accessibilityHint(control.holder?.words ?? "")
                case .choices(let all): ChoiceMenu(label: control.label, all: all, value: value, holder: control.holder) { [model, id = control.id] in model.set(id, to: $0) }.equatable()
                case .button: EmptyView()
                }
            }
            .old(!isOn).disabled(!isOn)
            HolderLine(holder: control.holder)
        }
        .padding(.vertical, AVGenSpace.grid)
    }
}

/// A menu that is open loses a touch when it is made anew, and the Mac sends something every second. So only its own values make it anew.
private struct ChoiceMenu: View, Equatable {
    let label: String, all: [Control.Choice], value: Double, holder: Control.Holder?
    let choose: (Double) -> Void
    @Environment(\.dynamicTypeSize) private var textSize

    nonisolated static func == (a: Self, b: Self) -> Bool { a.label == b.label && a.all == b.all && a.value == b.value && a.holder == b.holder }

    var body: some View {
        let now = all.first { $0.value == value }?.name ?? "None"
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: AVGenSpace.inset))
        Menu {
            Picker(label, selection: Binding { value } set: { choose($0) }) { ForEach(all, id: \.self) { Text($0.name).tag($0.value) } }
        } label: {
            layout {
                Text(label)
                if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
                HStack(spacing: AVGenSpace.group) {
                    Text(now)
                    Image(systemName: "chevron.up.chevron.down").font(.avgen.caption).foregroundStyle(Color.avgen.textMuted)
                }
            }
            .foregroundStyle(Color.avgen.text).multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: AVGenSpace.touch, alignment: .leading).contentShape(.rect)
        }
        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
        .accessibilityLabel(label).accessibilityValue([now, holder?.words].compactMap(\.self).joined(separator: ", "))
    }
}

/// The name, the value and the track. The whole row takes the finger, and the value moves from where it is.
private struct SliderRow: View {
    let model: MacsModel, control: Control, min: Double, max: Double, digits: Int, isOn: Bool
    @State private var start = 0.0
    @State private var width = 1.0
    @Environment(\.dynamicTypeSize) private var textSize

    private var value: Double { model.value(of: control) }
    private var text: String { value.formatted(.number.precision(.fractionLength(digits)).grouping(.never)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: AVGenSpace.inset))
            layout {
                Text(control.label)
                if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
                Text(text).font(.avgen.value)
            }
            .padding(.top, AVGenSpace.group)
            Track(part: (value - min) / (max - min), knob: CGSize(width: 14, height: 28), line: 6).frame(height: 40)
        }
        .onGeometryChange(for: Double.self) { $0.size.width } action: { width = Swift.max($0, 1) }
        .contentShape(.rect)
        .gesture(SidewaysPan(isOn: isOn) { start = value } moved: { move(to: start + $0 / width * (max - min)) } ended: { model.endMove(control.id) })
        .accessibilityElement(children: .ignore).accessibilityLabel(control.label)
        .accessibilityValue([text, control.holder?.words].compactMap(\.self).joined(separator: ", "))
        .accessibilityAdjustableAction { direction in
            guard isOn else { return }
            move(to: value + (direction == .increment ? 0.05 : -0.05) * (max - min))
            model.endMove(control.id)
        }
    }

    private func move(to new: Double) { model.move(control.id, to: Swift.min(Swift.max(new, min), max)) }
}

/// A line with a filled part and a knob at its end.
struct Track: View {
    let part: Double, knob: CGSize, line: CGFloat

    var body: some View {
        GeometryReader { space in
            let end = space.size.width * min(max(part, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.avgen.track).frame(height: line)
                Capsule().fill(Color.avgen.accent).frame(width: end, height: line)
                RoundedRectangle(cornerRadius: AVGenRadius.mark).fill(Color.avgen.accent).frame(width: knob.width, height: knob.height)
                    .offset(x: min(max(end - knob.width / 2, 0), max(space.size.width - knob.width, 0)))
            }
            .frame(maxHeight: .infinity)
        }
    }
}

/// Down as long as the finger is.
private struct HoldButton: View {
    let model: MacsModel, control: Control

    private var isOn: Bool { model.isUsable && control.isFree }
    private var isDown: Bool { model.isHeld(control.id) }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: AVGenRadius.button) }

    var body: some View {
        VStack(alignment: .leading, spacing: AVGenSpace.grid) {
            Text(control.label).multilineTextAlignment(.center)
                .padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.group)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(isDown ? Color.avgen.active : Color.avgen.raised, in: shape)
                .overlay { shape.stroke(Color.avgen.border) }
                .contentShape(shape)
                .gesture(HoldTouch(isOn: isOn) { model.press(control.id) } up: { model.release(control.id) })
                .old(!isOn)
                .accessibilityElement(children: .ignore).accessibilityLabel(control.label).accessibilityAddTraits(.isButton)
                .accessibilityValue(control.holder?.words ?? "")
                // VoiceOver has no finger to lift: a short press.
                .accessibilityAction {
                    model.press(control.id)
                    Task {
                        try? await Task.sleep(for: .milliseconds(200))
                        model.release(control.id)
                    }
                }
                .disabled(!isOn)
            HolderLine(holder: control.holder)
        }
        .onDisappear { model.release(control.id) }
    }
}
