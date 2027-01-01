import RemoteCore
import SwiftUI

struct MacListView: View {
    let model: MacsModel
    @State private var leaving: PairedMac?

    var body: some View {
        VStack(spacing: 0) {
            TitleBar(text: "Macs")
            // A list, because only that has swiping. Its rows are drawn as one card.
            List {
                ForEach(model.macs) { mac in
                    Button { model.choose(mac) } label: { row(mac) }
                        .listRowInsets(EdgeInsets(top: AVGenSpace.group, leading: 2 * AVGenSpace.card, bottom: AVGenSpace.group, trailing: 2 * AVGenSpace.card))
                        .listRowBackground(card(isFirst: mac.id == model.macs.first?.id, isLast: mac.id == model.macs.last?.id))
                        // Without the role "destructive", which would take the row away before the question is answered.
                        .swipeActions { Button("Forget") { leaving = mac }.tint(.red) }
                }
                .listRowSeparator(.hidden)
                Button { model.add(by: .camera) } label: { Label("Add a Mac", systemImage: "plus") }
                    .buttonStyle(.avgen).listRowSeparator(.hidden).listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: AVGenSpace.inset, leading: AVGenSpace.card, bottom: AVGenSpace.card, trailing: AVGenSpace.card))
            }
            .listStyle(.plain).scrollContentBackground(.hidden).contentMargins(.top, AVGenSpace.card, for: .scrollContent)
        }
        .alert("Forget \(leaving?.name ?? "")?", isPresented: Binding { leaving != nil } set: { if !$0 { leaving = nil } }, presenting: leaving) { mac in
            Button("Forget", role: .destructive) { model.forget(mac) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("This \(model.kind == .ipad ? "iPad" : "iPhone") must also be removed at the Mac, in Settings, Remote access.")
        }
    }

    private func card(isFirst: Bool, isLast: Bool) -> some View {
        let top = isFirst ? AVGenRadius.card : 0, bottom = isLast ? AVGenRadius.card : 0
        let shape = UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom, topTrailingRadius: top)
        return shape.fill(Color.avgen.card).strokeBorder(Color.avgen.line).padding(.horizontal, AVGenSpace.card)
    }

    private func row(_ mac: PairedMac) -> some View {
        HStack(spacing: AVGenSpace.inset) {
            Image(systemName: "desktopcomputer").foregroundStyle(Color.avgen.textMuted).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(mac.name)
                if let note = note(mac) { Text(note).font(.avgen.caption).foregroundStyle(Color.avgen.textMuted) }
            }
            Spacer(minLength: AVGenSpace.group)
            if model.current?.mac.id == mac.id { LinkLabel(link: model.current?.welcome.link) }
            Image(systemName: "chevron.right").foregroundStyle(Color.avgen.textMuted).accessibilityHidden(true)
        }
        .frame(minHeight: AVGenSpace.touch)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    /// The open project of the connected Mac; of the others, when they were used.
    private func note(_ mac: PairedMac) -> String? {
        if model.current?.mac.id == mac.id { return model.state.parts["project"]?["name"]?.string }
        guard let day = mac.lastUsed else { return nil }
        if Calendar.current.isDateInToday(day) { return "Last used today" }
        if Calendar.current.isDateInYesterday(day) { return "Last used yesterday" }
        return "Last used \(day.formatted(.dateTime.month().day()))"
    }
}
