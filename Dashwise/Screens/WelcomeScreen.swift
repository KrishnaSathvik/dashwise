import DashwiseKit
import SwiftUI

/// The first thing a new driver sees: what the app is, in one look and three steps. Then straight to the lights.
struct WelcomeScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var textSize
    let start: () -> Void
    var body: some View {
        Screen(hasBack: false, bar: { EmptyView() }, page: {
            HStack(spacing: 9) {
                Lamp(app.library.art["engine"], .yellow, height: 15, maxWidth: 22).frame(width: 34, height: 34).background(Look.dash, in: .rect(cornerRadius: 10))
                Text("Dashwise").type(20, 700).accessibilityIdentifier("app-name")
            }
            .padding(.top, 8).padding(.bottom, 18).accessibilityElement(children: .combine)
            if !textSize.isAccessibilitySize { example.padding(.bottom, 24) }
            Text("See a light on your dash? Find out what it means.").headline(32).tracking(-0.6).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 16) {
                step(1, "Tap the light you see", "Or take a photo of your dash")
                step(2, "Find out if you can keep driving", "And what the light means, in plain words")
                step(3, "Know what to do next", "Fix it, get it checked or call for help")
            }
            .padding(.top, 20)
        }, foot: {
            VStack(spacing: 10) {
                Button("Show me the lights", action: start).buttonStyle(.main).accessibilityIdentifier("start-app")
                Text("No account needed. Works without internet.").type(15).foregroundStyle(Look.soft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        })
    }
    /// One real light with the start of its real answer, so the picture shows what the app does.
    private var example: some View {
        DashPanel(hasTicks: true) {
            VStack(spacing: 16) {
                VStack(spacing: 10) {
                    Lamp(app.library.art["tire"], .yellow, height: 74, maxWidth: 110)
                    Text("Low tire pressure").type(17, 600)
                }
                HStack(spacing: 11) {
                    Glyph(.wheel, size: 21, color: Look.onDash)
                    VStack(alignment: .leading, spacing: 0) { Text("Can I keep driving?").type(13).foregroundStyle(Look.dim); Text("Stop somewhere safe first").type(15, 600) }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14).padding(.vertical, 9).background(Look.panel, in: .rect(cornerRadius: Look.Corner.tile)).padding(.horizontal, 34)
            }
            .padding(.vertical, 20)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("An example: the low tire pressure light, and if you can keep driving")
    }
    private func step(_ n: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(n)").type(15, 600).foregroundStyle(Look.onTint).frame(minWidth: 30, minHeight: 30).background(Look.tint, in: .circle)
            VStack(alignment: .leading, spacing: 1) { Text(title).type(17, 600); Text(detail).type(15).foregroundStyle(Look.soft) }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
