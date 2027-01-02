import RemoteCore
import SwiftUI

/// How the pages stand, by the width of the window and not by the device (handoff section 2.6).
enum Arrangement: Equatable {
    /// The phone's: one page at a time.
    case tabs
    /// docs/drawings/k8.
    case two(left: CGFloat)
    /// screens/8.
    case three

    /// Left and right of the header and the columns.
    var margin: CGFloat { self == .three ? 24 : AVGenSpace.section }

    init(width: CGFloat, hasLargestText: Bool) {
        // At the largest sizes a narrow column would break words, so there is one column fewer.
        if width >= 1100, !hasLargestText { self = .three } else
        if width >= (hasLargestText ? 1100 : 700) { self = width < 900 ? .two(left: 330) : .two(left: 380) } else { self = .tabs }
    }
}

/// Show, controls, set list and read-out side by side. Each column scrolls by itself, so the others stay in view.
struct ColumnsPage: View {
    /// Where the tiles stand: under the controls, or under the set list when there is no room for them there.
    private enum Place { case controls, setList }
    private struct Heights: Equatable { var column = 0.0, controls = 0.0, setList = 0.0, tiles = 0.0 }

    let model: MacsModel, arrangement: Arrangement
    @State private var heights = Heights()
    @State private var place = Place.controls
    /// The project it was last decided for.
    @State private var decided: String?

    private var gap: CGFloat { arrangement == .three ? AVGenSpace.card : AVGenSpace.inset }
    private var margin: CGFloat { arrangement.margin }

    var body: some View {
        // The transport stands under the columns and not over them, so it never hides anything.
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: gap) {
                switch arrangement {
                case .three:
                    column {
                        show
                        NowCard(model: model)
                    }
                    .frame(width: 300)
                    column { withTiles(.controls, \.controls) { controls } }
                    column { withTiles(.setList, \.setList) { setList } }.frame(width: 360)
                case .two(let left):
                    column {
                        withTiles(.setList, \.setList) {
                            show
                            setList
                        }
                    }
                    .frame(width: left)
                    column {
                        withTiles(.controls, \.controls) {
                            controls
                            NowCard(model: model)
                        }
                    }
                case .tabs: EmptyView()
                }
            }
            .padding(.horizontal, margin)
            .onGeometryChange(for: Double.self) { $0.size.height } action: { heights.column = $0 }
            PositionBar(model: model, maxWidth: .infinity, margin: margin)
        }
        .onChange(of: heights) { decide() }
    }

    private func column(@ViewBuilder _ cards: () -> some View) -> some View {
        ScrollView { VStack(spacing: AVGenSpace.inset, content: cards).padding(.vertical, AVGenSpace.card) }
            .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
            // What goes on below fades out at the edge.
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [Color.avgen.panel.opacity(0), Color.avgen.panel], startPoint: .top, endPoint: .bottom).frame(height: AVGenSpace.card).allowsHitTesting(false)
            }
    }

    /// The cards of a column, and the tiles under them if this is their place.
    @ViewBuilder private func withTiles(_ here: Place, _ height: WritableKeyPath<Heights, Double>, @ViewBuilder _ cards: () -> some View) -> some View {
        VStack(spacing: AVGenSpace.inset, content: cards).onGeometryChange(for: Double.self) { $0.size.height } action: { heights[keyPath: height] = $0 }
        if place == here {
            SpeedTiles(model: model, inARow: arrangement == .two(left: 380) && here == .controls ? 4 : 2)
                .onGeometryChange(for: Double.self) { $0.size.height } action: { if $0 > 0 { heights.tiles = $0 } }
        }
    }

    /// They stay where they are as long as they fit, so that nothing jumps when a line comes or goes. Another project decides anew.
    private func decide() {
        // "Cancel" stands under the set list only for that while.
        guard heights.column > 0, heights.tiles > 0, model.readOut.loading == nil else { return }
        func fits(_ cards: Double) -> Bool { cards + AVGenSpace.inset + heights.tiles + 2 * AVGenSpace.card <= heights.column }
        let project = model.readOut.openEntry ?? model.readOut.project
        if project == decided, fits(place == .controls ? heights.controls : heights.setList) { return }
        decided = project
        place = !fits(heights.controls) && fits(heights.setList) ? .setList : .controls
    }

    /// The one notice of the page stands with the show (section 2.5).
    @ViewBuilder private var show: some View {
        PageNotice(model: model, saysWhoWaits: true, saysWhatTheMacAsks: true, more: model.setListNotice)
        if model.readOut.can != nil { ShowCard(model: model) }
    }

    @ViewBuilder private var controls: some View {
        if let can = model.readOut.can {
            if !can.contains(.control) { off("Controls") } else
            if model.readOut.controls.isEmpty, model.readOut.states.isEmpty, model.readOut.presets.isEmpty { EmptyCard(title: "Controls", text: "No controls in this project", more: nil) } else { ControlsCards(model: model, title: "Controls") }
        }
    }

    @ViewBuilder private var setList: some View {
        if let can = model.readOut.can {
            if !can.contains(.control) { off("Set list") } else
            if model.readOut.setList.isEmpty { EmptyCard(title: "Set list", text: "The set list is empty", more: nil) } else { SetListCard(model: model, title: "Set list") }
        }
    }

    private func off(_ title: String) -> some View {
        EmptyCard(title: title, text: "\"Control\" is off", more: "Turn it on for this \(model.kind.name(typed: "")) at the Mac, in Settings, Remote access.")
    }
}

/// What scrolls under it fades away.
struct BottomBar<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content.frame(maxWidth: .infinity).background {
            LinearGradient(stops: [.init(color: Color.avgen.panel.opacity(0), location: 0), .init(color: Color.avgen.panel, location: 0.5)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea().allowsHitTesting(false)
        }
    }
}
