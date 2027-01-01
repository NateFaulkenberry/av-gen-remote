import RemoteCore
import SwiftUI

/// How the pages stand, by the width of the window and not by the device (handoff section 2.6).
enum Arrangement: Equatable {
    /// The phone's: one page at a time.
    case tabs
    /// docs/drawings/k8.
    case two(left: CGFloat, tilesInARow: Int)
    /// screens/8.
    case three

    /// Left and right of the header and the columns.
    var margin: CGFloat { self == .three ? 24 : AVGenSpace.section }

    init(width: CGFloat, hasLargestText: Bool) {
        // At the largest sizes a narrow column would break words, so there is one column fewer.
        if width >= 1100, !hasLargestText { self = .three } else
        if width >= (hasLargestText ? 1100 : 700) { self = width < 900 ? .two(left: 330, tilesInARow: 2) : .two(left: 380, tilesInARow: 4) } else { self = .tabs }
    }
}

/// Show, controls, set list and read-out side by side. Each column scrolls by itself, so the others stay in view.
struct ColumnsPage: View {
    let model: MacsModel, arrangement: Arrangement

    private var gap: CGFloat { arrangement == .three ? AVGenSpace.card : AVGenSpace.inset }
    private var margin: CGFloat { arrangement.margin }

    var body: some View {
        HStack(alignment: .top, spacing: gap) {
            switch arrangement {
            case .three:
                column {
                    show
                    NowCards(model: model)
                }
                .frame(width: 300)
                column { controls }
                column { setList }.frame(width: 360)
            case .two(let left, let tilesInARow):
                column {
                    show
                    setList
                }
                .frame(width: left)
                column {
                    controls
                    NowCards(model: model, tilesInARow: tilesInARow)
                }
            case .tabs: EmptyView()
            }
        }
        .padding(.horizontal, margin)
        .safeAreaInset(edge: .bottom, spacing: 0) { BottomBar { PositionBar(model: model, maxWidth: .infinity, margin: margin) } }
    }

    private func column(@ViewBuilder _ cards: () -> some View) -> some View {
        ScrollView { VStack(spacing: AVGenSpace.inset, content: cards).padding(.vertical, AVGenSpace.card) }
            .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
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
