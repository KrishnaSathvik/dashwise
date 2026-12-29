import DashwiseKit
import SwiftUI

/// Several lights at once: what they share, and which one matters most.
struct TogetherScreen: View {
    @Environment(AppModel.self) private var app
    let lit: [LitLight]
    var body: some View {
        let t = app.library.together(lit, guide: app.guide)
        if let link = t.link, t.first == nil { shared(link, t) } else { ranked(t) }
    }

    private func shared(_ link: DashwiseKit.Link, _ t: Together) -> some View {
        let mine = lit.map(\.sign).filter { link.signs.contains($0) }, rest = t.unexplained
        return Screen { Text("\(lit.count) lights are on") } dash: { lamps(Array(mine.prefix(4))) } page: {
            PartPicture(part: link.part, name: link.partName, wires: min(mine.count, 4)).padding(.horizontal, -Look.side)
            Text(link.title).headline(32).padding(.top, 6).accessibilityIdentifier("shared-title")
            Para(link.why).padding(.top, 10).padding(.bottom, 12)
            Rule()
            if let w = link.works { Fact(label: "Still working", text: w) }
            if let l = link.lost { Fact(label: "Not working", text: l) }
            Text(link.urgency.words).type(27, 720).tracking(-0.6).padding(.top, 20).padding(.bottom, 10).accessibilityIdentifier("urgency")
            Steps(steps: link.steps)
            if link.isGuess { Para("The shared cause is our best guess. A mechanic can confirm it.", size: 15.5).foregroundStyle(Look.soft).padding(.vertical, 12); Rule() }
            ForEach((link.also ?? []).filter { a in !lit.contains { $0.sign == a.sign } }, id: \.self) { a in Row { app.open(app.page(for: a.sign)) } label: { RowLabel(title: a.text) { LampTile(art: app.art(a.sign), color: app.color(a.sign), size: 46) } } }
            ForEach(rest, id: \.self) { s in Row { app.open(app.page(for: s)) } label: { RowLabel(title: app.name(s), detail: "Also on, and likely something else" + (app.flashNote(s).isEmpty ? "." : app.flashNote(s))) { LampTile(art: app.art(s), color: app.color(s), size: 46) } } }
            VStack(alignment: .leading, spacing: 0) { ForEach(Array(sources(link).enumerated()), id: \.offset) { SourceLine(source: $1) } }.padding(.top, 6)
        } foot: {
            if t.urgency == .stop { HelpButtons() } else { Button("Answer a few questions") { app.open(.questions(lit)) }.buttonStyle(.main).accessibilityIdentifier("questions") }
        }
    }
    private func ranked(_ t: Together) -> some View {
        Screen { Text("\(lit.count) lights are on") } dash: { lamps(Array(t.lights.prefix(4).map(\.sign))) } page: {
            Text(t.urgency == .info ? "Nothing here needs you" : "Start with \(t.lights.first.map { app.name($0.sign).lowercasedFirst } ?? "this one")").headline(32).padding(.top, 24).accessibilityIdentifier("ranked-title")
            Para(t.urgency == .info ? "These lights show that something is switched on." : "It is the most urgent one. The lights may have nothing to do with each other.").padding(.top, 10).padding(.bottom, 12)
            Rule()
            ForEach(Array(t.lights.enumerated()), id: \.offset) { _, l in
                Row(id: "ranked-" + l.sign) { app.open(app.page(for: l.sign)) } label: { RowLabel(title: l.urgency.words, detail: app.name(l.sign) + app.flashNote(l.sign), isStrong: true) { LampTile(art: app.art(l.sign), color: app.color(l.sign), size: 58) } }
            }
            if app.guide.isGeneral { GeneralNote().padding(.top, 14) }
        } foot: {
            if t.urgency == .stop { HelpButtons() } else if t.urgency == .info { Button("Done") { app.home() }.buttonStyle(.main) }
            else { Button("Answer a few questions") { app.open(.questions(lit)) }.buttonStyle(.main).accessibilityIdentifier("questions") }
        }
    }
    /// Sources from this car first. Another carmaker's page is only shown when there is none.
    private func sources(_ l: DashwiseKit.Link) -> [Source] {
        let own = l.sources.filter { $0.car == app.guide.id }
        var seen: Set<Source> = []
        return Array((own.isEmpty ? l.sources : own).filter { seen.insert($0).inserted }.prefix(3))
    }
    private func lamps(_ signs: [String]) -> some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(signs, id: \.self) { s in
                Button { app.open(app.page(for: s)) } label: {
                    VStack(spacing: 11) {
                        Lamp(app.art(s), app.color(s), height: 58, maxWidth: signs.count > 3 ? 66 : 84).frame(height: 70)
                        Text(app.name(s)).font(Archivo.fixed(14, 560)).foregroundStyle(.white).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8).frame(height: 36, alignment: .top)
                    }
                    .frame(maxWidth: .infinity).contentShape(.rect)
                }
                .buttonStyle(Quiet())
            }
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 14)
        .overlay(alignment: .bottom) { Wires(count: signs.count).stroke(Look.yellow, lineWidth: 2.5).frame(height: 16).padding(.horizontal, 16).opacity(app.library.together(lit, guide: app.guide).link != nil ? 1 : 0) }
    }
}

/// Short straight lines under each lamp that run off the dash.
private struct Wires: Shape {
    let count: Int
    func path(in r: CGRect) -> Path {
        var p = Path()
        for i in 0..<count { let x = r.minX + r.width * (CGFloat(i) + 0.5) / CGFloat(count); p.move(to: CGPoint(x: x, y: r.minY)); p.addLine(to: CGPoint(x: x, y: r.maxY)) }
        return p
    }
}

/// The lines from the lights meet at the one part they share.
struct PartPicture: View {
    let part: String
    let name: String?
    let wires: Int
    var body: some View {
        Canvas { c, s in
            let mid = s.width / 2, pad: CGFloat = 16, w = s.width - 2 * pad
            for i in 0..<wires {
                let x = pad + w * (CGFloat(i) + 0.5) / CGFloat(wires)
                var p = Path(); p.move(to: CGPoint(x: x, y: 0))
                if abs(x - mid) < 2 { p.addLine(to: CGPoint(x: mid, y: 46)) } else {
                    let d: CGFloat = x < mid ? 1 : -1
                    p.addLine(to: CGPoint(x: x, y: 9)); p.addQuadCurve(to: CGPoint(x: x + 15 * d, y: 24), control: CGPoint(x: x, y: 24))
                    p.addLine(to: CGPoint(x: mid - 15 * d, y: 24)); p.addQuadCurve(to: CGPoint(x: mid, y: 39), control: CGPoint(x: mid, y: 24)); p.addLine(to: CGPoint(x: mid, y: 46))
                }
                c.stroke(p, with: .color(Look.ink), lineWidth: 2.5)
            }
            c.translateBy(x: mid, y: 102)
            draw(c)
        }
        .frame(height: 170)
        .overlay(alignment: .topTrailing) { if let name { Text(name).font(Archivo.fixed(15.5, 620)).foregroundStyle(Look.ink).frame(width: 104, alignment: .leading).padding(.top, 62).padding(.trailing, 14) } }
        .accessibilityElement().accessibilityLabel(name.map { "The shared part: \($0)" } ?? "")
    }
    private func draw(_ c: GraphicsContext) {
        func S(_ w: CGFloat = 2.5, _ f: (inout Path) -> Void) { var p = Path(); f(&p); c.stroke(p, with: .color(Look.ink), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)) }
        func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGRect { CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r) }
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        func lead(_ x: CGFloat, _ y: CGFloat) { S(1.5) { $0.move(to: pt(x, y)); $0.addLine(to: pt(74, -31)) } }
        switch part {
        case "wheel-sensor", "tires", "brakes":
            S(3) { $0.addEllipse(in: circle(0, 0, 56)) }
            S(2) { $0.addEllipse(in: circle(0, 0, 44)) }
            if part == "brakes" {
                S(2) { $0.addEllipse(in: circle(0, 0, 31)) }; S(2) { $0.addEllipse(in: circle(0, 0, 13)) }
                var pad = Path(); pad.addArc(center: .zero, radius: 27, startAngle: .degrees(-125), endAngle: .degrees(-55), clockwise: false)
                c.stroke(pad, with: .color(Look.ink), style: StrokeStyle(lineWidth: 13, lineCap: .butt))
                S(1.5) { $0.move(to: pt(12, -31)); $0.addLine(to: pt(74, -31)) }
            } else if part == "tires" {
                for i in 0..<5 { let a = CGFloat(i) * .pi * 2 / 5 - .pi / 2; S(6) { $0.move(to: pt(cos(a) * 10, sin(a) * 10)); $0.addLine(to: pt(cos(a) * 38, sin(a) * 38)) } }
                lead(46, -31)
            } else {
                S(2) { $0.addEllipse(in: circle(0, 0, 24)) }; S(2) { $0.addEllipse(in: circle(0, 0, 8)) }
                for i in 0..<40 { let a = CGFloat(i) * .pi / 20; S(1.8) { $0.move(to: pt(cos(a) * 25, sin(a) * 25)); $0.addLine(to: pt(cos(a) * 30, sin(a) * 30)) } }
                for i in 0..<5 { let a = CGFloat(i) * .pi * 2 / 5 - .pi / 2; S(1.5) { $0.addEllipse(in: circle(cos(a) * 16, sin(a) * 16, 2)) } }
                var probe = Path(); probe.addRect(CGRect(x: -3.5, y: -60, width: 7, height: 26)); c.fill(probe, with: .color(Look.ink))
                S(1.5) { $0.move(to: pt(6, -36)); $0.addLine(to: pt(74, -31)) }
            }
        case "battery":
            S(3) { $0.addRoundedRect(in: CGRect(x: -52, y: -36, width: 104, height: 74), cornerSize: CGSize(width: 5, height: 5)) }
            S(3) { $0.addRect(CGRect(x: -36, y: -46, width: 20, height: 10)) }; S(3) { $0.addRect(CGRect(x: 16, y: -46, width: 20, height: 10)) }
            S(4) { $0.move(to: pt(-35, -8)); $0.addLine(to: pt(-17, -8)); $0.move(to: pt(17, -8)); $0.addLine(to: pt(35, -8)); $0.move(to: pt(26, -17)); $0.addLine(to: pt(26, 1)) }
            lead(54, -31)
        case "windshield-camera", "front-sensor":
            S(3) { $0.move(to: pt(-58, 40)); $0.addLine(to: pt(-58, 12)); $0.addQuadCurve(to: pt(-46, -4), control: pt(-56, 0)); $0.addLine(to: pt(-30, -42)); $0.addLine(to: pt(30, -42)); $0.addLine(to: pt(46, -4)); $0.addQuadCurve(to: pt(58, 12), control: pt(56, 0)); $0.addLine(to: pt(58, 40)); $0.closeSubpath() }
            S(2) { $0.move(to: pt(-46, -4)); $0.addLine(to: pt(46, -4)) }
            S(2) { $0.addRoundedRect(in: CGRect(x: -52, y: 8, width: 20, height: 10), cornerSize: CGSize(width: 4, height: 4)); $0.addRoundedRect(in: CGRect(x: 32, y: 8, width: 20, height: 10), cornerSize: CGSize(width: 4, height: 4)) }
            let dot = part == "windshield-camera" ? CGRect(x: -8, y: -40, width: 16, height: 9) : CGRect(x: -9, y: 20, width: 18, height: 11)
            c.fill(Path(roundedRect: dot, cornerRadius: 2), with: .color(Look.ink))
            S(1.5) { $0.move(to: pt(10, dot.midY)); if part == "front-sensor" { $0.addLine(to: pt(66, dot.midY)); $0.addLine(to: pt(74, -31)) } else { $0.addLine(to: pt(74, -31)) } }
        case "engine":
            S(3) { $0.addLines([pt(-46, -22), pt(-26, -22), pt(-16, -36), pt(26, -36), pt(34, -22), pt(48, -22), pt(48, 32), pt(-14, 32), pt(-26, 20), pt(-46, 20)]); $0.closeSubpath() }
            S(3) { $0.move(to: pt(-58, -14)); $0.addLine(to: pt(-58, 12)); $0.move(to: pt(-58, -1)); $0.addLine(to: pt(-46, -1)); $0.move(to: pt(5, -36)); $0.addLine(to: pt(5, -46)); $0.move(to: pt(58, -16)); $0.addLine(to: pt(58, 26)) }
            lead(50, -26)
        default:
            S(3) { $0.addEllipse(in: circle(0, 0, 44)) }
            S(5) { $0.move(to: pt(0, -20)); $0.addLine(to: pt(0, 8)) }; S(6) { $0.move(to: pt(0, 21)); $0.addLine(to: pt(0, 21.5)) }
            if name != nil { lead(40, -24) }
        }
    }
}

/// One question at a time, big enough to hit without looking twice.
struct QuestionsScreen: View {
    @Environment(AppModel.self) private var app
    let lit: [LitLight]
    @State private var answers: [String: String] = [:]
    @State private var at = 0
    var body: some View {
        let all = app.library.interview.questions(for: lit)
        let q = all[min(at, all.count - 1)]
        Screen {
            HStack { Text("Question \(min(at, all.count - 1) + 1) of \(all.count)"); Spacer(); Button("Skip") { step(all, nil) }.buttonStyle(Quiet()).frame(minHeight: 44).accessibilityIdentifier("skip-question") }
        } dash: {
            HStack(spacing: 24) { ForEach(lit.prefix(4), id: \.self) { Lamp(app.art($0.sign), app.color($0.sign), height: 40, maxWidth: 58) } }.padding(.top, 14).padding(.bottom, 26)
        } page: {
            Text(q.ask).headline(32).padding(.top, 26).padding(.bottom, 16)
            Rule()
            ForEach(q.answers) { a in
                Row(id: "answer-" + a.id) { step(all, a.id) } label: {
                    HStack { Text(a.text).type(20, 620).tracking(-0.2).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading); if answers[q.id] == a.id { Glyph(.check, size: 20) } }.foregroundStyle(Look.ink).padding(.vertical, 18).contentShape(.rect)
                }
            }
        }
        .environment(\.goBack, { if at > 0 { at -= 1 } else { app.back() } })
    }
    private func step(_ all: [Interview.Question], _ answer: String?) {
        if at < all.count { answers[all[at].id] = answer }
        if at + 1 < all.count { at += 1 } else { app.open(.next(lit, answers)) }
    }
}

/// What to do next, after the questions.
struct NextScreen: View {
    @Environment(AppModel.self) private var app
    let lit: [LitLight]
    let answers: [String: String]
    @State private var saved: UUID?
    var body: some View {
        let t = app.library.together(lit, guide: app.guide)
        let o = app.library.interview.outcome(answers, lit: lit, start: t.urgency, guide: app.guide)
        let isWorse = o.urgency < t.urgency
        Screen { Text("What to do next") } dash: {
            HStack(spacing: 24) { ForEach(lit.prefix(4), id: \.self) { Lamp(app.art($0.sign), app.color($0.sign), height: 56, maxWidth: 76, glow: 1.4) } }.padding(.top, 22).padding(.bottom, 36)
        } page: {
            Text(o.urgency.words).type(o.urgency == .stop ? 76 : 43, 720, width: 96).tracking(o.urgency == .stop ? -3.1 : -1.3).lineSpacing(-6).fixedSize(horizontal: false, vertical: true).padding(.top, 20).accessibilityIdentifier("urgency")
            ForEach(o.reasons, id: \.self) { r in Para(r.text, size: 18).padding(.top, 10) }
            if o.urgency != .stop { ForEach(lit.filter { $0.state == nil && !app.flashNote($0.sign).isEmpty }, id: \.self) { l in Para("If the \(app.name(l.sign).lowercasedFirst) light flashes, stop now.", size: 18).padding(.top, 10) } }
            Steps(steps: isWorse ? ["Pull over somewhere safe", "Turn the car off", "Call for help"] : steps(t), isBig: o.urgency == .stop).padding(.top, 16)
            if !o.hints.isEmpty {
                SectionTitle("Worth knowing")
                Rule()
                ForEach(o.hints, id: \.self) { h in Text(h.text).type(16.5).fixedSize(horizontal: false, vertical: true).padding(.vertical, 11); Rule() }
            }
            if !o.tells.isEmpty {
                SectionTitle("Tell the mechanic")
                Rule()
                ForEach(o.tells, id: \.self) { s in Text(s).type(16.5).fixedSize(horizontal: false, vertical: true).padding(.vertical, 9); Rule() }
            }
            VStack(alignment: .leading, spacing: 0) { ForEach(Array(sources(o, t).enumerated()), id: \.offset) { SourceLine(source: $1) } }.padding(.top, 10)
            if app.guide.isGeneral { GeneralNote().padding(.top, 10) }
            if o.urgency == .stop, saved == nil { Button("Save it to my car\u{2019}s history") { save(o) }.buttonStyle(.outlined).padding(.top, 14).accessibilityIdentifier("save") }
        } foot: {
            if o.urgency == .stop { HelpButtons() }
            else if let saved { Button("Saved. Make a page for the mechanic") { app.tab = .garage; app.paths[.garage] = [.incident(saved), .report(saved)] }.buttonStyle(.outlined).accessibilityIdentifier("open-saved") }
            else { Button("Save it to my car\u{2019}s history") { save(o) }.buttonStyle(.main).accessibilityIdentifier("save") }
        }
    }
    private func save(_ o: Interview.Outcome) { saved = app.save(lights: lit, answers: answers, urgency: o.urgency) }
    private func steps(_ t: Together) -> [String] {
        if let l = t.link, t.first == nil { return l.steps }
        guard let s = t.lights.first?.sign, let light = app.library.light(s, guide: app.guide)?.light else { return [] }
        let state = lit.first { $0.sign == s }?.state
        let c = state.flatMap { light.states.indices.contains($0) ? light.states[$0] : nil } ?? light.states.min { $0.urgency < $1.urgency }
        return c?.steps ?? []
    }
    private func sources(_ o: Interview.Outcome, _ t: Together) -> [Source] {
        var seen: Set<Source> = []
        return Array((o.reasons + o.hints).flatMap(\.sources).filter { $0.car == app.guide.id || $0.car == nil || app.guide.isGeneral }.filter { seen.insert($0).inserted }.prefix(3))
    }
}
