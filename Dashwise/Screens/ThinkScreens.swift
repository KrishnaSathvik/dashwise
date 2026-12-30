import DashwiseKit
import SwiftUI

/// Several lights at once: what they share, and which one matters most.
struct TogetherScreen: View {
    @Environment(AppModel.self) private var app
    let lit: [LitLight]
    @State private var saved: UUID?
    var body: some View {
        let t = app.library.together(lit, guide: app.guide)
        Group { if let link = t.link, t.first == nil { shared(link, t) } else { ranked(t) } }.sensoryFeedback(.success, trigger: saved)
    }
    private func save(_ t: Together) -> UUID { app.save(lights: lit, urgency: t.urgency) }
    /// The questions help the mechanic, so they come after what to do.
    private var ask: some View {
        Card { Row(id: "questions") { app.open(.questions(lit)) } label: { RowLabel(title: "Answer a few questions", detail: "Helps you and your mechanic") { RowIcon("questionmark.bubble") } } }.padding(.top, 14)
    }

    private func shared(_ link: DashwiseKit.Link, _ t: Together) -> some View {
        let mine = lit.map(\.sign).filter { link.signs.contains($0) }, rest = t.unexplained, isStop = link.urgency == .stop
        return Screen(bar: { CloseButton() }, page: {
            DashPanel { lamps(Array(mine.prefix(4))) }.padding(.top, 6)
            PartPicture(part: link.part, name: link.partName, wires: min(mine.count, 4)).padding(.horizontal, 16 - Look.side)
            if isStop {
                StopPanel(title: "This can\u{2019}t wait").padding(.top, 6)
                SectionTitle("Do this")
                Steps(steps: link.steps, isStop: true)
                what(link)
            } else {
                Text(link.action).headline().padding(.top, 6).padding(.bottom, 14).accessibilityIdentifier("urgency").accessibilityAddTraits(.isHeader)
                DriveCard(drive: Drive.advice(link.urgency, steps: link.steps))
                what(link)
                SectionTitle("What to do")
                Steps(steps: link.steps)
                ShopCard(action: link.action, steps: link.steps)
            }
            Color.clear.frame(height: 18)
            Card {
                if let w = link.works { Fact(label: "Should still work", text: w) }
                if let l = link.lost { Fact(label: "May not work", text: l) }
                ForEach((link.also ?? []).filter { a in !lit.contains { $0.sign == a.sign } }, id: \.self) { a in Row { app.open(app.page(for: a.sign)) } label: { RowLabel(title: a.text) { LampTile(art: app.art(a.sign), color: app.color(a.sign)) } } }
                ForEach(rest, id: \.self) { s in Row { app.open(app.page(for: s)) } label: { RowLabel(title: app.name(s), detail: "Also on, and likely something else" + (app.flashNote(s).isEmpty ? "" : app.flashNote(s))) { LampTile(art: app.art(s), color: app.color(s)) } } }
            }
            ask
            if isStop { SaveRow(saved: $saved) { save(t) }.padding(.top, 12) }
            if link.isGuess { Hint("The shared cause is our best guess. A mechanic can confirm it.").padding(.top, 14) }
            SourceLines(sources: sources(link)).padding(.top, 6)
        }, foot: { if t.urgency == .stop { HelpButtons() } else { CallAndSave(saved: $saved) { save(t) } } })
    }
    @ViewBuilder private func what(_ link: DashwiseKit.Link) -> some View {
        SectionTitle("What it means")
        Text(link.title).type(17, 600).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("shared-title")
        Para(link.why).padding(.top, 4)
    }
    private func ranked(_ t: Together) -> some View {
        let first = t.lights.first.map { app.name($0.sign).lowercasedFirst } ?? "this one", top = lit.first { $0.sign == t.lights.first?.sign }
        let advice = top.flatMap { app.library.likely($0, guide: app.guide, together: Set(lit.map(\.sign))) }
        return Screen(bar: { CloseButton() }, page: {
            DashPanel { lamps(Array(t.lights.prefix(4).map(\.sign))) }.padding(.top, 6)
            Group {
                if t.urgency == .stop { StopPanel(title: "Because of the \(first) light").padding(.top, 18) }
                Text(t.urgency == .info ? "These show that something is on" : "Start with \(first)").headline(t.urgency == .stop ? 24 : 34).padding(.top, 20).accessibilityIdentifier("ranked-title").accessibilityAddTraits(.isHeader)
            }
            Para(t.urgency == .info ? "Tap one to read more about it." : "It is the most urgent one. The lights may have nothing to do with each other.").padding(.top, 8).padding(.bottom, 16)
            if t.urgency != .stop, let advice { DriveCard(drive: Drive.advice(advice.urgency, steps: advice.steps ?? [])).padding(.bottom, 12) }
            Card {
                ForEach(Array(t.lights.enumerated()), id: \.offset) { _, l in
                    Row(id: "ranked-" + l.sign) { app.open(app.page(for: l.sign)) } label: { RowLabel(title: app.name(l.sign), detail: l.action + app.flashNote(l.sign), detailColor: l.urgency == .stop ? Look.stop : Look.soft) { LampTile(art: app.art(l.sign), color: app.color(l.sign)) } }
                }
            }
            if t.urgency != .info { ask }
            if t.urgency == .stop { SaveRow(saved: $saved) { save(t) }.padding(.top, 12) } else if t.urgency != .info, let advice { ShopCard(action: advice.action, steps: advice.steps ?? []) }
            if app.guide.isGeneral { GeneralNote().padding(.top, 14) }
        }, foot: {
            if t.urgency == .stop { HelpButtons() } else if t.urgency == .info { Button("Done") { app.home() }.buttonStyle(.main) } else { CallAndSave(saved: $saved) { save(t) } }
        })
    }
    /// Sources from this car first. Another carmaker's page is only shown when there is none.
    private func sources(_ l: DashwiseKit.Link) -> [Source] {
        let own = l.sources.filter { $0.car == app.guide.id }
        var seen: Set<Source> = []
        return Array((own.isEmpty ? l.sources : own).filter { seen.insert($0).inserted }.prefix(3))
    }
    private func lamps(_ signs: [String]) -> some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(signs, id: \.self) { s in
                Button { app.open(app.page(for: s)) } label: {
                    VStack(spacing: 11) {
                        Lamp(app.art(s), app.color(s), height: 54, maxWidth: signs.count > 3 ? 62 : 80).frame(height: 62)
                        Text(app.name(s)).type(13, 540).foregroundStyle(Color(hex: 0xD5DEEC)).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity).contentShape(.rect)
                }
                .buttonStyle(Quiet())
            }
        }
        .padding(.horizontal, 12).padding(.top, 22).padding(.bottom, 20)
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
                c.stroke(p, with: .color(Look.edge), lineWidth: 2.5)
            }
            c.translateBy(x: mid, y: 102)
            draw(c)
        }
        .frame(height: 170)
        .overlay(alignment: .topTrailing) { if let name { Text(name).font(Letters.fixed(15, 600)).foregroundStyle(Look.ink).frame(width: 100, alignment: .leading).padding(.top, 62) } }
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
        Screen(bar: { Button("Skip") { step(all, nil) }.buttonStyle(TextButton()).accessibilityIdentifier("skip-question") }, page: {
            HStack(spacing: 5) { ForEach(0..<all.count, id: \.self) { i in Capsule().fill(i <= at ? Look.blue : Look.line).frame(height: 5) } }.padding(.top, 8).accessibilityElement().accessibilityLabel("Question \(min(at, all.count - 1) + 1) of \(all.count)")
            HStack(spacing: 8) { ForEach(lit.prefix(4), id: \.self) { LampTile(art: app.art($0.sign), color: app.color($0.sign), size: 38) } }.padding(.top, 22).accessibilityHidden(true)
            Text(q.ask).headline().padding(.top, 16).padding(.bottom, 20).accessibilityAddTraits(.isHeader)
            Card {
                ForEach(q.answers) { a in
                    Row(id: "answer-" + a.id) { withAnimation(.snappy(duration: 0.25)) { step(all, a.id) } } label: { RowLabel(a.text, trailing: answers[q.id] == a.id ? "Your answer" : nil) }
                }
            }
        })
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
        let isWorse = o.urgency < t.urgency, isStop = o.urgency == .stop
        let advice = self.advice(t)
        Screen(bar: { CloseButton() }, page: {
            HStack(spacing: 10) { ForEach(lit.prefix(4), id: \.self) { LampTile(art: app.art($0.sign), color: app.color($0.sign)) } }.padding(.top, 4)
            if isStop { StopPanel(title: o.reasons.first?.text ?? "Pull over somewhere safe").padding(.top, 14) }
            else { Text(advice.action).headline().padding(.top, 14).accessibilityIdentifier("urgency").accessibilityAddTraits(.isHeader) }
            ForEach(isStop ? Array(o.reasons.dropFirst()) : o.reasons, id: \.self) { r in Para(r.text).padding(.top, 10) }
            if !isStop { ForEach(lit.filter { $0.state == nil && !app.flashNote($0.sign).isEmpty }, id: \.self) { l in Para("If the \(app.name(l.sign).lowercasedFirst) light flashes, stop now.").foregroundStyle(Look.stop).padding(.top, 10) } }
            if !isStop { DriveCard(drive: Drive.advice(o.urgency, steps: advice.steps)).padding(.top, 14) }
            SectionTitle(isStop ? "Do this" : "What to do")
            Steps(steps: isWorse ? ["Pull over somewhere safe", "Turn the car off", "Call for help"] : advice.steps, isStop: isStop)
            if !isStop { ShopCard(action: advice.action, steps: advice.steps) }
            if !o.hints.isEmpty { SectionTitle("Worth knowing"); Card { ForEach(o.hints, id: \.self) { Line($0.text) } } }
            if !o.tells.isEmpty { SectionTitle("Tell the mechanic"); Card { ForEach(o.tells, id: \.self) { Line($0) } } }
            SourceLines(sources: sources(o, t)).padding(.top, 10)
            if app.guide.isGeneral { GeneralNote() }
            if isStop { SaveRow(saved: $saved) { save(o) }.padding(.top, 16) }
        }, foot: {
            if isStop { HelpButtons() } else {
                CallAndSave(saved: $saved) { save(o) }
            }
        })
        .sensoryFeedback(.success, trigger: saved)
    }
    private func save(_ o: Interview.Outcome) -> UUID { app.save(lights: lit, answers: answers, urgency: o.urgency) }
    /// The same advice as on the page before: the shared one, or that of the most urgent light.
    private func advice(_ t: Together) -> (action: String, steps: [String]) {
        if let l = t.link, t.first == nil { return (l.action, l.steps) }
        guard let first = t.lights.first, let l = lit.first(where: { $0.sign == first.sign }) else { return ("Look it up in your manual", []) }
        return (first.action, app.library.likely(l, guide: app.guide, together: Set(lit.map(\.sign)))?.steps ?? [])
    }
    private func sources(_ o: Interview.Outcome, _ t: Together) -> [Source] {
        var seen: Set<Source> = []
        let all: [Source] = o.reasons.flatMap(\.sources) + o.hints.flatMap(\.sources), mine = app.guide.id, any = app.guide.isGeneral
        return Array(all.filter { s in (any || s.car == nil || s.car == mine) && seen.insert(s).inserted }.prefix(3))
    }
}
