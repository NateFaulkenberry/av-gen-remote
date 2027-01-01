import RemoteCore
import SwiftUI

/// An open connection: the header, the page and the position. The other pages and the tabs come with section 12, steps 5 and 6.
struct ConnectedView: View {
    let model: MacsModel
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, AVGenSpace.section).padding(.top, AVGenSpace.inset)
                // It is always in view, so it can't grow without end: the page under it needs the room.
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            Rectangle().fill(Color.avgen.line).frame(height: 1)
            ShowPage(model: model)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { PositionBar(model: model) }
    }

    /// At the largest sizes one under the other, so that no word is broken.
    @ViewBuilder private var header: some View {
        if textSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                project
                link
                macs
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    project
                    macs
                }
                Spacer()
                link.padding(.top, AVGenSpace.grid)
            }
        }
    }

    private var project: some View { Text(model.readOut.project ?? "No project").font(.avgen.title).lineLimit(2).accessibilityAddTraits(.isHeader) }
    private var link: some View { LinkLabel(link: model.shown?.link, liveness: model.liveness) }

    private var macs: some View {
        Button(action: model.showList) {
            Text(mac).font(.avgen.caption).foregroundStyle(Color.avgen.textMuted).multilineTextAlignment(.leading)
                .frame(minWidth: AVGenSpace.touch, minHeight: AVGenSpace.touch, alignment: .topLeading).padding(.top, AVGenSpace.grid).contentShape(.rect)
        }
        .accessibilityLabel("\(mac), show all Macs")
    }

    private var mac: String { model.shown?.name ?? "" }
}
