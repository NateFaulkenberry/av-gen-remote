import RemoteCore
import SwiftUI

/// An open connection: the header, the pages in their tabs, and the transport above the tabs.
struct ConnectedView: View {
    let model: MacsModel
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, AVGenSpace.section).padding(.top, AVGenSpace.inset)
                // It is always in view, so it can't grow without end: the page under it needs the room.
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            Rectangle().fill(model.readOut.isShowOn ? Color.avgen.live : Color.avgen.line).frame(height: model.readOut.isShowOn ? 3 : 1)
            TabView {
                Tab("Show", systemImage: "dot.radiowaves.left.and.right") { page(ShowPage(model: model)) }
                Tab("Controls", systemImage: "slider.horizontal.3") { page(ControlsPage(model: model)) }
                Tab("Set list", systemImage: "music.note.list") { page(SetListPage(model: model)) }
            }
            .tint(Color.avgen.accent)
            // The tabs are at the bottom on the iPad as well, as on the phone (section 2.6).
            .environment(\.horizontalSizeClass, .compact)
        }
        // The screen stays on while a show runs (section 2).
        .onChange(of: model.readOut.isShowOn, initial: true) { UIApplication.shared.isIdleTimerDisabled = $1 }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func page(_ content: some View) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                PositionBar(model: model).background {
                    // What scrolls under the transport and the tabs fades away.
                    LinearGradient(stops: [.init(color: Color.avgen.panel.opacity(0), location: 0), .init(color: Color.avgen.panel, location: 0.5)], startPoint: .top, endPoint: .bottom)
                        .ignoresSafeArea().allowsHitTesting(false)
                }
            }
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
                VStack(alignment: .leading, spacing: 0) {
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
