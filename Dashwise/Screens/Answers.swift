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
    /// "Can I keep driving?", for lights only.
    var drive: Drive? = nil
    /// Set when the same light means "stop" as soon as it flashes.
    var stopsIfFlashing = false
    var spoken: String { ([urgency.words + ".", title + ".", meaning] + steps.map { $0 + "." } + [note ?? "", stopsIfFlashing ? "If it starts flashing, pull over and stop." : ""]).joined(separator: " ") }
}

/// The light or the words this answer is about, small, above the answer.
struct AnswerHead<Tile: View>: View {
    let title: String
    var detail: String? = nil
    @ViewBuilder var tile: Tile
    var body: some View {
        HStack(spacing: 12) {
            tile
            VStack(alignment: .leading, spacing: 1) {
                Text(title).type(17, 600).fixedSize(horizontal: false, vertical: true)
                if let detail { Text(detail).type(15).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true) }
            }
        }
        .padding(.top, 4).accessibilityElement(children: .combine)
    }
}
struct IconTile: View {
    let icon: Glyph.Kind
    var size: CGFloat = 46
    var body: some View { Glyph(icon, size: size * 0.46, color: .white).frame(width: size * 1.35, height: size).background(Look.dash, in: .rect(cornerRadius: Look.Corner.tile)).overlay { RoundedRectangle(cornerRadius: Look.Corner.tile).strokeBorder(Look.dashEdge, lineWidth: 1) } }
}

struct SpeakButton: View {
    @Environment(AppModel.self) private var app
    let text: String
    var body: some View {
        Button { app.voice.toggle(text) } label: { Glyph(app.voice.isSpeaking ? .stop : .speaker, size: 21, color: Look.link).frame(width: 44, height: 44, alignment: .trailing).contentShape(.rect) }
            .buttonStyle(Quiet()).accessibilityLabel(app.voice.isSpeaking ? "Stop reading" : "Read it aloud").accessibilityIdentifier("speak")
            .onDisappear { app.voice.stop() }
    }
}

/// The big red words. Only for "stop now".
struct StopPanel: View {
    let title: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "exclamationmark.octagon.fill").font(.system(size: 34, weight: .semibold)).padding(.bottom, 4)
            Text("Stop now").type(48, 760).tracking(-1.2).lineLimit(1).minimumScaleFactor(0.6).accessibilityIdentifier("urgency").accessibilityAddTraits(.isHeader)
            Text(title).type(20, 600).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white).padding(22).frame(maxWidth: .infinity, alignment: .leading)
        .background(Look.stopFill, in: .rect(cornerRadius: Look.Corner.panel)).padding(.horizontal, 16 - Look.side)
    }
}

/// The answer page: the verdict first, then what it means, then what to do. "Stop now" is red and starts with the steps.
struct AdviceScreen<Head: View, More: View>: View {
    @Environment(AppModel.self) private var app
    let advice: Advice
    /// What the head already says, so that it isn't said twice.
    var subject = ""
    var save: (() -> UUID)? = nil
    @ViewBuilder var head: Head
    @ViewBuilder var more: More
    @State private var saved: UUID?

    var body: some View {
        Screen(bar: { SpeakButton(text: advice.spoken) }, page: {
            head
            if advice.urgency == .stop { stop } else { calm }
            more
        }, foot: { foot })
        .sensoryFeedback(.success, trigger: saved)
    }

    @ViewBuilder private var stop: some View {
        StopPanel(title: "This can\u{2019}t wait").padding(.top, 14)
        SectionTitle("Do this")
        Steps(steps: advice.steps, isStop: true)
        SectionTitle("What it means")
        meaning
        if let save { SaveRow(saved: $saved, save: save).padding(.top, 16) }
    }
    @ViewBuilder private var calm: some View {
        Text(advice.urgency.words).headline().padding(.top, 14).padding(.bottom, 14).accessibilityAddTraits(.isHeader).accessibilityIdentifier("urgency")
        if advice.drive != nil || advice.stopsIfFlashing { drive }
        SectionTitle("What it means").padding(.top, advice.drive == nil && !advice.stopsIfFlashing ? -22 : 0)
        meaning
        if !advice.steps.isEmpty { SectionTitle("What to do"); Steps(steps: advice.steps) }
        if let n = advice.note { Hint(n).padding(.top, 10) }
    }
    private var meaning: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !advice.title.isEmpty, advice.title != subject { Text(advice.title).type(17, 600).fixedSize(horizontal: false, vertical: true) }
            Para(advice.meaning)
            if advice.urgency == .stop, let n = advice.note { Para(n).padding(.top, 6) }
            SourceLines(sources: advice.sources)
            if advice.isGeneral { GeneralNote() }
        }
    }
    private var drive: some View {
        VStack(spacing: 0) {
            if let d = advice.drive { line(.wheel, "Can I keep driving?", d.rawValue, Look.link, Look.soft, Look.ink) }
            if advice.stopsIfFlashing { line(.warning, "If it starts flashing", "Pull over and stop", Look.stop, Look.stop, Look.stop).background(Look.stopTint) }
        }
        .background(Look.card).clipShape(.rect(cornerRadius: Look.Corner.card)).padding(.horizontal, 16 - Look.side)
    }
    private func line(_ icon: Glyph.Kind, _ ask: String, _ answer: String, _ a: Color, _ b: Color, _ c: Color) -> some View {
        HStack(spacing: 13) {
            Glyph(icon, size: 24, color: a)
            VStack(alignment: .leading, spacing: 1) { Text(ask).type(15).foregroundStyle(b); Text(answer).type(17, 600).foregroundStyle(c) }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.vertical, 11).frame(minHeight: 66).accessibilityElement(children: .combine)
    }

    @ViewBuilder private var foot: some View {
        if advice.urgency == .stop { HelpButtons() }
        else if let save, advice.urgency != .info {
            Pair {
                CallButton()
                Button { if let saved { app.open(.saved(saved, isNew: true)) } else { let id = save(); saved = id; app.open(.saved(id, isNew: true)) } } label: { IconLabel(saved == nil ? .save : .saved, saved == nil ? "Save this" : "Saved") }.buttonStyle(.main).accessibilityIdentifier("save")
            }
        }
        else { Button("Done") { app.home() }.buttonStyle(.main).accessibilityIdentifier("done") }
    }
}

struct SaveRow: View {
    @Environment(AppModel.self) private var app
    @Binding var saved: UUID?
    let save: () -> UUID
    var body: some View {
        Button { let id = saved ?? save(); saved = id; app.open(.saved(id, isNew: true)) } label: { IconLabel(saved == nil ? .save : .saved, saved == nil ? "Save this for later" : "Saved") }.buttonStyle(.quiet).padding(.horizontal, 16 - Look.side).accessibilityIdentifier("save")
    }
}

/// Asks who to call, then calls.
struct CallButton: View {
    @Environment(AppModel.self) private var app
    var kind = MainButton.Kind.tinted
    @State private var isCalling = false
    var body: some View {
        Button { isCalling = true } label: { IconLabel(.phone, "Call for help") }.buttonStyle(MainButton(kind: kind)).accessibilityIdentifier("call")
            .confirmationDialog("Who do you want to call?", isPresented: $isCalling, titleVisibility: .visible) {
                Button("Emergency, 911") { Caller.call("911") }
                if !app.garage.helpNumber.isEmpty { Button("\(app.garage.helpName.isEmpty ? "My helper" : app.garage.helpName), \(app.garage.helpNumber)") { Caller.call(app.garage.helpNumber) } }
                else { Button("Add my roadside number") { app.open(.settings) } }
            } message: { Text("Call 911 if anyone is hurt, there is fire, or the car is in the way of traffic.") }
    }
}

/// The two things someone at the side of the road needs.
struct HelpButtons: View {
    var kind = MainButton.Kind.stop
    var body: some View { VStack(spacing: 10) { CallButton(kind: kind); LocationButton() } }
}
struct LocationButton: View {
    @State private var isSending = false
    var body: some View {
        Button { isSending = true } label: { IconLabel(.pin, "Send my location") }.buttonStyle(.tinted).accessibilityIdentifier("send-location")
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
            HStack { Text("Send my location").type(24, 720); Spacer(); Button { dismiss() } label: { Glyph(.close, size: 22).frame(width: 44, height: 44, alignment: .trailing) }.accessibilityLabel("Close").accessibilityIdentifier("close") }.padding(.top, 18)
            switch place.status {
            case .idle, .looking:
                Para("Finding where you are. Stay clear of traffic while you wait.").padding(.top, 10)
                ProgressView().padding(.top, 24)
            case let .found(a, b, within):
                let link = Place.link(a, b)
                Text(String(format: "%.5f, %.5f", a, b)).type(28, 660).padding(.top, 16).minimumScaleFactor(0.6).lineLimit(1)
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
        .presentationDetents([.height(340), .large]).presentationBackground(Look.page)
        .task { place.find() }
    }
}

/// "Is it this one?" The drawing large, then what it is doing. One light can mean different things.
struct CheckScreen: View {
    @Environment(AppModel.self) private var app
    let sign: String
    /// Set when the light was found in a photo.
    var match: PhotoMatch? = nil
    var body: some View {
        let found = app.library.light(sign, guide: app.guide), states = found?.light.states ?? [], color = found?.light.color ?? app.color(sign)
        // What a light does only while the car starts or stops comes last. It is rarely what someone is asking about.
        let all = Array(states.enumerated()), hasOther = states.contains { $0.when != .startup }
        let main = all.filter { !hasOther || $0.element.when != .startup }, rare = all.filter { hasOther && $0.element.when == .startup }
        Screen(bar: { if match != nil { Button("Retake") { app.cover = .camera }.buttonStyle(TextButton()).accessibilityIdentifier("retake") } }, page: {
            Text("Is it this one?").headline().padding(.top, 6).padding(.bottom, 16).accessibilityAddTraits(.isHeader).accessibilityIdentifier("title")
            panel(color)
            if states.contains(where: { $0.when == .flashing || $0.when == .flashThenSteady }) { Hint("Once you\u{2019}re parked, watch it for a few seconds.").padding(.top, 16) }
            Color.clear.frame(height: 14)
            Card {
                if states.count > 1 {
                    ForEach(main, id: \.offset) { i, s in
                        let w = Self.words(s, among: states)
                        Row(id: "state-\(i)") { app.open(.answer(sign, i)) } label: { RowLabel(title: w.title, detail: w.detail) { BeatTile(art: app.art(sign), color: s.color ?? color, beat: s.when.beat) } }
                    }
                } else {
                    Row(id: "state-0") { app.open(.answer(sign, states.isEmpty ? nil : 0)) } label: { RowLabel(title: "Yes, that\u{2019}s it") { BeatTile(art: app.art(sign), color: color, beat: .steady) } }
                }
                Row(id: "state-unsure") { app.open(states.count > 1 ? .answer(sign, nil) : .allLights) } label: {
                    RowLabel(title: "Not sure", detail: states.count > 1 ? "You\u{2019}ll get the safer advice" : "Compare it with the other lights") { Glyph(.question, size: 24, color: .white).frame(width: 92, height: 56).background(Look.dash, in: .rect(cornerRadius: Look.Corner.tile)).overlay { RoundedRectangle(cornerRadius: Look.Corner.tile).strokeBorder(Look.dashEdge, lineWidth: 1) } }
                }
            }
            VStack(spacing: 6) {
                Button("No, show me other lights", action: other).buttonStyle(.tinted).accessibilityIdentifier("other-lights")
                Button("More than one light is on") { app.cover = .pickLights([sign]) }.buttonStyle(TextButton()).accessibilityIdentifier("more-lights")
            }
            .padding(.horizontal, 16 - Look.side).padding(.top, 16)
            if !rare.isEmpty {
                SectionTitle("Something else?")
                Card { ForEach(rare, id: \.offset) { i, s in Row(id: "state-\(i)") { app.open(.answer(sign, i)) } label: { RowLabel(s.label) } } }
            }
        })
    }
    @ViewBuilder private func panel(_ color: LightColor) -> some View {
        if let match, let photo = app.photo {
            DashPanel {
                VStack(spacing: 0) {
                    MarkedPhoto(session: photo, order: [match.id], height: 232)
                    HStack(spacing: 12) { Lamp(app.art(sign), color, height: 26, maxWidth: 40); Text(app.name(sign)).type(20, 600) }.padding(.vertical, 16)
                }
            }
        } else {
            DashPanel(hasTicks: true) {
                VStack(spacing: 22) {
                    Lamp(app.art(sign), color, height: 108, maxWidth: 170)
                    Text(app.name(sign)).type(20, 600).multilineTextAlignment(.center).padding(.horizontal, 24)
                }
                .frame(minHeight: 252)
            }
            .accessibilityElement(children: .combine)
        }
    }
    private func other() {
        if let match, let id = app.photo?.id { app.open(.pick(id, match.id)) }
        else if case .allLights = app.paths[app.tab]?.dropLast().last { app.back() } else { app.open(.allLights) }
    }
    /// Plain "stays on" and "flashing" become an answer to the question. Longer cases keep their own words.
    static func words(_ s: LightCase, among all: [LightCase]) -> (title: String, detail: String?) {
        if ["Stays on", "Comes on and stays on", "Comes on while driving and stays on"].contains(s.label) { return ("Yes, it stays on", nil) }
        if ["Flashes", "Flashing", "Blinks", "Flashes while driving", "Flashes while you drive", "Flashing while driving", "Keeps flashing while driving"].contains(s.label) { return ("Yes, it\u{2019}s flashing", "On, off, on, off") }
        return (s.label, nil)
    }
}

struct LightAnswer: View {
    /// "High beams on" and "High beams are on" say the same, so only one of them is shown.
    private static func same(_ name: String, _ title: String) -> Bool {
        let words = title.lowercased().split(separator: " ")
        return name.lowercased().split(separator: " ").contains { n in n.count > 3 && words.contains { $0.hasPrefix(n.prefix(5)) } }
    }
    @Environment(AppModel.self) private var app
    let sign: String
    /// Nil means the driver isn't sure what the light is doing.
    let state: Int?
    var body: some View {
        if let found = app.library.light(sign, guide: app.guide) {
            let light = found.light, i = index(light), s = light.states[i], steps = s.steps ?? []
            let flash = s.urgency != .stop && s.when != .flashing && app.library.whenFlashing(sign, guide: app.guide) == .stop
            AdviceScreen(advice: Advice(urgency: s.urgency, title: s.title, meaning: s.meaning, steps: steps, note: s.note, sources: [s.source], isGeneral: found.isGeneral, drive: Drive.advice(s.urgency, steps: steps), stopsIfFlashing: flash), subject: light.states.count == 1 && Self.same(light.name, s.title) ? s.title : light.name,
                         save: { app.save(lights: [LitLight(sign, state: state == nil ? nil : i)], urgency: s.urgency) }) {
                AnswerHead(title: light.name, detail: state == nil && light.states.count > 1 ? "Not sure, so this is the safer advice" : light.states.count > 1 ? s.label : nil) { LampTile(art: app.art(sign), color: s.color ?? light.color, beat: s.when.beat) }
            } more: { more(light, s, i) }
        } else {
            AdviceScreen(advice: Advice(urgency: .unsure, title: "", meaning: "We don\u{2019}t have a checked answer for this light.", steps: ["Look it up in your owner\u{2019}s manual", "If the car feels wrong, stop somewhere safe"], note: nil, sources: [])) { AnswerHead(title: app.name(sign)) { LampTile(art: app.art(sign), color: app.color(sign)) } } more: { EmptyView() }
        }
    }
    @ViewBuilder private func more(_ light: Light, _ s: LightCase, _ i: Int) -> some View {
        if s.urgency != .info || system != nil || light.looks != nil || light.startup == true {
        SectionTitle("More about this light")
        Card {
            if s.urgency != .info {
                Row(id: "more-lights") { app.cover = .pickLights([sign]) } label: { RowLabel("Other lights are on too") }
                Row(id: "questions") { app.open(.questions([LitLight(sign, state: i)])) } label: { RowLabel("Answer a few questions", detail: "Helps you and your mechanic") }
            }
            if let id = system { Row(id: "system") { app.open(.system(id)) } label: { RowLabel("How it works") } }
            if let t = light.startupText, light.startup == true { Fact(label: "When you start the car", text: t) }
            if let looks = light.looks { Fact(label: "Looks like", text: looks) }
        }
        }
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

struct MessageAnswer: View {
    @Environment(AppModel.self) private var app
    let index: Int
    var body: some View {
        let all = app.guide.allMessages
        if all.indices.contains(index) {
            let m = all[index]
            AdviceScreen(advice: Advice(urgency: m.urgency, title: m.title, meaning: m.meaning, steps: m.steps ?? [], note: m.note, sources: [m.source]), save: { app.save(messages: [m.text], urgency: m.urgency) }) {
                AnswerHead(title: "\u{201C}\(m.text)\u{201D}", detail: "On the car\u{2019}s screen") { IconTile(icon: .message) }
            } more: {
                if let s = m.sign, app.guide.light(s) != nil {
                    Card { Row(id: "message-light") { app.open(app.page(for: s)) } label: { RowLabel(title: "\(app.name(s)) light", detail: "It can come on with this message") { LampTile(art: app.art(s), color: app.color(s)) } } }.padding(.top, 24)
                }
            }
        }
    }
}

struct SymptomAnswer: View {
    @Environment(AppModel.self) private var app
    let id: String
    var body: some View {
        if let s = app.guide.allSymptoms.first(where: { $0.id == id }) {
            AdviceScreen(advice: Advice(urgency: s.urgency, title: s.title, meaning: s.meaning, steps: s.steps ?? [], note: s.note, sources: [s.source]), save: { app.save(symptoms: [s.id], urgency: s.urgency) }) {
                AnswerHead(title: s.name, detail: "What you noticed") { IconTile(icon: .sound) }
            } more: { EmptyView() }
        }
    }
}
