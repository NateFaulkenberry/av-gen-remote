import SwiftUI

@main
struct AVGenApp: App {
    var body: some Scene {
        WindowGroup { NoMacView() }
    }
}

/// The first screen. Its buttons come with pairing (handoff section 12, step 3).
struct NoMacView: View {
    var body: some View {
        VStack(spacing: AVGenSpace.section) {
            Image(.logo).resizable().scaledToFit().frame(width: 200).accessibilityLabel("AV Gen")
            Text("No Mac yet").font(.avgen.title).foregroundStyle(Color.avgen.text).accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.avgen.panel)
    }
}
