import DashwiseKit
import SwiftUI

/// The Help tab. Calling comes first, then who is near, getting safe, and what happened.
struct HelpScreen: View {
    @Environment(AppModel.self) private var app
    var isTab = true
    var body: some View {
        Screen("Help on the road", hasBack: !isTab) {
            VStack(spacing: 10) {
                CallButton(kind: .filled)
                LocationButton()
            }
            .padding(.horizontal, 16 - Look.side).padding(.bottom, 14)
            NearbyCard(all: [.tow, app.guide.make == "Tesla" ? .tesla : .shop])
            SectionTitle("First, get safe")
            Steps(steps: ["Pull over, away from traffic", "Turn on your hazard lights", "Get everyone out on the side away from cars"])
            SectionTitle("What happened?")
            Card { ForEach(ordered) { e in Row(id: "emergency-" + e.id) { app.open(.emergency(e.id)) } label: { RowLabel(title: e.name) { RowIcon(e.icon) } } } }
            if app.guide.isGeneral { GeneralNote().padding(.top, 14) }
        }
    }
    private var ordered: [Emergency] {
        let first = ["flat", "dead-battery", "overheat", "brake-trouble", "oil-pressure", "out-of-charge", "wont-start", "crash", "blowout"]
        return app.guide.allEmergencies.enumerated().sorted { (first.firstIndex(of: $0.element.id) ?? 50 + $0.offset) < (first.firstIndex(of: $1.element.id) ?? 50 + $1.offset) }.map(\.element)
    }
}

extension Emergency {
    var icon: String {
        ["flat": "tirepressure", "blowout": "tirepressure", "dead-battery": "minus.plus.batteryblock", "overheat": "thermometer.high", "oil-pressure": "drop", "brake-trouble": "brakesignal", "engine-stop": "power", "wont-start": "key",
         "key-dead": "key", "locked-out": "lock", "gear-stuck": "parkingsign", "tow": "truck.box", "fuel-door": "fuelpump", "crash": "car", "stuck": "snowflake", "trunk": "shippingbox", "tailgate": "shippingbox",
         "hood-no-power": "bolt.slash", "out-of-charge": "bolt.car", "doors-no-power": "door.left.hand.closed", "flooded": "water.waves"][id] ?? "wrench.adjustable"
    }
}

struct Triangle: Shape { func path(in r: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.closeSubpath() } } }


struct EmergencyScreen: View {
    @Environment(AppModel.self) private var app
    let id: String
    var body: some View {
        if let e = app.guide.emergency(id) ?? app.library.general.emergency(id) {
            Screen(e.name, bar: { SpeakButton(text: ([e.name + ".", e.warn ?? ""] + e.steps).joined(separator: " ")) }, page: {
                if let w = e.warn {
                    HStack(alignment: .top, spacing: 12) { Glyph(.warning, size: 22, color: Look.stop); Text(w).type(17, 600).foregroundStyle(Look.stop).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0) }
                        .padding(16).background(Look.stopTint, in: .rect(cornerRadius: Look.Corner.card)).padding(.horizontal, 16 - Look.side).padding(.bottom, 14)
                }
                Steps(steps: e.steps.map { $0.hasSuffix(".") ? String($0.dropLast()) : $0 })
                SourceLine(source: e.source).padding(.top, 8)
                if app.guide.isGeneral { GeneralNote() }
            }, foot: { HelpButtons(kind: e.isStop ? .stop : .filled) })
        }
    }
}

/// Where to read it yourself: the page in the book, and the book online.
struct SourceScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL
    let source: Source
    var body: some View {
        let own = source.car.flatMap { id in app.library.guides.first { $0.id == id } } ?? app.guide
        let book = own.isGeneral ? source.car.flatMap { app.library.general.sources?[$0] } : own.manual
        Screen("Where this comes from", page: {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "book").font(.system(size: 26, weight: .medium)).foregroundStyle(Look.green)
                Text(book?.title ?? "Several owner\u{2019}s manuals").type(20, 650).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 14)
            if own.isGeneral, book == nil {
                Para("This is general advice for any car. We only say what at least two of these agree on.").padding(.bottom, 14)
                Card { ForEach((app.library.general.sources ?? [:]).values.sorted { $0.title < $1.title }, id: \.self) { b in Line(b.title) } }
            } else {
                Card {
                    if let p = source.pages, !p.isEmpty { Fact(label: p.count == 1 ? "Page" : "Pages", text: Library.list(p)) }
                    if let s = source.section, !s.isEmpty { Fact(label: "Chapter", text: s) }
                    if let r = book?.read { Fact(label: "We read it", text: Self.day(r)) }
                }
                if let p = source.pages?.first { Para("The first number is the chapter. Look for \(p) at the bottom of the page in the book in your car.").padding(.top, 14) }
            }
            Para("We wrote the answer in our own words. If the book in your car says something else, go by the book.").padding(.top, 12)
        }, foot: {
            if let text = source.url ?? book?.url, let url = URL(string: text) {
                VStack(spacing: 8) {
                    if !app.isOnline { Text("You need a connection for this.").type(15).foregroundStyle(Look.soft) }
                    Button("Open it online") { openURL(url) }.buttonStyle(.main).disabled(!app.isOnline).accessibilityIdentifier("open-manual")
                }
            }
        })
    }
    static func day(_ iso: String) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        return f.date(from: iso).map { $0.formatted(date: .long, time: .omitted) } ?? iso
    }
}

