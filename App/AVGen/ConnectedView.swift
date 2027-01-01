import RemoteCore
import SwiftUI

/// An open connection: the header, the pages in their tabs or side by side, and the transport under them.
struct ConnectedView: View {
    private enum Page { case show, controls, setList }

    let model: MacsModel
    /// Kept while the window is wide, for when it is narrow again.
    @State private var page = Page.show
    @State private var width: CGFloat?
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, arrangement?.margin ?? AVGenSpace.section).padding(.top, AVGenSpace.inset)
                // It is always in view, so it can't grow without end: the page under it needs the room.
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            Rectangle().fill(model.readOut.isShowOn ? Color.avgen.live : Color.avgen.line).frame(height: model.readOut.isShowOn ? 3 : 1)
            switch arrangement {
            case nil: Color.clear
            case .tabs: tabs
            case let arrangement?: ColumnsPage(model: model, arrangement: arrangement).background(Color.avgen.panel.ignoresSafeArea())
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onChange(of: arrangement != nil && (arrangement != .tabs || page == .show), initial: true) { model.showMeters($1) }
        .onDisappear { model.showMeters(false) }
        // Here and not on the cards, so that a sheet stays when the iPad is turned.
        .sheet(isPresented: Binding { model.showStart != nil } set: { if !$0 { model.closeShowStart() } }) { ShowSheet(model: model) }
        .sheet(isPresented: Binding { model.unsavedQuestion != nil } set: { if !$0 { model.keepOpen() } }) { UnsavedSheet(model: model) }
        // The screen stays on while a show runs (section 2).
        .onChange(of: model.readOut.isShowOn, initial: true) { UIApplication.shared.isIdleTimerDisabled = $1 }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    /// Nil until the window's width is known.
    private var arrangement: Arrangement? { width.map { Arrangement(width: $0, hasLargestText: textSize.isAccessibilitySize) } }

    private var tabs: some View {
        TabView(selection: $page) {
            Tab("Show", systemImage: "dot.radiowaves.left.and.right", value: .show) { tab(ShowPage(model: model)) }
            Tab("Controls", systemImage: "slider.horizontal.3", value: .controls) { tab(ControlsPage(model: model)) }
            Tab("Set list", systemImage: "music.note.list", value: .setList) { tab(SetListPage(model: model)) }
        }
        .tint(Color.avgen.accent)
        // The tabs are at the bottom on the iPad as well, as on the phone (section 2.6).
        .environment(\.horizontalSizeClass, .compact)
    }

    private func tab(_ content: some View) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) { BottomBar { PositionBar(model: model) } }
            .background(Color.avgen.panel.ignoresSafeArea())
    }

    /// At the largest sizes one under the other, so that no word is broken.
    @ViewBuilder private var header: some View {
        if textSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                project
                link
                below
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .top) {
                // Beside the name where there is room, as drawn.
                let layout = (width ?? 0) >= 900 ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: AVGenSpace.inset)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                layout {
                    project
                    below
                }
                Spacer()
                link.padding(.top, AVGenSpace.grid)
            }
        }
    }

    /// With a dot while it has unsaved changes.
    private var project: some View {
        let name = model.readOut.project ?? "No project"
        return HStack(spacing: AVGenSpace.group) {
            Text(name).font(.avgen.title).lineLimit(2)
            if model.readOut.isUnsaved { Circle().fill(Color.avgen.dirty).frame(width: 8, height: 8) }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(model.readOut.isUnsaved ? "\(name), unsaved changes" : name)
        .accessibilityAddTraits([.isHeader, .isStaticText])
    }
    private var link: some View { LinkLabel(link: model.shown?.link, liveness: model.liveness) }

    /// During a show its time stands where the Mac's name was, so there is no way to the list then (section 2.4).
    @ViewBuilder private var below: some View { if model.readOut.isShowOn { showTime } else { macs } }

    private var showTime: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let time = ShowTime.text(model.showTime(at: .now) ?? 0)
            HStack(spacing: AVGenSpace.group) {
                Text("SHOW ON").font(.avgen.caption.weight(.semibold)).foregroundStyle(.white)
                    .padding(.horizontal, AVGenSpace.group).padding(.vertical, 2).background(Color.avgen.live, in: .rect(cornerRadius: AVGenSpace.grid))
                Text(time).font(.avgen.value).foregroundStyle(Color.avgen.textMuted).old(model.liveness != .live)
            }
            .frame(minHeight: AVGenSpace.touch, alignment: .topLeading).padding(.top, AVGenSpace.grid)
            .accessibilityElement(children: .ignore).accessibilityLabel("Show on").accessibilityValue(time).accessibilityAddTraits(.updatesFrequently)
        }
    }

    private var macs: some View {
        Button(action: model.showList) {
            Text(mac).font(.avgen.caption).foregroundStyle(Color.avgen.textMuted).multilineTextAlignment(.leading)
                .frame(minWidth: AVGenSpace.touch, minHeight: AVGenSpace.touch, alignment: .topLeading).padding(.top, AVGenSpace.grid).contentShape(.rect)
        }
        .accessibilityLabel("\(mac), show all Macs")
    }

    private var mac: String { model.shown?.name ?? "" }
}
