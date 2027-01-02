import RemoteCore
import SwiftUI

/// The projects of the set list, and the way from one to the next (handoff sections 2 and 7.4).
struct SetListPage: View {
    let model: MacsModel

    private var readOut: ReadOut { model.readOut }

    var body: some View {
        if let can = readOut.can {
            if !can.contains(.control) {
                PermissionOff(name: "Control", symbol: "music.note.list", kind: model.kind)
            } else if readOut.setList.isEmpty {
                CenteredPage {
                    Image(systemName: "music.note.list").font(.system(size: 40)).foregroundStyle(Color.avgen.textMuted).accessibilityHidden(true)
                    PageTitle("The set list is empty")
                }
            } else {
                page
            }
        } else {
            Color.clear
        }
    }

    private var page: some View {
        ScrollView {
            VStack(spacing: AVGenSpace.inset) {
                PageNotice(model: model, saysWhoWaits: true, more: model.setListNotice)
                SetListCard(model: model)
            }
            .padding(AVGenSpace.card)
            .frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

extension MacsModel {
    /// What the set list has to say, above everything that is less urgent.
    var setListNotice: String? {
        if setListWaitsForTheShow { return "\(readOut.project ?? "The project") has unsaved changes. It can't be saved during a show, so the set list waits." }
        // Not drawn (kit issue K31): the Mac's own words.
        return readOut.loadError.map { "\($0.name) didn't open. \($0.say)" }
    }
}

struct SetListCard: View {
    let model: MacsModel
    /// Where it stands beside other cards.
    var title: String?
    @Environment(\.dynamicTypeSize) private var textSize
    @ScaledMetric(relativeTo: .body) private var numberWidth = 24.0

    private var readOut: ReadOut { model.readOut }

    var body: some View {
        VStack(spacing: AVGenSpace.inset) {
            card
            if readOut.loading != nil { Button("Cancel", action: model.cancelOpening).buttonStyle(.avgen).disabled(!model.canCancelOpening) }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title { CardTitle(title) }
            ForEach(Array(readOut.setList.enumerated()), id: \.element.id) { index, entry in
                if index > 0 || title != nil { Rectangle().fill(Color.avgen.line).frame(height: 1) }
                row(index + 1, entry)
            }
            Rectangle().fill(Color.avgen.line).frame(height: 1)
            let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: AVGenSpace.inset)) : AnyLayout(HStackLayout(spacing: AVGenSpace.inset))
            layout {
                step("Previous", "backward.end", model.canCuePrevious, model.cuePrevious)
                step("Next", "forward.end", model.canCueNext, model.cueNext)
            }
            .padding(.vertical, AVGenSpace.inset)
        }
        .padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.grid)
        .modifier(Card())
    }

    private func step(_ name: String, _ symbol: String, _ can: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(name, systemImage: symbol) }.buttonStyle(.avgen).old(!can).disabled(!can)
    }

    private func row(_ number: Int, _ entry: ReadOut.Entry) -> some View {
        // At the largest sizes the name has a line of its own, so that it isn't cut.
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: AVGenSpace.grid)) : AnyLayout(HStackLayout(spacing: AVGenSpace.inset))
        return layout {
            HStack(alignment: .firstTextBaseline, spacing: AVGenSpace.group) {
                Text("\(number)").font(.avgen.value).foregroundStyle(Color.avgen.textMuted).frame(minWidth: numberWidth, alignment: .leading)
                Text(entry.name).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("\(number), \(entry.name)").accessibilityAddTraits(.isStaticText)
            .old(model.liveness != .live)
            if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
            end(entry)
        }
        .padding(.vertical, AVGenSpace.group)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
    }

    @ViewBuilder private func end(_ entry: ReadOut.Entry) -> some View {
        if entry.id == readOut.openEntry {
            Text(readOut.isShowOn ? "Showing" : "Open").foregroundStyle(Color.avgen.textMuted).accessibilityLabel("\(entry.name) is \(readOut.isShowOn ? "showing" : "open")")
        } else if entry.id == readOut.loading?.id {
            HStack(spacing: AVGenSpace.group) {
                ProgressView()
                Text("Loading").foregroundStyle(Color.avgen.textMuted)
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("\(entry.name) is loading").accessibilityAddTraits(.isStaticText)
        } else if entry.isMissing {
            Text("File not found").foregroundStyle(Color.avgen.warning)
        } else {
            let can = model.canCue(entry)
            Button("Cue") { model.cue(entry.id) }.buttonStyle(.avgen).fixedSize().old(!can).disabled(!can).accessibilityLabel("Cue \(entry.name)")
        }
    }
}

/// The open project has unsaved changes. There is no "Don't save" on the phone.
struct UnsavedSheet: View {
    let model: MacsModel
    @State private var height = 260.0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AVGenSpace.inset) {
                if let question = model.unsavedQuestion {
                    Text("\(question.open) has unsaved changes").font(.avgen.title).accessibilityAddTraits(.isHeader)
                    Text("\(question.next) opens next.").foregroundStyle(Color.avgen.textMuted).padding(.bottom, AVGenSpace.grid)
                }
                Button("Save and switch", action: model.saveAndSwitch).buttonStyle(.avgenPrimary)
                Button("Cancel", action: model.keepOpen).buttonStyle(.avgen)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(AVGenSpace.section).padding(.top, AVGenSpace.card)
            .onGeometryChange(for: Double.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .font(.avgen.body).foregroundStyle(Color.avgen.text)
        .presentationDetents([.height(height)]).presentationDragIndicator(.visible).presentationBackground(Color.avgen.dialog)
    }
}
