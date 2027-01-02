import RemoteCore
import SwiftUI

/// An open connection: the header, the pages in their tabs or side by side, and the transport under them.
struct ConnectedView: View {
    private enum Page { case show, controls, setList, orchestrator, messages }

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
            case let arrangement?:
                Group {
                    switch page {
                    case .show, .controls, .setList: ColumnsPage(model: model, arrangement: arrangement)
                    case .orchestrator: OrchestratorPage(model: model)
                    case .messages: MessagesPage(model: model, arrangement: arrangement)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.avgen.panel.ignoresSafeArea())
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onChange(of: showsMeters, initial: true) { model.showMeters($1) }
        .onDisappear { model.showMeters(false) }
        // Here and not on the page: when the window gets wider, another one takes its place before it goes.
        .onChange(of: showsMessages, initial: true) { _, shows in Task { await model.door.show(shows) } }
        .onDisappear { Task { await model.door.show(false) } }
        // Here and not on the cards, so that a sheet stays when the iPad is turned.
        .sheet(isPresented: Binding { model.showStart != nil } set: { if !$0 { model.closeShowStart() } }) { ShowSheet(model: model) }
        .sheet(isPresented: Binding { model.unsavedQuestion != nil } set: { if !$0 { model.keepOpen() } }) { UnsavedSheet(model: model) }
        // The screen stays on while a show runs (section 2).
        .onChange(of: model.readOut.isShowOn, initial: true) { UIApplication.shared.isIdleTimerDisabled = $1 }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private var showsMessages: Bool { page == .messages && model.readOut.can?.contains(.approve) == true }
    private var somethingWaits: Bool { model.readOut.messagesWaiting > 0 }

    /// Nil until the window's width is known.
    private var arrangement: Arrangement? { width.map { Arrangement(width: $0, hasLargestText: textSize.isAccessibilitySize) } }

    /// Whether the Mac's name stands beside the project's and not under it.
    private var isBeside: Bool { (width ?? 0) >= 900 && !textSize.isAccessibilitySize }
    private var isWide: Bool { arrangement != nil && arrangement != .tabs }
    private var showsMeters: Bool { arrangement != nil && (page == .show || isWide && wide.wrappedValue == 0) }

    /// Show, controls and set list are one page in a wide window.
    private var wide: Binding<Int> {
        Binding { page == .orchestrator ? 1 : page == .messages ? 2 : 0 } set: { page = [.show, .orchestrator, .messages][$0] }
    }

    private var pageSwitch: some View { PageSwitch(names: ["Perform", "Orchestrator", "Messages"], chosen: wide, dotted: somethingWaits ? 2 : nil) }

    private var tabs: some View {
        TabView(selection: $page) {
            Tab(value: Page.show) { tab(ShowPage(model: model)) } label: { TabLabel(name: "Show", symbol: "dot.radiowaves.left.and.right") }
            Tab(value: Page.controls) { tab(ControlsPage(model: model)) } label: { TabLabel(name: "Controls", symbol: "slider.horizontal.3") }
            Tab(value: Page.setList) { tab(SetListPage(model: model)) } label: { TabLabel(name: "Set list", symbol: "music.note.list") }
            // The transport is only on the first three (section 2).
            Tab(value: Page.orchestrator) { OrchestratorPage(model: model).background(Color.avgen.panel.ignoresSafeArea()) } label: { TabLabel(name: "Orchestrator", symbol: "sparkles") }
            Tab(value: Page.messages) { MessagesPage(model: model, arrangement: .tabs).background(Color.avgen.panel.ignoresSafeArea()) } label: { TabLabel(name: "Messages", symbol: "message", dotted: somethingWaits ? (page == .messages ? .avgen.accent : .primary) : nil) }
                .accessibilityValue(somethingWaits ? "Something waits" : "")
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
                if isWide { pageSwitch.padding(.bottom, AVGenSpace.group) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .top) {
                // Beside the name where there is room, as drawn.
                let layout = isBeside ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: AVGenSpace.inset)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                layout {
                    project
                    below
                }
                .frame(maxWidth: .infinity, minHeight: isBeside ? PageSwitch.height : nil, alignment: .leading)
                if isWide { pageSwitch.padding(.bottom, AVGenSpace.inset) }
                link.padding(.top, isWide ? 0 : AVGenSpace.grid).frame(maxWidth: isWide ? .infinity : nil, minHeight: isWide ? PageSwitch.height : nil, alignment: .trailing)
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
            .frame(minHeight: AVGenSpace.touch, alignment: isBeside ? .leading : .topLeading).padding(.top, isBeside ? 0 : AVGenSpace.grid)
            .accessibilityElement(children: .ignore).accessibilityLabel("Show on").accessibilityValue(time).accessibilityAddTraits(.updatesFrequently)
        }
    }

    private var macs: some View {
        Button(action: model.showList) {
            Text(mac).font(.avgen.caption).foregroundStyle(Color.avgen.textMuted).multilineTextAlignment(.leading)
                .frame(minWidth: AVGenSpace.touch, minHeight: AVGenSpace.touch, alignment: isBeside ? .leading : .topLeading).padding(.top, isBeside ? 0 : AVGenSpace.grid).contentShape(.rect)
        }
        .accessibilityLabel("\(mac), show all Macs")
    }

    private var mac: String { model.shown?.name ?? "" }
}

/// Outlined as drawn; the system would fill it.
private struct TabLabel: View {
    let name: String, symbol: String
    /// The color of the mark under its dot. Nil: no dot.
    var dotted: Color?
    @Environment(\.self) private var surroundings

    var body: some View {
        if let dotted, let image = picture(dotted) {
            Label { Text(name) } icon: { Image(uiImage: image) }
        } else {
            Label(name, systemImage: symbol).environment(\.symbolVariants, .none)
        }
    }

    /// The tab bar paints a symbol in one color, so the one with the dot is a finished picture.
    /// Its size is fixed, because the tab bar's own pictures don't grow with the text either.
    private func picture(_ color: Color) -> UIImage? {
        let colors = [Color.avgen.accent, color].map { UIColor(cgColor: $0.resolve(in: surroundings).cgColor) }
        let look = UIImage.SymbolConfiguration(pointSize: 17, weight: .regular, scale: .large).applying(UIImage.SymbolConfiguration(paletteColors: colors))
        guard let symbol = UIImage(systemName: "\(symbol).badge", withConfiguration: look) else { return nil }
        return UIGraphicsImageRenderer(size: symbol.size).image { _ in symbol.draw(at: .zero) }.withRenderingMode(.alwaysOriginal)
    }
}
