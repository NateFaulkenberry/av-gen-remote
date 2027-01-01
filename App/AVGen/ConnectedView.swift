import RemoteCore
import SwiftUI

/// The header of an open connection. The pages under it come with the read-out (handoff section 12, step 4).
struct ConnectedView: View {
    let model: MacsModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(model.state.parts["project"]?["name"]?.string ?? "No project").font(.avgen.title).accessibilityAddTraits(.isHeader)
                    Button(action: model.showList) {
                        Text(mac).font(.avgen.caption).foregroundStyle(Color.avgen.textMuted)
                            .frame(minWidth: AVGenSpace.touch, minHeight: AVGenSpace.touch, alignment: .topLeading).padding(.top, AVGenSpace.grid).contentShape(.rect)
                    }
                    .accessibilityLabel("\(mac), show all Macs")
                }
                Spacer()
                LinkLabel(link: model.current?.welcome.link).padding(.top, AVGenSpace.grid)
            }
            .padding(.horizontal, AVGenSpace.section).padding(.top, AVGenSpace.inset)
            Rectangle().fill(Color.avgen.line).frame(height: 1)
            Spacer()
        }
    }

    private var mac: String { model.current?.mac.name ?? "" }
}
