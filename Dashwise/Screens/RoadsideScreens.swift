import DashwiseKit
import SwiftUI

struct RoadsideScreen: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Screen { Text("Help at the roadside") } dash: { HazardButton().padding(.top, 10).padding(.bottom, 34) } page: {
            Text("First, get safe").headline().padding(.top, 24).padding(.bottom, 12)
            Steps(steps: ["Pull over, away from traffic", "Turn on your hazard lights", "Get everyone out on the side away from cars"])
            SectionTitle("What happened?")
            Rule()
            ForEach(ordered) { e in Row(id: "emergency-" + e.id) { app.open(.emergency(e.id)) } label: { RowLabel(e.name) } }
            if app.guide.isGeneral { GeneralNote().padding(.top, 14) }
        } foot: { HelpButtons() }
    }
    private var ordered: [Emergency] {
        let first = ["flat", "dead-battery", "overheat", "brake-trouble", "oil-pressure", "out-of-charge", "wont-start", "crash", "blowout"]
        return app.guide.allEmergencies.enumerated().sorted { (first.firstIndex(of: $0.element.id) ?? 50 + $0.offset) < (first.firstIndex(of: $1.element.id) ?? 50 + $1.offset) }.map(\.element)
    }
}

/// The button every car has.
struct HazardButton: View {
    @Environment(\.accessibilityDimFlashingLights) private var noFlashing
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.55)) { t in
            let on = noFlashing || Launch.isStill || Int(t.date.timeIntervalSinceReferenceDate / 0.55) % 2 == 0
            ZStack {
                RoundedRectangle(cornerRadius: 20).fill(Color(hex: 0x1B1B1F)).strokeBorder(Color(hex: 0x3C3D44), lineWidth: 2)
                Triangle().stroke(Look.red.opacity(on ? 1 : 0.35), style: StrokeStyle(lineWidth: 6, lineJoin: .round)).padding(EdgeInsets(top: 22, leading: 32, bottom: 26, trailing: 32))
                    .shadow(color: Look.red.opacity(on ? 0.7 : 0), radius: 12)
                Triangle().stroke(Look.red.opacity(on ? 1 : 0.35), style: StrokeStyle(lineWidth: 4, lineJoin: .round)).padding(EdgeInsets(top: 45, leading: 52, bottom: 38, trailing: 52))
            }
            .frame(width: 148, height: 118)
        }
        .accessibilityElement().accessibilityLabel("The hazard light button, a red triangle")
    }
}
struct Triangle: Shape { func path(in r: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.closeSubpath() } } }

struct EmergencyScreen: View {
    @Environment(AppModel.self) private var app
    let id: String
    var body: some View {
        if let e = app.guide.emergency(id) ?? app.library.general.emergency(id) {
            Screen {
                HStack { Spacer(); Button { app.voice.toggle(([e.name + ".", e.warn ?? ""] + e.steps).joined(separator: " ")) } label: { Glyph(app.voice.isSpeaking ? .stop : .speaker, size: 24, color: .white).frame(width: 44, height: 44, alignment: .trailing) }.buttonStyle(Quiet()).accessibilityLabel(app.voice.isSpeaking ? "Stop reading" : "Read it aloud") }
            } dash: {
                Text(e.name).font(Archivo.fixed(34, 720, 96)).tracking(-0.9).foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Look.side).padding(.top, 6).padding(.bottom, 24).accessibilityAddTraits(.isHeader)
            } page: {
                if let w = e.warn { Text(w).type(18, 640).fixedSize(horizontal: false, vertical: true).padding(.top, 20).padding(.bottom, 18) } else { Color.clear.frame(height: 20) }
                Steps(steps: e.steps.map { $0.hasSuffix(".") ? String($0.dropLast()) : $0 })
                if app.guide.isGeneral { GeneralNote().padding(.top, 14) }
                SourceLine(source: e.source).padding(.top, 8)
            } foot: { HelpButtons() }
            .onDisappear { app.voice.stop() }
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
        Screen { Text("Where this comes from") } dash: { BookPicture(pages: source.pages ?? [], section: source.section).padding(.top, 14).padding(.bottom, 30) } page: {
            Text(book?.title ?? "What several owner\u{2019}s manuals agree on").headline(28).padding(.top, 22)
            if own.isGeneral, book == nil {
                Para("For cars whose manual we haven\u{2019}t read, we only say what at least two of these agree on.").padding(.top, 10).padding(.bottom, 10)
                Rule()
                ForEach((app.library.general.sources ?? [:]).values.sorted { $0.title < $1.title }, id: \.self) { b in Text(b.title).type(16, 560).fixedSize(horizontal: false, vertical: true).padding(.vertical, 10); Rule() }
            } else {
                VStack(spacing: 0) {
                    if let p = source.pages, !p.isEmpty { Fact(label: p.count == 1 ? "Page" : "Pages", text: Library.list(p)) }
                    if let s = source.section, !s.isEmpty { Fact(label: "Chapter", text: s) }
                    if let r = book?.read { Fact(label: "We read it", text: Self.day(r)) }
                }
                .padding(.top, 12)
                if let p = source.pages?.first { Para("The first number is the chapter. Look for \(p) at the bottom of the page in the book in your car.").padding(.top, 14) }
            }
            Para("We wrote the answer in our own words. If the book in your car says something else, go by the book.").padding(.top, 12)
        } foot: {
            if let text = source.url ?? book?.url, let url = URL(string: text) {
                VStack(spacing: 8) {
                    if !app.isOnline { Text("You need a connection for this.").type(14.5).foregroundStyle(Look.soft) }
                    Button("Open it online") { openURL(url) }.buttonStyle(.main).disabled(!app.isOnline).accessibilityIdentifier("open-manual")
                }
            }
        }
    }
    static func day(_ iso: String) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        return f.date(from: iso).map { $0.formatted(date: .long, time: .omitted) } ?? iso
    }
}

/// An open book with the page that matters.
private struct BookPicture: View {
    let pages: [String]
    let section: String?
    var body: some View {
        HStack(spacing: 2) { leaf(false); leaf(true) }.frame(width: 250, height: 156).accessibilityHidden(true)
    }
    private func leaf(_ isRight: Bool) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            if isRight { Text(pages.isEmpty ? (section ?? "") : "").font(Archivo.fixed(10.5, 700)).foregroundStyle(Look.ink).lineLimit(3) }
            ForEach(0..<(isRight ? 6 : 8), id: \.self) { i in Color(hex: isRight && (i == 1 || i == 2) ? 0x0D0D0F : 0xC4C6CB).frame(height: 4).padding(.trailing, i % 3 == 2 ? 34 : 4) }
            Spacer(minLength: 0)
            if isRight, let p = pages.first { Text(p).font(Archivo.fixed(21, 720, 104)).foregroundStyle(Look.ink).frame(maxWidth: .infinity, alignment: .trailing) }
        }
        .padding(13).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(isRight ? .white : Color(hex: 0xE9EAED))
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: isRight ? 0 : 5, bottomLeadingRadius: isRight ? 0 : 5, bottomTrailingRadius: isRight ? 5 : 0, topTrailingRadius: isRight ? 5 : 0))
    }
}
