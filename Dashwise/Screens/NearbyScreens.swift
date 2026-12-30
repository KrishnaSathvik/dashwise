import DashwiseKit
import SwiftUI

/// What someone may need near them. Apple Maps finds it. We name no company, because we don't know any of them.
enum Nearby { case tow, shop, tesla
    var title: String { switch self { case .tow: "Find a tow truck"; case .shop: "Find a repair shop"; case .tesla: "Find Tesla service" } }
    var icon: String { switch self { case .tow: "truck.box"; case .shop, .tesla: "wrench.adjustable" } }
    var search: String { switch self { case .tow: "tow truck"; case .shop: "auto repair shop"; case .tesla: "Tesla service center" } }
    var url: URL { var c = URLComponents(string: "https://maps.apple.com/")!; c.queryItems = [URLQueryItem(name: "q", value: search)]; return c.url! }
}

/// Opens Maps, and says what else works when there is no connection.
private struct MapsOpener: ViewModifier {
    @Environment(\.openURL) private var openURL
    @Binding var wanted: Nearby?
    @Environment(AppModel.self) private var app
    @State private var isOffline = false
    @State private var last = Nearby.tow
    func body(content: Content) -> some View {
        content
            .onChange(of: wanted) { _, new in
                guard let new else { return }
                last = new; wanted = nil
                if app.isOnline { openURL(new.url) } else { isOffline = true }
            }
            .alert("No connection right now", isPresented: $isOffline) {
                Button("Open Maps anyway") { openURL(last.url) }
                Button("OK", role: .cancel) {}
            } message: { Text("Maps needs a connection to find one. In danger? Call 911. It can work even when your own network doesn\u{2019}t. For a tow, call the number on your insurance card or your auto club.") }
    }
}
extension View { func opensMaps(_ wanted: Binding<Nearby?>) -> some View { modifier(MapsOpener(wanted: wanted)) } }

/// Lines that search Maps for help near the driver.
struct NearbyCard: View {
    let all: [Nearby]
    @State private var wanted: Nearby?
    var body: some View {
        Card { ForEach(all, id: \.self) { n in Row(id: "nearby-\(n)") { wanted = n } label: { RowLabel(title: n.title + " nearby", detail: "Opens Maps") { RowIcon(n.icon) } } } }.opensMaps($wanted)
            .task { if Launch.open == "help:tow", all.contains(.tow) { wanted = .tow } }
    }
}

/// Shown under every answer that sends the driver to someone who can check or fix it.
struct ShopCard: View {
    @Environment(AppModel.self) private var app
    let action: String
    let steps: [String]
    var body: some View { if Shop.isNeeded(action: action, steps: steps) { NearbyCard(all: [app.guide.make == "Tesla" ? .tesla : .shop]).padding(.top, 16) } }
}

struct TowButton: View {
    @State private var wanted: Nearby?
    var body: some View { Button(Nearby.tow.title) { wanted = .tow }.buttonStyle(.tinted).accessibilityIdentifier("find-tow").opensMaps($wanted) }
}
