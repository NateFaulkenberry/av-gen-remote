import RemoteCore
import SwiftUI

/// Messages of other programs that wait for the person's yes (handoff section 7.7, screens/7 and 8).
struct MessagesPage: View {
    let model: MacsModel, arrangement: Arrangement

    private var door: Door { model.door }

    var body: some View {
        if let can = model.readOut.can {
            if can.contains(.approve) {
                // The ages go on.
                TimelineView(.periodic(from: .now, by: 10)) { _ in content }
            } else {
                PermissionOff(name: "Approve messages", symbol: "message", kind: model.kind)
            }
        } else {
            Color.clear
        }
    }

    @ViewBuilder private var content: some View {
        if let waiting = door.waiting {
            if waiting.isEmpty, door.earlier.isEmpty { none } else if arrangement == .tabs { onePage(waiting) } else { sideBySide(waiting) }
        } else {
            // The Mac is busy, or a project is loading.
            CenteredPage { PageNotice(model: model); ProgressView() }
        }
    }

    private var none: some View {
        CenteredPage {
            PageNotice(model: model, more: door.why)
            Image(systemName: "message").font(.system(size: 40)).foregroundStyle(Color.avgen.textMuted).accessibilityHidden(true)
            PageTitle("No messages waiting")
        }
    }

    /// The message that waits. What became of the earlier ones only when none does, as drawn.
    private func onePage(_ waiting: [DoorEntry]) -> some View {
        page {
            if waiting.isEmpty { earlier } else {
                letter($0)
                if waiting.count > 1 { steps(waiting.count) }
            }
        }
    }

    private func sideBySide(_ waiting: [DoorEntry]) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ScrollView {
                VStack(spacing: AVGenSpace.inset) {
                    if !waiting.isEmpty { WaitingCard(model: model, door: door, waiting: waiting) }
                    if !door.earlier.isEmpty { earlier }
                }
                .padding(.vertical, AVGenSpace.card).padding(.leading, arrangement.margin)
            }
            .scrollBounceBehavior(.basedOnSize).frame(width: arrangement == .three ? 366 : 300)
            if waiting.isEmpty { none } else { page(maxWidth: .infinity) { letter($0) } }
        }
    }

    /// Hands on the height that is there, and where it ends on the screen.
    private func page(maxWidth: CGFloat = 700, @ViewBuilder _ cards: @escaping (CGRect) -> some View) -> some View {
        GeometryReader { space in
            ScrollView {
                VStack(spacing: AVGenSpace.inset) {
                    PageNotice(model: model, more: door.why)
                    cards(space.frame(in: .global))
                }
                .padding(.vertical, AVGenSpace.card).padding(.horizontal, arrangement == .tabs ? AVGenSpace.card : arrangement.margin)
                .frame(maxWidth: maxWidth).frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    @ViewBuilder private func letter(_ page: CGRect) -> some View {
        if let letter = door.letter { LetterCard(model: model, door: door, letter: letter, page: page) } else { ProgressView().padding(AVGenSpace.section) }
    }

    private func steps(_ count: Int) -> some View {
        HStack(spacing: AVGenSpace.group) {
            step("Previous message", "chevron.left", -1, door.index > 0)
            Text("\(door.index + 1) of \(count)").foregroundStyle(Color.avgen.textMuted)
            step("Next message", "chevron.right", 1, door.index + 1 < count)
        }
    }

    private func step(_ name: String, _ symbol: String, _ by: Int, _ can: Bool) -> some View {
        Button { Task { await door.step(by) } } label: { Image(systemName: symbol).frame(width: AVGenSpace.touch, height: AVGenSpace.touch).contentShape(.rect) }
            .foregroundStyle(Color.avgen.text).opacity(can ? 1 : 0.42).disabled(!can || model.liveness != .live).accessibilityLabel(name)
    }

    private var earlier: some View {
        ListCard(title: "Earlier", entries: door.earlier) { EntryRow(entry: $0, text: $0.state.map(words)) }
    }

    private func words(_ state: DoorEntry.State) -> String {
        switch state {
        case .waiting: "Waiting"
        case .approved: "Approved, starts when this iteration ends"
        // Not drawn (kit issue K41).
        case .sent: "Approved, sent"
        case .finished: "Approved, finished"
        case .declined: "Declined"
        case .expired: "Expired after 24 hours"
        case .closed: "Ended, the project was closed"
        }
    }
}

private extension Sender {
    /// A name that nobody has checked stands in quotation marks.
    var shown: String { isKnown ? name : "\"\(name)\"" }
}

private struct ListCard<Row: View>: View {
    let title: String, entries: [DoorEntry]
    @ViewBuilder let row: (DoorEntry) -> Row

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CardTitle(title).padding(.horizontal, AVGenSpace.card)
            ForEach(entries) { entry in
                Rectangle().fill(Color.avgen.line).frame(height: 1).padding(.horizontal, AVGenSpace.card)
                row(entry)
            }
        }
        .padding(.vertical, AVGenSpace.grid).frame(maxWidth: .infinity, alignment: .leading).modifier(Card())
    }
}

private struct EntryRow: View {
    let entry: DoorEntry, text: String?
    var isChosen = false

    var body: some View {
        HStack(spacing: AVGenSpace.inset) {
            Image(systemName: "message").foregroundStyle(isChosen ? Color.avgen.onPicked : Color.avgen.textMuted).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: entry.sender.shown).foregroundStyle(isChosen ? Color.avgen.onPicked : Color.avgen.text)
                if let text { Text(text).font(.avgen.caption).foregroundStyle(isChosen ? Color.avgen.onPicked : Color.avgen.textMuted) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.group).frame(minHeight: AVGenSpace.touch)
        .background(isChosen ? Color.avgen.picked : .clear)
        .accessibilityElement(children: .combine)
    }
}

/// On the iPad: all that wait, one of them open beside it.
private struct WaitingCard: View {
    let model: MacsModel, door: Door, waiting: [DoorEntry]

    var body: some View {
        ListCard(title: "Waiting", entries: waiting) { entry in
            let index = waiting.firstIndex(of: entry) ?? 0
            Button { Task { await door.step(index - door.index) } } label: {
                EntryRow(entry: entry, text: model.age(of: entry.received, at: .now).map(ShowTime.age), isChosen: index == door.index).contentShape(.rect)
            }
            .buttonStyle(.plain).accessibilityAddTraits(index == door.index ? .isSelected : [])
        }
    }
}

private struct LetterCard: View {
    let model: MacsModel, door: Door, letter: Letter, page: CGRect
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(alignment: .leading, spacing: AVGenSpace.inset) {
            head
            LetterText(letter: letter, isRead: door.isRead, page: page) { door.reachedTheEnd(of: letter) }.id(letter.text + letter.id)
            if letter.hiddenCount > 0 || !letter.sender.isKnown || !door.isRead { notes }
            if door.needsPairing || !model.canLook { Text(noApproval).font(.avgen.caption).foregroundStyle(Color.avgen.warning).fixedSize(horizontal: false, vertical: true) }
            let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: AVGenSpace.inset)) : AnyLayout(HStackLayout(spacing: AVGenSpace.inset))
            layout {
                Button { Task { await door.approve() } } label: { Label("Approve", systemImage: model.biometry.symbol) }.buttonStyle(.avgenPrimary).disabled(!door.canApprove || door.needsPairing || !model.canLook)
                Button("Decline") { Task { await door.decline() } }.buttonStyle(.avgen).disabled(!door.canDecline)
            }
            Button(letter.sender.isKnown ? "Block \(letter.sender.name)" : "Block this program") { Task { await door.block() } }
                .foregroundStyle(Color.avgen.textMuted).frame(maxWidth: .infinity, minHeight: AVGenSpace.touch).disabled(!door.canDecline)
        }
        .padding(AVGenSpace.card).frame(maxWidth: .infinity, alignment: .leading).modifier(Card())
    }

    /// Not in the kit (issue K38).
    private var noApproval: String {
        let this = model.kind.name(typed: "")
        return model.canLook ? "\(model.biometry.name) has changed, or wasn't used when this \(this) was paired. Pair it again to approve." : "AV Gen can't use \(model.biometry.name) on this \(this). Approve at the Mac."
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: AVGenSpace.grid) {
            HStack(alignment: .firstTextBaseline, spacing: AVGenSpace.group) {
                Image(systemName: "message").foregroundStyle(Color.avgen.warning).accessibilityHidden(true)
                Text(verbatim: "Message from \(letter.sender.shown)").font(.avgen.bodyStrong).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            }
            HStack {
                if !letter.sender.isKnown { Text("Unknown program").foregroundStyle(Color.avgen.warning) } else if let signer = letter.sender.signer { Text(verbatim: "Signed by \(signer)") }
                Spacer(minLength: 0)
                if let age = model.age(of: letter.received, at: .now) { Text(ShowTime.age(age)) }
            }
            .font(.avgen.caption).foregroundStyle(Color.avgen.textMuted)
        }
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: AVGenSpace.grid) {
            if letter.hiddenCount > 0 { Text(letter.hiddenCount == 1 ? "1 hidden character is marked in the text." : "\(letter.hiddenCount) hidden characters are marked in the text.").foregroundStyle(Color.avgen.warning) }
            if !letter.sender.isKnown { Text("AV Gen can't tell which program this is. The name is what it calls itself.").foregroundStyle(Color.avgen.warning) }
            if !door.isRead { Text("Scroll to the end to approve.").foregroundStyle(Color.avgen.textMuted) }
        }
        .font(.avgen.caption).fixedSize(horizontal: false, vertical: true)
    }
}

/// The whole text in a box of its own. It says so when its end is really on the screen.
private struct LetterText: View {
    let letter: Letter, isRead: Bool, page: CGRect
    let reachedTheEnd: () -> Void
    @State private var height: CGFloat?
    @State private var box = CGRect.null
    @State private var end: CGFloat?

    private var isAtTheEnd: Bool {
        guard let end, !box.isNull else { return false }
        return end <= min(box.maxY, page.maxY) + 1 && end > max(box.minY, page.minY)
    }

    var body: some View {
        ScrollView {
            LetterWords(letter: letter).equatable()
                .padding(AVGenSpace.inset)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                    height = $0.height
                    end = $0.maxY - AVGenSpace.inset
                }
        }
        .scrollBounceBehavior(.basedOnSize)
        // Room for the buttons under it, and never so low that reading is a chore.
        .frame(height: min(height ?? 120, max(200, page.height - 300)))
        .background(Color.avgen.control, in: shape).clipShape(shape).overlay { shape.stroke(Color.avgen.line) }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { box = $0 }
        // Again after a new connection: then it has to be read anew, and it may still be in view.
        .onChange(of: isAtTheEnd && !isRead, initial: true) { if $1 { reachedTheEnd() } }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: AVGenRadius.button) }
}

/// Made once for each text and not again while it scrolls.
private struct LetterWords: View, Equatable {
    let letter: Letter

    var body: some View {
        letter.pieces.enumerated().map { place, piece in
            switch piece {
            case .text(let words): return Text(verbatim: words)
            case .hidden(let name, let code):
                // One word, with a little air inside its box.
                let label = "\u{a0}\(name) \(code)\u{a0}".replacingOccurrences(of: " ", with: "\u{a0}")
                return Text(verbatim: label).font(.avgen.value).foregroundStyle(Color.avgen.warning).customAttribute(Mark(place: place))
            }
        }
        .joinedInHalves { Text("\($0)\($1)") }
        .textRenderer(MarkRenderer()).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct Mark: TextAttribute { let place: Int }

/// Draws the boxes around hidden characters.
private struct MarkRenderer: TextRenderer {
    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            var boxes: [Int: CGRect] = [:]
            for run in line {
                if let mark = run[Mark.self] { boxes[mark.place] = (boxes[mark.place] ?? .null).union(run.typographicBounds.rect) }
                context.draw(run)
            }
            for box in boxes.values { context.stroke(Path(roundedRect: box.insetBy(dx: 1, dy: 0), cornerRadius: 3), with: .color(Color.avgen.warning)) }
        }
    }
}
