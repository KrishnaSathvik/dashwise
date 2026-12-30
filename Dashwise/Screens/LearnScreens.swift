import DashwiseKit
import SwiftUI

/// Touch any part of the dash to learn it.
struct DashScreen: View {
    @Environment(AppModel.self) private var app
    var start: String? = nil
    @State private var chosen: String?

    private struct Spot { let id: String; let n: Int; let label: CGPoint; let at: CGPoint }
    var body: some View {
        let g = app.guide, spots = self.spots(g), part = chosen ?? start ?? (spots.contains { $0.id == "temp" } ? "temp" : spots.first?.id ?? "strip")
        Screen("What the gauges show") {
            Hint("Tap any part to learn it. This is a drawing, not your car\u{2019}s own numbers.").padding(.top, -8).padding(.bottom, 16)
            DashPanel { board(g, spots, part).padding(.top, 8) }
            Group {
                if part == "strip" { strip(g) } else if let gauge = g.allGauges.first(where: { $0.id == part }) { explain(gauge) }
            }
        }
        .onChange(of: g.id) { chosen = nil }
    }

    /// Numbered points around the drawing, as on the approved picture. Positions are on a board of 1000 by 680.
    private func spots(_ g: Guide) -> [Spot] {
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        let all: [(String, CGPoint, CGPoint)] = g.isElectric
            ? [("speed", p(60, 60), p(150, 220)), ("strip", p(420, 60), p(300, 142)), ("screen", p(940, 60), p(690, 240)), ("power", p(180, 625), p(200, 395)), ("battery", p(420, 625), p(296, 330))]
            : [("rpm", p(42, 60), p(90, 218)), ("strip", p(500, 60), p(500, 132)), ("speed", p(958, 60), p(910, 218)), ("temp", p(42, 625), p(150, 505)), ("screen", p(500, 625), p(500, 490)), ("fuel", p(958, 625), p(850, 505))]
        return all.filter { a in a.0 == "strip" || g.isGeneral || g.allGauges.contains { $0.id == a.0 } }.enumerated().map { Spot(id: $1.0, n: $0 + 1, label: $1.1, at: $1.2) }
    }

    private func board(_ g: Guide, _ spots: [Spot], _ part: String) -> some View {
        GeometryReader { geo in
            let k = geo.size.width / 1000
            ZStack(alignment: .topLeading) {
                if g.isElectric { TouchDash(chosen: part).frame(width: geo.size.width).offset(y: 110 * k) }
                else { Cluster(temp: has(g, "temp") ? 0.42 : nil, fuel: has(g, "fuel") ? 0.62 : nil, chosen: part, fuelMarks: g.make == "Nissan" ? ("0", "1") : ("E", "F")).frame(width: geo.size.width).offset(y: 110 * k) }
                lamps(g, k, part)
                // The part's name shows on the car's own screen.
                Text(part == "strip" ? "The lights" : g.allGauges.first { $0.id == part }?.name ?? "").font(Letters.fixed(15, 640)).multilineTextAlignment(.center).foregroundStyle(.white).minimumScaleFactor(0.7)
                    .frame(width: (g.isElectric ? 300 : 236) * k, height: 130 * k).position(x: (g.isElectric ? 690 : 500) * k, y: (g.isElectric ? 370 : 340) * k)
                ForEach(spots, id: \.id) { s in
                    let on = s.id == part
                    Path { p in p.move(to: CGPoint(x: s.label.x * k, y: s.label.y * k)); p.addLine(to: CGPoint(x: s.at.x * k, y: s.at.y * k)) }.stroke(.white.opacity(on ? 1 : 0.7), lineWidth: on ? 2 : 1.3)
                    Circle().fill(.white).frame(width: 6, height: 6).position(x: s.at.x * k, y: s.at.y * k)
                    Button { withAnimation(.easeOut(duration: 0.18)) { chosen = s.id } } label: {
                        Text("\(s.n)").font(Letters.fixed(15, 700)).foregroundStyle(.white).frame(width: 28, height: 28).background(on ? Look.blue : Color(hex: 0x16243E), in: .circle).overlay { Circle().strokeBorder(.white, lineWidth: on ? 2 : 1.2) }.frame(width: 48, height: 48).contentShape(.rect)
                    }
                    .buttonStyle(.plain).position(x: s.label.x * k, y: s.label.y * k)
                    .accessibilityLabel(s.id == "strip" ? "The lights" : g.allGauges.first { $0.id == s.id }?.name ?? s.id).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("part-" + s.id)
                }
            }
            // The drawing itself can be touched too.
            .contentShape(.rect).onTapGesture { q in
                let x = q.x / k, y = q.y / k
                if let near = spots.min(by: { hypot($0.at.x - x, $0.at.y - y) < hypot($1.at.x - x, $1.at.y - y) }) { withAnimation(.easeOut(duration: 0.18)) { chosen = near.id } }
            }
        }
        .aspectRatio(1000.0 / 685, contentMode: .fit).padding(.horizontal, 8).padding(.bottom, 6)
    }
    private func has(_ g: Guide, _ id: String) -> Bool { g.isGeneral || g.allGauges.contains { $0.id == id } }

    private func lamps(_ g: Guide, _ k: CGFloat, _ part: String) -> some View {
        let row = Array(["turn", "abs", "brake", "oil", "charge", "tire", "slip", "belt", "airbag"].filter { g.light($0) != nil }.prefix(8))
        let isOn = part == "strip"
        return HStack(spacing: (g.isElectric ? 6 : 14) * k) {
            ForEach(row, id: \.self) { s in Lamp(app.art(s), app.color(s), height: 34 * k, maxWidth: 44 * k).opacity(isOn ? 1 : 0.72).frame(width: (g.isElectric ? 30 : 44) * k) }
        }
        .frame(width: (g.isElectric ? 290 : 480) * k).position(x: (g.isElectric ? 232 : 500) * k, y: (g.isElectric ? 158 : 158) * k)
    }

    @ViewBuilder private func explain(_ gauge: DashwiseKit.Gauge) -> some View {
        SectionTitle(gauge.name).accessibilityIdentifier("part-title")
        if gauge.id == "temp" { TempScale().padding(.top, 4).padding(.bottom, 8) }
        Para(gauge.what).padding(.bottom, 16)
        if let rows = gauge.rows, !rows.isEmpty { Card { ForEach(rows, id: \.self) { Fact(label: $0.label, text: $0.text) } } }
        SourceLine(source: gauge.source).padding(.top, 6)
        if app.guide.isGeneral { GeneralNote() }
    }
    @ViewBuilder private func strip(_ g: Guide) -> some View {
        SectionTitle("The lights").accessibilityIdentifier("part-title")
        Para("Red is usually more urgent than yellow, but the color alone doesn\u{2019}t tell you everything. Green, blue and white mostly show that something is on.").padding(.bottom, 16)
        Button("See all \(g.lights.count) lights") { app.open(.allLights) }.buttonStyle(.main).padding(.horizontal, 16 - Look.side).accessibilityIdentifier("see-all")
        if g.isGeneral { Hint("Gauges differ from car to car. This drawing shows a common layout.").padding(.top, 14) }
    }
}

/// The small dial, drawn large, with each zone named where it is.
private struct TempScale: View {
    var body: some View {
        Canvas { c, s in
            let m = CGPoint(x: s.width / 2, y: 8), r: CGFloat = 112
            func at(_ r: CGFloat, _ a: Double) -> CGPoint { CGPoint(x: m.x + r * sin(a * .pi / 180), y: m.y - r * cos(a * .pi / 180)) }
            func arc(_ a: Double, _ b: Double, _ r: CGFloat) -> Path { Path { p in for i in 0...40 { let q = at(r, a + (b - a) * Double(i) / 40); i == 0 ? p.move(to: q) : p.addLine(to: q) } } }
            c.stroke(arc(236, 146, r), with: .color(Look.ink), lineWidth: 17)
            for d in [-7.0, 0, 7] { c.stroke(arc(144, 124, r + d), with: .color(Look.ink), lineWidth: 2) }
            for a in [236.0, 180, 124] { c.stroke(Path { $0.move(to: at(r + 9, a)); $0.addLine(to: at(r - 18, a)) }, with: .color(Look.ink), lineWidth: 4) }
            let tip = at(r - 22, 190)
            c.fill(Path { $0.move(to: at(6, 280)); $0.addLine(to: tip); $0.addLine(to: at(6, 100)); $0.closeSubpath() }, with: .color(Look.ink))
            c.fill(Path(ellipseIn: CGRect(x: m.x - 14, y: m.y - 8, width: 28, height: 28)), with: .color(Look.ink))
            let paper = c
            let label = { (t: String, p: CGPoint, w: CGFloat) in paper.draw(Text(t).font(Letters.fixed(15, w)).foregroundStyle(Look.ink), at: p) }
            c.draw(Text("C").font(Letters.fixed(20, 700)).foregroundStyle(Look.ink), at: CGPoint(x: m.x - 146, y: 50)); label("Cold", CGPoint(x: m.x - 146, y: 71), 640)
            c.draw(Text("H").font(Letters.fixed(20, 700)).foregroundStyle(Look.ink), at: CGPoint(x: m.x + 138, y: 50)); label("Too hot", CGPoint(x: m.x + 138, y: 71), 640)
            label("Normal", CGPoint(x: m.x, y: 144), 700)
        }
        .frame(height: 156).accessibilityElement().accessibilityLabel("The gauge from cold on the left to too hot on the right. Most of it is normal.")
    }
}

/// The whole dash lights up for a moment. That is a test, not a problem.
struct StartupScreen: View {
    @Environment(AppModel.self) private var app
    @State private var step = 0
    var body: some View {
        let list = app.guide.startupLights.filter { app.library.sign($0.sign) != nil }
        Screen("When you start the car") {
            Para("The car tests its lights. Each of these comes on, then goes off again. One that stays on is telling you something.").padding(.top, -6).padding(.bottom, 16)
            DashPanel {
                VStack(spacing: 20) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 18) {
                        ForEach(Array(list.prefix(18).enumerated()), id: \.offset) { i, l in Lamp(app.art(l.sign), app.color(l.sign), height: 32, maxWidth: 42, beat: isOn(i) ? .steady : .off).frame(height: 38) }
                    }
                    Button { play(list.count) } label: { Label("Show me", systemImage: "power").font(Letters.fixed(17, 600)).foregroundStyle(.white).padding(.horizontal, 22).frame(height: 48).background(Look.blue, in: .rect(cornerRadius: Look.Corner.tile)) }
                        .buttonStyle(Quiet()).accessibilityLabel("Start the car and watch the lights").accessibilityIdentifier("start")
                }
                .padding(.horizontal, 14).padding(.vertical, 24)
            }
            SectionTitle("One by one")
            Card {
                ForEach(Array(list.enumerated()), id: \.offset) { _, l in
                    Row(id: "startup-" + l.sign) { app.open(app.page(for: l.sign)) } label: { RowLabel(title: app.name(l.sign), detail: l.text) { LampTile(art: app.art(l.sign), color: app.color(l.sign)) } }
                }
            }
            Hint("A light that never comes on during this test can be a problem too. Mention it at your next service.").padding(.top, 14)
            if app.guide.isGeneral { GeneralNote().padding(.top, 10) }
        }
    }
    private func isOn(_ i: Int) -> Bool { step == 0 || i >= step - 1 }
    private func play(_ n: Int) {
        Task {
            step = 100; try? await Task.sleep(for: .seconds(0.5)); step = 1; try? await Task.sleep(for: .seconds(1.6))
            for i in 1...max(1, min(n, 18)) { step = i + 1; try? await Task.sleep(for: .seconds(0.09)) }
            try? await Task.sleep(for: .seconds(1.5)); step = 0
        }
    }
}

struct SystemsScreen: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Screen("How things work") {
            Hint("What each part does, what is normal, and what it can\u{2019}t do.").padding(.top, -8).padding(.bottom, 16)
            Card { ForEach(app.guide.allSystems.sorted { $0.name < $1.name }) { s in Row(id: "system-" + s.id) { app.open(.system(s.id)) } label: {
                RowLabel(title: s.name) { if let l = s.signs?.first(where: { app.guide.light($0) != nil }) { LampTile(art: app.art(l), color: app.color(l)) } else { IconTile(icon: .wheel) } }
            } } }
            if app.guide.isGeneral { GeneralNote().padding(.top, 14) }
        }
    }
}

struct SystemScreen: View {
    @Environment(AppModel.self) private var app
    let id: String
    var body: some View {
        if let s = app.guide.system(id) ?? app.library.general.system(id) {
            let signs = (s.signs ?? []).filter { app.guide.light($0) != nil }
            Screen(s.name) {
                Para(s.what)
                if let how = s.how { Para(how).padding(.top, 10) }
                SourceLine(source: s.source).padding(.top, 4)
                if app.guide.isGeneral { GeneralNote() }
                Color.clear.frame(height: 14)
                Card {
                    if let t = s.normal { Fact(label: "Normal", text: t) }
                    if let t = s.off { Fact(label: "If it stops working", text: t) }
                    if let t = s.limits { Fact(label: "What it can\u{2019}t do", text: t) }
                }
                if !signs.isEmpty {
                    SectionTitle(signs.count == 1 ? "Its light" : "Its lights")
                    Card { ForEach(signs, id: \.self) { l in Row { app.open(app.page(for: l)) } label: { RowLabel(title: app.name(l)) { LampTile(art: app.art(l), color: app.color(l)) } } } }
                }
            }
        }
    }
}

struct ButtonsScreen: View {
    @Environment(AppModel.self) private var app
    @State private var text = ""
    var body: some View {
        let all = app.guide.allButtons
        let q = text.plain
        let found = q.isEmpty ? all : all.filter { [$0.name, $0.official, $0.label, $0.where].compactMap { $0?.plain }.contains { $0.contains(q) } }
        Screen("What\u{2019}s this button?") {
            Field(hint: "What is printed on it?", text: $text, id: "button-field").padding(.bottom, 14)
            if !found.isEmpty { Card { ForEach(found) { b in Row(id: "button-" + b.id) { app.open(.button(b.id)) } label: { RowLabel(title: b.name, detail: b.where) { KeyTile(button: b) } } } } }
            else { Para("We don\u{2019}t have a button like that for your car. Try one word, like \u{201C}OFF\u{201D} or \u{201C}mirror\u{201D}.").padding(.vertical, 16) }
        }
    }
}

struct ButtonScreen: View {
    @Environment(AppModel.self) private var app
    let id: String
    var body: some View {
        if let b = app.guide.allButtons.first(where: { $0.id == id }) {
            Screen(b.name) {
                DashPanel(hasTicks: true) { KeyCap(button: b).padding(.vertical, 34) }
                Para(b.what).padding(.top, 18).padding(.bottom, 16)
                Card {
                if let t = b.label { Fact(label: "Printed on it", text: t.prefix(1).uppercased() + t.dropFirst()) }
                if let t = b.where { Fact(label: "Where", text: t) }
                if let t = b.how { Fact(label: "Use it", text: t) }
                if let t = b.limits { Fact(label: "Keep in mind", text: t) }
                if let t = b.official, t.plain != b.name.plain { Fact(label: "What the manual calls it", text: t) }
                }
                SourceLine(source: b.source).padding(.top, 8)
            }
        }
    }
}

/// The same key, small, in front of its name.
struct KeyTile: View {
    let button: CarButton
    var body: some View {
        KeyCap(button: button, isSmall: true, hasFrame: false).scaleEffect(0.36).frame(width: 62, height: 46).background(KeyCap.color).clipShape(.rect(cornerRadius: Look.Corner.tile))
            .overlay { RoundedRectangle(cornerRadius: Look.Corner.tile).strokeBorder(KeyCap.edge, lineWidth: 1) }
    }
}

/// The key as it looks in the car: its picture when we have one, otherwise the word on it.
struct KeyCap: View {
    @Environment(AppModel.self) private var app
    let button: CarButton
    /// Too small for words that are not on the key itself.
    var isSmall = false
    var hasFrame = true
    static let color = Color(hex: 0x16243E), edge = Color(hex: 0x3B4F74)
    var body: some View {
        ZStack {
            if hasFrame { RoundedRectangle(cornerRadius: 18).fill(Self.color).strokeBorder(Self.edge, lineWidth: 2) }
            if button.id == "hazard" { Triangle().stroke(LightColor.red.color, style: StrokeStyle(lineWidth: 5, lineJoin: .round)).padding(EdgeInsets(top: 24, leading: 50, bottom: 28, trailing: 50)) }
            else if let s = Self.pictures[button.id], let art = app.library.art[s] { ArtShape(art: art).fill(.white).frame(width: 78, height: 50) }
            else if isSmall, word == button.name || word.count > 6 { Image(systemName: "hand.tap").font(.system(size: 50, weight: .medium)).foregroundStyle(.white) }
            else { Text(word).font(Letters.fixed(isSmall ? 40 : word.count > 8 ? 19 : 26, 660)).foregroundStyle(.white).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.6).padding(.horizontal, 14) }
        }
        .frame(width: 172, height: 108).accessibilityHidden(true)
    }
    /// Words in capitals are printed on the key. Without one, the plain name.
    private var word: String {
        let caps = (button.label ?? "").split(separator: " ").filter { $0.count > 1 && $0 == $0.uppercased() && $0.contains(where: \.isLetter) }.map { $0.trimmingCharacters(in: .punctuationCharacters) }
        return caps.isEmpty ? button.name : caps.prefix(3).joined(separator: " ")
    }
    private static let pictures = ["high-beam": "high", "auto-high-beam": "highAuto", "fog-light": "fog", "skid-off": "slipOff", "auto-hold": "hold", "parking-brake": "park", "cruise": "cruise", "lane-help": "lane", "lane": "steeringAssist", "light-switch": "side", "turn-signal": "turn", "wipers": "washer", "auto-stop-off": "autoStopOff", "hill-descent": "hillDescent", "door-lock": "lock", "camera": "camera", "highway-help": "laneAssist", "steering-assist": "steeringAssist", "sentry": "sentry", "window-lock": "lock"]
}

/// Where things are when you open the hood.
struct HoodScreen: View {
    @Environment(AppModel.self) private var app
    @State private var chosen: String?
    var body: some View {
        let all = app.guide.hoodSpots(version: app.car?.version), placed = all.filter { $0.x != nil && $0.y != nil }
        Screen(app.guide.isElectric ? "Under the front hood" : "Under the hood") {
            Para("Park, switch off and let it cool first.").padding(.top, -6).padding(.bottom, 16)
            if placed.count > 2 { DashPanel { bay(placed).padding(20) } }
            if let car = app.car { EngineCard(car: car, guide: app.guide).padding(.top, 14) }
            if placed.count > 2, let e = engine { Hint("Places are about right for the \(e).").padding(.top, 12) }
            else if placed.count <= 2 { Hint("We don\u{2019}t have a drawing for this car. Its manual shows where each part is.") }
            Color.clear.frame(height: 16)
            Card {
            ForEach(Array(all.enumerated()), id: \.offset) { i, h in
                let open = chosen == h.id
                VStack(alignment: .leading, spacing: 0) {
                    Button { withAnimation(.easeOut(duration: 0.2)) { chosen = open ? nil : h.id } } label: {
                        HStack(spacing: 14) {
                            Text("\(i + 1)").font(Letters.fixed(15, 700)).foregroundStyle(open ? .white : Look.onTint).frame(width: 28, height: 28).background(open ? Look.blue : Look.tint, in: .circle)
                            Text(h.name).type(17, 540).frame(maxWidth: .infinity, alignment: .leading)
                            Chevron().rotationEffect(.degrees(open ? -90 : 90))
                        }
                        .padding(.vertical, 13).contentShape(.rect)
                    }
                    .buttonStyle(Quiet()).accessibilityIdentifier("hood-" + h.id)
                    if open {
                        VStack(alignment: .leading, spacing: 10) {
                            Para(h.what)
                            if let t = h.check { Para(t) }
                            if let t = h.never { Text(t).type(17, 600).fixedSize(horizontal: false, vertical: true) }
                            SourceLine(source: h.source)
                        }
                        .padding(.leading, 42).padding(.bottom, 8)
                    }
                    Rule()
                }
            }
            }
        }
    }
    private var engine: String? { app.guide.hoodEngines.count > 1 ? app.guide.hoodEngines.first { e in app.car?.version?.contains(e.prefix(3)) ?? false } ?? app.guide.hoodEngines.first : nil }

    /// Moves numbers apart that would cover each other.
    private func spread(_ spots: [HoodSpot], _ w: CGFloat, _ h: CGFloat) -> [CGPoint] {
        var p = spots.map { CGPoint(x: min(max(($0.x ?? 0) * w, 22), w - 22), y: (0.1 + 0.8 * ($0.y ?? 0)) * h) }
        for _ in 0..<12 {
            for i in p.indices { for j in p.indices where j > i {
                let dx = p[j].x - p[i].x, dy = p[j].y - p[i].y, d = max(hypot(dx, dy), 0.1), push = (36 - d) / 2
                if push > 0 { p[i].x -= dx / d * push; p[i].y -= dy / d * push; p[j].x += dx / d * push; p[j].y += dy / d * push }
            } }
        }
        return p
    }

    /// Seen from the front of the car, windshield at the top. A plain outline, not a picture of the real engine.
    private func bay(_ spots: [HoodSpot]) -> some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, places = spread(spots, w, h)
            ZStack(alignment: .topLeading) {
                Canvas { c, s in
                    let line = StrokeStyle(lineWidth: 2.2, lineJoin: .round), gray = GraphicsContext.Shading.color(Color(hex: 0x4A6188))
                    c.stroke(Path { p in p.move(to: CGPoint(x: s.width * 0.05, y: 2)); p.addQuadCurve(to: CGPoint(x: s.width * 0.95, y: 2), control: CGPoint(x: s.width * 0.5, y: 20)); p.addLine(to: CGPoint(x: s.width - 2, y: s.height * 0.84)); p.addQuadCurve(to: CGPoint(x: 2, y: s.height * 0.84), control: CGPoint(x: s.width * 0.5, y: s.height * 1.12)); p.closeSubpath() }, with: gray, style: line)
                    let block = CGRect(x: s.width * 0.24, y: s.height * 0.24, width: s.width * 0.34, height: s.height * 0.44)
                    c.stroke(Path(roundedRect: block, cornerRadius: 8), with: gray, style: line)
                    for i in 1...3 { let y = block.minY + block.height * CGFloat(i) / 4; c.stroke(Path { $0.move(to: CGPoint(x: block.minX + 14, y: y)); $0.addLine(to: CGPoint(x: block.maxX - 14, y: y)) }, with: .color(Color(hex: 0x2C3E60)), lineWidth: 2) }
                    c.stroke(Path(roundedRect: CGRect(x: s.width * 0.18, y: s.height * 0.86, width: s.width * 0.64, height: s.height * 0.06), cornerRadius: 3), with: .color(Color(hex: 0x33476B)), lineWidth: 2)
                }
                Text("Windshield").font(Letters.fixed(12, 560)).foregroundStyle(Look.dim).position(x: w / 2, y: 24)
                Text("Front of the car").font(Letters.fixed(12, 560)).foregroundStyle(Look.dim).position(x: w / 2, y: h * 0.8)
                ForEach(Array(spots.enumerated()), id: \.offset) { i, s in
                    let on = chosen == s.id
                    Button { withAnimation(.easeOut(duration: 0.2)) { chosen = on ? nil : s.id } } label: {
                        Text("\(i + 1)").font(Letters.fixed(15, 700)).foregroundStyle(.white).frame(width: 30, height: 30).background(on ? Look.blue : Color(hex: 0x16243E), in: .circle).overlay { Circle().strokeBorder(.white, lineWidth: on ? 2 : 1.4) }.frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityLabel(s.name).position(places[i])
                }
            }
        }
        .frame(height: 236)
    }
}

/// Finds passages in the car's own facts. It doesn't make up answers.
struct AskScreen: View {
    @Environment(AppModel.self) private var app
    @State private var text: String
    @State private var asked: String
    @State private var listener = Listener()
    @FocusState private var isTyping: Bool
    init(question: String) { _text = State(initialValue: question); _asked = State(initialValue: question) }
    var body: some View {
        let found = asked.isEmpty ? [] : app.asker.ask(asked)
        Screen("Ask a question") {
            HStack(spacing: 10) {
                Field(hint: "What do you want to know?", text: $text, id: "ask-field").focused($isTyping).submitLabel(.search).onSubmit { asked = text }
                MicButton(listener: listener) { isTyping = false; Task { await listener.toggle() } }
            }
            if listener.status == .refused || listener.status == .unavailable { Hint(listener.status == .refused ? "The microphone is turned off for Dashwise. You can type instead." : "Voice isn\u{2019}t available right now. You can type instead.").padding(.top, 10) }
            if asked.isEmpty {
                SectionTitle(app.guide.isGeneral ? "People ask" : "People ask about this car")
                Card { ForEach(ideas, id: \.self) { q in Row(id: "idea") { text = q; asked = q; isTyping = false } label: { RowLabel(q, hasChevron: false) } } }
            } else if found.isEmpty {
                Blank(icon: "book", title: "We couldn\u{2019}t find that", text: app.guide.isGeneral ? "We don\u{2019}t have your car\u{2019}s manual, so we only know general things. Your own manual, or your dealer, can answer this." : "We only answer from what we read in your car\u{2019}s manual, and never guess. Try fewer words, or ask your dealer.", id: "no-answer").padding(.top, 16)
                SectionTitle("You could ask")
                Card { ForEach(ideas.prefix(3), id: \.self) { q in Row(id: "idea") { text = q; asked = q; isTyping = false } label: { RowLabel(q, hasChevron: false) } } }
            } else { answers(found) }
        }
        .onChange(of: listener.text) { _, t in if !t.isEmpty { text = t } }
        .onChange(of: listener.status) { old, new in if old == .listening, new == .idle, !text.isEmpty { asked = text } }
        .onChange(of: text) { _, t in if t.isEmpty { asked = "" } }
        .onDisappear { listener.stop() }
    }
    @ViewBuilder private func answers(_ found: [Asker.Found]) -> some View {
        if let first = found.first {
            Text(first.title).type(22, 650).fixedSize(horizontal: false, vertical: true).padding(.top, 26).accessibilityIdentifier("answer-title").accessibilityAddTraits(.isHeader)
            Para(first.text).padding(.top, 8)
            SourceLine(source: first.source).padding(.top, 4)
            if let p = page(first.place) { Button("Read more") { app.open(p) }.buttonStyle(.tinted).padding(.horizontal, 16 - Look.side).padding(.top, 10).accessibilityIdentifier("read-more") }
        }
        if found.count > 1 {
            SectionTitle("Or did you mean")
            Card { ForEach(found.dropFirst()) { f in Row { if let p = page(f.place) { app.open(p) } else { text = f.title; asked = f.title } } label: { RowLabel(f.title, detail: opening(f.text)) } } }
        }
        if app.guide.isGeneral { GeneralNote().padding(.top, 14) }
    }
    private var ideas: [String] {
        if app.guide.isGeneral { return ["What do I do with a flat tire?", "Why is the check engine light on?", "How do anti-lock brakes work?", "What does skid control do?"] }
        return app.guide.isElectric ? ["What tire pressure does it need?", "How do I jump start it?", "Why is charging slow?", "How do I open the front trunk?"]
            : ["What tire pressure does it need?", "What gas should I use?", "How often should I change the oil?", "How do I jump start it?", "Where is the fuse box?"]
    }
    /// The first sentence, so that a row never ends in the middle of a word.
    private func opening(_ t: String) -> String {
        guard t.count > 90, let end = t.range(of: "[.!?] ", options: .regularExpression) else { return t }
        return String(t[..<end.lowerBound]) + "."
    }
    private func page(_ p: Asker.Place) -> Page? {
        switch p {
        case let .light(s, i): .answer(s, i)
        case let .message(i): .message(i)
        case let .button(id): .button(id)
        case let .system(id): .system(id)
        case .spec: app.car.map { .facts($0.id) }
        case let .emergency(id): .emergency(id)
        case .service: app.car.map { .service($0.id) }
        case .hood: .hood
        case let .symptom(id): .symptom(id)
        case let .gauge(id): .gauge(id)
        }
    }
}
