import DashwiseKit
import SwiftUI

/// One answer, whatever it is about.
struct Advice {
    var urgency: Urgency
    var title: String
    var meaning: String
    var steps: [String]
    var note: String?
    var sources: [Source]
    var isGeneral = false
    var spoken: String { ([urgency.words, title + ".", meaning] + steps.map { $0 + "." } + [note ?? ""]).joined(separator: " ") }
}

/// The answer page. Stop now is loud and short, a normal light is calm.
struct AdviceScreen<Dash: View, More: View>: View {
    @Environment(AppModel.self) private var app
    let advice: Advice
    var save: (() -> UUID?)? = nil
    var glow: Color? = nil
    @ViewBuilder var dash: Dash
    @ViewBuilder var more: More
    @State private var saved: UUID?

    var body: some View {
        Screen {
            HStack {
                Spacer()
                Button { app.voice.toggle(advice.spoken) } label: { Glyph(app.voice.isSpeaking ? .stop : .speaker, size: 24, color: .white).frame(width: 44, height: 44, alignment: .trailing).contentShape(.rect) }
                    .buttonStyle(Quiet()).accessibilityLabel(app.voice.isSpeaking ? "Stop reading" : "Read it aloud").accessibilityIdentifier("speak")
            }
        } dash: {
            dash.frame(maxWidth: .infinity).background { if let glow { RadialGradient(colors: [glow.opacity(0.22), .clear], center: .center, startRadius: 0, endRadius: 190).mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.4)], startPoint: .top, endPoint: .bottom)) } }
        } page: {
            top
            more
            VStack(alignment: .leading, spacing: 0) { ForEach(Array(unique.enumerated()), id: \.offset) { SourceLine(source: $1) } }.padding(.top, 8)
        } foot: { foot }
        .onDisappear { app.voice.stop() }
    }
    private var unique: [Source] { var seen: Set<Source> = []; return advice.sources.filter { seen.insert($0).inserted } }

    @ViewBuilder private var top: some View {
        let isStop = advice.urgency == .stop
        Text(advice.urgency.words)
            .type(isStop ? 76 : 43, 720, width: 96).tracking(isStop ? -3.1 : -1.3).lineSpacing(-6)
            .fixedSize(horizontal: false, vertical: true).minimumScaleFactor(0.6)
            .padding(.top, isStop ? 16 : 22).padding(.leading, isStop ? -3 : 0).accessibilityAddTraits(.isHeader).accessibilityIdentifier("urgency")
        Text(advice.title).type(19, 620).fixedSize(horizontal: false, vertical: true).padding(.top, isStop ? 2 : 8).padding(.bottom, advice.isGeneral && !isStop ? 6 : 14)
        if advice.isGeneral, !isStop { GeneralNote().padding(.bottom, 14) }
        if isStop {
            Steps(steps: advice.steps, isBig: true)
            if advice.isGeneral { GeneralNote().padding(.top, 12) }
            Para(advice.meaning, size: 16).padding(.top, 14)
        } else {
            if !advice.steps.isEmpty { Para(advice.meaning).padding(.bottom, 14); Steps(steps: advice.steps) } else { Rule(color: Look.ink, height: 2.5); Para(advice.meaning, size: 18).padding(.top, 14) }
        }
        if let n = advice.note { Para(n, size: 16).foregroundStyle(isStop ? Look.ink : Look.soft).padding(.top, 12) }
    }

    @ViewBuilder private var foot: some View {
        if advice.urgency == .stop { HelpButtons() }
        else if let saved { Button("Saved. Open it") { app.tab = .garage; app.paths[.garage] = [.incident(saved)] }.buttonStyle(.outlined).accessibilityIdentifier("open-saved") }
        else if let save, advice.urgency != .info { Button("Save it to my car\u{2019}s history") { saved = save() }.buttonStyle(.main).accessibilityIdentifier("save") }
        else { Button("Done") { app.home() }.buttonStyle(.main).accessibilityIdentifier("done") }
    }
}

/// The two things someone at the side of the road needs.
struct HelpButtons: View {
    @Environment(AppModel.self) private var app
    @State private var isCalling = false
    @State private var isSending = false
    var body: some View {
        HStack(spacing: 10) {
            Button("Call for help") { isCalling = true }.buttonStyle(MainButton(height: 62)).accessibilityIdentifier("call")
            Button("Send my location") { isSending = true }.buttonStyle(MainButton(kind: .outlined, height: 62)).accessibilityIdentifier("send-location")
        }
        .confirmationDialog("Who do you want to call?", isPresented: $isCalling, titleVisibility: .visible) {
            Button("Emergency, 911") { Caller.call("911") }
            if !app.garage.helpNumber.isEmpty { Button("\(app.garage.helpName.isEmpty ? "My helper" : app.garage.helpName), \(app.garage.helpNumber)") { Caller.call(app.garage.helpNumber) } }
            else { Button("Add my roadside number") { app.open(.settings) } }
        } message: { Text("Call 911 if anyone is hurt, there is fire, or the car is in the way of traffic.") }
        .sheet(isPresented: $isSending) { LocationSheet() }
        .task { if Launch.open == "location" { isSending = true } }
    }
}

@MainActor enum Caller {
    static func call(_ number: String) {
        let digits = number.filter { $0.isNumber || $0 == "+" }
        if let u = URL(string: "tel:\(digits)") { UIApplication.shared.open(u) }
    }
}

struct LocationSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var place = Place()
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack { Text("Send my location").type(24, 720).tracking(-0.4); Spacer(); Button { dismiss() } label: { Glyph(.close, size: 22).frame(width: 44, height: 44, alignment: .trailing) }.accessibilityLabel("Close").accessibilityIdentifier("close") }.padding(.top, 18)
            switch place.status {
            case .idle, .looking:
                Para("Finding where you are. Stay clear of traffic while you wait.").padding(.top, 10)
                ProgressView().tint(Look.ink).padding(.top, 24)
            case let .found(a, b, within):
                let link = Place.link(a, b)
                Text(String(format: "%.5f, %.5f", a, b)).type(30, 660, width: 108).padding(.top, 16).minimumScaleFactor(0.6).lineLimit(1)
                let near = max(within, 5)
                Para("Within about \(app.garage.usesKilometers ? "\(near) meters" : "\(near * 33 / 10) feet"). Choose who gets it on the next screen. We don\u{2019}t keep it.").padding(.top, 8)
                Spacer(minLength: 20)
                ShareLink(item: "My car has a problem and I need help. I am here: \(link.absoluteString)" + (app.car.map { " Car: \($0.fullName)." } ?? "")) { Text("Send it") }.buttonStyle(.main).accessibilityIdentifier("share-location")
            case .refused:
                Para("Location is turned off for Dashwise. Turn it on in Settings, or tell them the road, the direction you were going and the last exit or sign.").padding(.top, 10)
                Spacer(minLength: 20)
                Button("Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }.buttonStyle(.main)
            case .failed:
                Para("Your phone can\u{2019}t find where you are right now. Tell them the road, the direction you were going and the last exit or sign.").padding(.top, 10)
                Spacer(minLength: 20)
                Button("Try again") { place.find() }.buttonStyle(.main)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Look.ink).padding(.horizontal, Look.side).padding(.bottom, 12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .presentationDetents([.height(330)]).presentationBackground(Look.page).environment(\.colorScheme, .light)
        .task { place.find() }
    }
}

/// A single big light on the dark dash.
struct BigLamp: View {
    @Environment(AppModel.self) private var app
    let sign: String
    var color: LightColor? = nil
    var beat: Lamp.Beat = .steady
    var height: CGFloat = 104
    var body: some View {
        Lamp(app.art(sign), color ?? app.color(sign), height: height, maxWidth: 230, beat: beat, glow: 2.3).padding(.top, 26).padding(.bottom, 44)
    }
}

/// "What is it doing?" One light can mean different things.
struct HowScreen: View {
    @Environment(AppModel.self) private var app
    let sign: String
    var body: some View {
        let light = app.library.light(sign, guide: app.guide)
        Screen { Text(light?.light.name ?? app.name(sign)) } dash: { BigLamp(sign: sign, height: 92) } page: {
            Text("What is it doing?").headline().padding(.top, 24).padding(.bottom, 14)
            Rule()
            if let light {
                ForEach(Array(light.light.states.enumerated()), id: \.offset) { i, s in
                    Row(id: "state-\(i)") { app.open(.answer(sign, i)) } label: {
                        RowLabel(title: s.label) { LampTile(art: app.art(sign), color: s.color ?? light.light.color, size: 58, beat: s.when.beat) }
                    }
                }
                Row(id: "state-unsure") { app.open(.answer(sign, nil)) } label: { RowLabel("I\u{2019}m not sure", detail: "You get the most careful answer.") }
            }
            Button { app.cover = .pickLights([sign]) } label: { RowLabel("Other lights are on too") }.buttonStyle(Quiet()).accessibilityIdentifier("more-lights")
            if light?.isGeneral == true { GeneralNote().padding(.top, 10) }
        }
    }
}

struct LightAnswer: View {
    @Environment(AppModel.self) private var app
    let sign: String
    let state: Int?
    var body: some View {
        if let found = app.library.light(sign, guide: app.guide) {
            let light = found.light, i = index(light), s = light.states[i]
            AdviceScreen(advice: Advice(urgency: s.urgency, title: s.title, meaning: s.meaning, steps: s.steps ?? [], note: s.note, sources: [s.source], isGeneral: found.isGeneral),
                         save: { app.save(lights: [LitLight(sign, state: state == nil ? nil : i)], urgency: s.urgency) }, glow: s.urgency == .stop ? (s.color ?? light.color).color : nil) {
                BigLamp(sign: sign, color: s.color ?? light.color, beat: s.when.beat)
            } more: {
                VStack(spacing: 0) {
                    Rule().padding(.top, 18)
                    if let t = light.startupText, light.startup == true { Fact(label: "At the start", text: t) }
                    if let looks = light.looks { Fact(label: "Looks like", text: looks + ".") }
                    if let id = system { Row(id: "system") { app.open(.system(id)) } label: { RowLabel("How it works") } }
                    if s.urgency != .info { Row(id: "more-lights") { app.cover = .pickLights([sign]) } label: { RowLabel("Other lights are on too") } }
                    if s.urgency != .info { Row(id: "questions") { app.open(.questions([LitLight(sign, state: i)])) } label: { RowLabel("Answer a few questions", detail: "Helps you and your mechanic.") } }
                }
            }
        } else { UnknownLight(sign: sign) }
    }
    /// When the driver isn't sure, the most careful case that isn't just a normal start.
    private func index(_ l: Light) -> Int {
        if let state, l.states.indices.contains(state) { return state }
        if app.library.whenFlashing(sign, guide: app.guide) == nil {
            let on = app.library.urgency(of: LitLight(sign), guide: app.guide)
            if let i = l.states.firstIndex(where: { $0.urgency == on && ($0.when == .any || $0.when == .steady) }) { return i }
        }
        return l.states.indices.min { l.states[$0].urgency < l.states[$1].urgency } ?? 0
    }
    private var system: String? {
        if let s = app.guide.allSystems.first(where: { $0.signs?.contains(sign) == true }) { return s.id }
        return app.library.sign(sign)?.system.flatMap { app.guide.system($0)?.id }
    }
}

private struct UnknownLight: View {
    @Environment(AppModel.self) private var app
    let sign: String
    var body: some View {
        AdviceScreen(advice: Advice(urgency: .unsure, title: app.name(sign), meaning: "We don\u{2019}t have a checked answer for this light.", steps: ["Look it up in your owner\u{2019}s manual", "If the car feels wrong, stop somewhere safe"], note: nil, sources: [])) { BigLamp(sign: sign) } more: { EmptyView() }
    }
}

struct MessageAnswer: View {
    @Environment(AppModel.self) private var app
    let index: Int
    var body: some View {
        let all = app.guide.allMessages
        if all.indices.contains(index) {
            let m = all[index]
            AdviceScreen(advice: Advice(urgency: m.urgency, title: m.title, meaning: m.meaning, steps: m.steps ?? [], note: m.note, sources: [m.source]), save: { app.save(messages: [m.text], urgency: m.urgency) }) { CarScreenText(text: m.text) } more: {
                if let s = m.sign, app.guide.light(s) != nil {
                    Rule().padding(.top, 18)
                    Row(id: "message-light") { app.open(app.page(for: s)) } label: { RowLabel(title: "\(app.name(s)) light", detail: "It can come on with this message.") { LampTile(art: app.art(s), color: app.color(s), size: 48) } }
                }
            }
        }
    }
}

/// Words on the car's own screen, between the dials.
struct CarScreenText: View {
    @Environment(AppModel.self) private var app
    let text: String
    var body: some View {
        GeometryReader { g in
            ZStack {
                if app.guide.isElectric { TouchFrame().padding(.horizontal, 44).padding(.vertical, 18) }
                else { Cluster(chosen: "screen", hasStrip: false, hasInsets: false).frame(width: g.size.width * 1.62).position(x: g.size.width / 2, y: g.size.height / 2) }
                Text(text).font(Archivo.fixed(18.5, 640)).multilineTextAlignment(.center).lineLimit(6).minimumScaleFactor(0.55).foregroundStyle(.white)
                    .frame(width: g.size.width * (app.guide.isElectric ? 0.64 : 0.325), height: g.size.height * 0.62).position(x: g.size.width / 2, y: g.size.height / 2 - 4)
            }
        }
        .frame(height: 232).clipped().accessibilityElement().accessibilityLabel("Your car\u{2019}s screen says: \(text)")
    }
}

struct SymptomAnswer: View {
    @Environment(AppModel.self) private var app
    let id: String
    var body: some View {
        if let s = app.guide.allSymptoms.first(where: { $0.id == id }) {
            AdviceScreen(advice: Advice(urgency: s.urgency, title: s.title, meaning: s.meaning, steps: s.steps ?? [], note: s.note, sources: [s.source]), save: { app.save(symptoms: [s.id], urgency: s.urgency) }) {
                Text(s.name).font(Archivo.fixed(27, 700, 96)).tracking(-0.5).multilineTextAlignment(.center).foregroundStyle(.white).padding(.horizontal, 34).padding(.top, 34).padding(.bottom, 48)
            } more: { EmptyView() }
        }
    }
}
