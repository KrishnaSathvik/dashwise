import DashwiseKit
import SwiftUI

/// One answer, whatever it is about.
struct Advice {
    var urgency: Urgency
    /// The big title: what to do.
    var action: String
    var title: String
    var meaning: String
    var steps: [String]
    var note: String?
    var sources: [Source]
    var isGeneral = false
    /// "Can I keep driving?". Nil where the question makes no sense, as with a parked car.
    var drive: Drive? = nil
    /// Set when the same light means "stop" as soon as it flashes.
    var stopsIfFlashing = false
    /// Why this can't wait, when it says "Stop now".
    var why = "This can\u{2019}t wait"
    var spoken: String { ([action + ".", urgency == .stop ? "" : drive.map { "Can I keep driving? " + $0.rawValue + "." } ?? "", title == action ? "" : title + ".", meaning] + steps.map { $0 + "." } + [note ?? "", stopsIfFlashing ? "If it starts flashing, pull over and stop." : ""]).joined(separator: " ") }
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
    var action = "Stop now"
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "exclamationmark.octagon.fill").font(.system(size: 34, weight: .semibold)).padding(.bottom, 4)
            Text(action).type(action.count > 12 ? 38 : 48, 760).tracking(-1.2).lineLimit(action.count > 12 ? 2 : 1).minimumScaleFactor(0.6).accessibilityIdentifier("urgency").accessibilityAddTraits(.isHeader)
            Text(title).type(20, 600).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white).padding(22).frame(maxWidth: .infinity, alignment: .leading)
        .background(Look.stopFill, in: .rect(cornerRadius: Look.Corner.panel)).padding(.horizontal, 16 - Look.side)
    }
}

/// "Can I keep driving?" and what changes when the light flashes.
struct DriveCard: View {
    let drive: Drive?
    var stopsIfFlashing = false
    var body: some View {
        if drive != nil || stopsIfFlashing {
            VStack(spacing: 0) {
                if let drive { line(.wheel, "Can I keep driving?", drive.rawValue, Look.link, Look.soft, Look.ink) }
                if stopsIfFlashing { line(.warning, "If it starts flashing", "Pull over and stop", Look.stop, Look.stop, Look.stop).background(Look.stopTint) }
            }
            .background(Look.card).clipShape(.rect(cornerRadius: Look.Corner.card)).padding(.horizontal, 16 - Look.side)
        }
    }
    private func line(_ icon: Glyph.Kind, _ ask: String, _ answer: String, _ a: Color, _ b: Color, _ c: Color) -> some View {
        HStack(spacing: 13) {
            Glyph(icon, size: 24, color: a)
            VStack(alignment: .leading, spacing: 1) { Text(ask).type(15).foregroundStyle(b); Text(answer).type(17, 600).foregroundStyle(c) }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.vertical, 11).frame(minHeight: 66).accessibilityElement(children: .combine)
    }
}

/// Call for help beside Save, at the bottom of every answer that can wait.
struct CallAndSave: View {
    @Environment(AppModel.self) private var app
    @Binding var saved: UUID?
    let save: () -> UUID
    var body: some View {
        Pair {
            CallButton()
            Button { let id = saved ?? save(); saved = id; app.open(.saved(id, isNew: true)) } label: { IconLabel(saved == nil ? .save : .saved, saved == nil ? "Save this" : "Saved") }.buttonStyle(.main).accessibilityIdentifier("save")
        }
    }
}

/// Leaves a finished answer without going back step by step.
struct CloseButton: View {
    @Environment(AppModel.self) private var app
    var body: some View { Button("Done") { app.home() }.buttonStyle(TextButton()).accessibilityIdentifier("close-answer") }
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
        Screen(bar: { SpeakButton(text: advice.spoken); if advice.urgency == .stop || (save != nil && advice.urgency != .info) { CloseButton() } }, page: {
            head
            if advice.urgency == .stop { stop } else { calm }
            more
        }, foot: { foot })
        .sensoryFeedback(.success, trigger: saved)
    }

    @ViewBuilder private var stop: some View {
        StopPanel(title: advice.why, action: advice.action).padding(.top, 14)
        SectionTitle("Do this")
        Steps(steps: advice.steps, isStop: true)
        SectionTitle("What it means")
        meaning
        if let save { SaveRow(saved: $saved, save: save).padding(.top, 16) }
        if advice.isGeneral { GeneralNote().padding(.top, 14) }
    }
    @ViewBuilder private var calm: some View {
        Text(advice.action).headline().padding(.top, 14).padding(.bottom, 14).accessibilityAddTraits(.isHeader).accessibilityIdentifier("urgency")
        DriveCard(drive: advice.drive, stopsIfFlashing: advice.stopsIfFlashing)
        SectionTitle("What it means").padding(.top, advice.drive == nil && !advice.stopsIfFlashing ? -22 : 0)
        meaning
        if !advice.steps.isEmpty { SectionTitle("What to do"); Steps(steps: advice.steps) }
        if let n = advice.note { Hint(n).padding(.top, 10) }
        if advice.urgency != .info { ShopCard(action: advice.action, steps: advice.steps) }
        if advice.isGeneral { GeneralNote().padding(.top, 16) }
    }
    private var meaning: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !advice.title.isEmpty, advice.title != subject, advice.title != advice.action { Text(advice.title).type(17, 600).fixedSize(horizontal: false, vertical: true) }
            Para(advice.meaning)
            if advice.urgency == .stop, let n = advice.note { Para(n).padding(.top, 6) }
            SourceLines(sources: advice.sources)
        }
    }
    @ViewBuilder private var foot: some View {
        if advice.urgency == .stop { HelpButtons() }
        else if let save, advice.urgency != .info {
            CallAndSave(saved: $saved, save: save)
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
    @State private var wanted: Nearby?
    var body: some View {
        Button { isCalling = true } label: { IconLabel(.phone, "Call for help") }.buttonStyle(MainButton(kind: kind)).accessibilityIdentifier("call")
            .confirmationDialog("Who do you want to call?", isPresented: $isCalling, titleVisibility: .visible) {
                Button("Emergency, 911") { Caller.call("911") }
                if !app.garage.helpNumber.isEmpty { Button("\(app.garage.helpName.isEmpty ? "My helper" : app.garage.helpName), \(app.garage.helpNumber)") { Caller.call(app.garage.helpNumber) } }
                Button("Find a tow truck nearby") { wanted = .tow }
                if app.garage.helpNumber.isEmpty { Button("Add my insurance or auto club number") { app.open(.settings) } }
            } message: { Text("Call 911 if anyone is hurt, there is fire, or the car is in the way of traffic.") }
            .opensMaps($wanted)
    }
}

/// What someone at the side of the road needs: a call first, then a tow truck or a way to say where they are.
struct HelpButtons: View {
    var kind = MainButton.Kind.stop
    var body: some View { VStack(spacing: 10) { CallButton(kind: kind); Pair { TowButton(); LocationButton(hasIcon: false) } } }
}
struct LocationButton: View {
    var hasIcon = true
    @State private var isSending = false
    var body: some View {
        Button { isSending = true } label: { if hasIcon { IconLabel(.pin, "Send my location") } else { Text("Send my location") } }.buttonStyle(.tinted).accessibilityIdentifier("send-location")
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
                let canTell = app.library.whenFlashing(sign, guide: app.guide) == .stop
                Row(id: "state-unsure") { app.open(canTell ? .flashing(sign) : states.count > 1 ? .answer(sign, nil) : .allLights) } label: {
                    RowLabel(title: "Not sure", detail: canTell ? "We\u{2019}ll help you tell" : states.count > 1 ? "You\u{2019}ll get the more careful advice" : "Compare it with the other lights") { Glyph(.question, size: 24, color: .white).frame(width: 92, height: 56).background(Look.dash, in: .rect(cornerRadius: Look.Corner.tile)).overlay { RoundedRectangle(cornerRadius: Look.Corner.tile).strokeBorder(Look.dashEdge, lineWidth: 1) } }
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

/// For a light that means "stop" only when it flashes: how to tell, before anything red.
struct FlashingScreen: View {
    @Environment(AppModel.self) private var app
    let sign: String
    var body: some View {
        let light = app.library.light(sign, guide: app.guide)?.light, all = Array((light?.states ?? []).enumerated())
        let steady = all.first { $0.element.when == .steady || $0.element.when == .any }, flash = all.first { $0.element.when == .flashing && $0.element.urgency == .stop }
        Screen("Is it flashing?") {
            AnswerHead(title: app.name(sign), detail: "If it flashes, stop. If it stays on, \((steady?.element.action ?? "Get it checked soon").lowercasedFirst).") { LampTile(art: app.art(sign), color: light?.color ?? app.color(sign)) }.padding(.top, -8)
            SectionTitle("How to tell")
            Steps(steps: ["If you\u{2019}re driving, stop somewhere safe first", "Look at the light before you switch the car off", "Count slowly to ten and watch it"])
            SectionTitle("What did it do?")
            Pair {
                if let steady { choice("It stays on", "The whole time", light, .steady, "flash-no") { app.open(.answer(sign, steady.offset)) } }
                if let flash { choice("It flashes", "On, off, on, off", light, .slow, "flash-yes") { app.open(.answer(sign, flash.offset)) } }
            }
            .padding(.horizontal, 16 - Look.side)
            Card {
                Row(id: "flash-unsure") { app.open(.answer(sign, nil)) } label: { RowLabel("I still can\u{2019}t tell", detail: "You\u{2019}ll get the careful advice, just in case") }
                if let start = all.first(where: { $0.element.when == .startup }) { Row(id: "flash-start") { app.open(.answer(sign, start.offset)) } label: { RowLabel("Only when I switched the car on", detail: "That means something else") } }
            }
            .padding(.top, 12)
        }
    }
    private func choice(_ title: String, _ detail: String, _ light: Light?, _ beat: Lamp.Beat, _ id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 12) {
                BeatTile(art: app.art(sign), color: light?.color ?? app.color(sign), beat: beat, size: CGSize(width: 132, height: 68), hasEdge: false)
                VStack(spacing: 1) { Text(title).type(17, 600); Text(detail).type(13).foregroundStyle(Look.dim) }.multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.white).padding(.vertical, 16).padding(.horizontal, 8).frame(maxWidth: .infinity)
            .background(Look.dash, in: .rect(cornerRadius: Look.Corner.card)).overlay { RoundedRectangle(cornerRadius: Look.Corner.card).strokeBorder(Look.dashEdge, lineWidth: 1) }.contentShape(.rect)
        }
        .buttonStyle(Quiet()).accessibilityLabel(title + ". " + detail).accessibilityIdentifier(id)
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
            let couldFlash = state == nil && s.urgency == .stop && s.when == .flashing
            AdviceScreen(advice: Advice(urgency: s.urgency, action: s.action, title: s.title, meaning: s.meaning, steps: steps, note: s.note, sources: [s.source], isGeneral: found.isGeneral, drive: Drive.advice(s.urgency, steps: steps), stopsIfFlashing: flash, why: couldFlash ? "It may be flashing, and flashing can\u{2019}t wait" : "This can\u{2019}t wait"), subject: light.states.count == 1 && Self.same(light.name, s.title) ? s.title : light.name,
                         save: { app.save(lights: [LitLight(sign, state: state == nil ? nil : i)], urgency: s.urgency) }) {
                AnswerHead(title: light.name, detail: couldFlash ? "You couldn\u{2019}t tell, so this is the careful advice" : state == nil && light.states.count > 1 ? "Not sure, so this is the more careful advice" : light.states.count > 1 ? s.label : nil) { LampTile(art: app.art(sign), color: s.color ?? light.color, beat: s.when.beat) }
            } more: {
                if couldFlash, let n = light.states.firstIndex(where: { $0.when == .steady || $0.when == .any }) {
                    Card { Row(id: "steady-after-all") { app.swap(.answer(sign, n)) } label: { RowLabel(title: "It only stays on", detail: "Open that answer instead") { BeatTile(art: app.art(sign), color: light.color, beat: .steady) } } }.padding(.top, 22)
                }
                more(light, s, i)
            }
        } else {
            AdviceScreen(advice: Advice(urgency: .unsure, action: "Look it up in your manual", title: "", meaning: "We don\u{2019}t have a checked answer for this light.", steps: ["Look it up in your owner\u{2019}s manual", "If the car feels wrong, stop somewhere safe"], note: nil, sources: [])) { AnswerHead(title: app.name(sign)) { LampTile(art: app.art(sign), color: app.color(sign)) } } more: { EmptyView() }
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
            if let name = light.official { Fact(label: "What the manual and repair shops call it", text: name) }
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
            AdviceScreen(advice: Advice(urgency: m.urgency, action: m.action, title: m.title, meaning: m.meaning, steps: m.steps ?? [], note: m.note, sources: [m.source], drive: m.drive), save: { app.save(messages: [m.text], urgency: m.urgency) }) {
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
            AdviceScreen(advice: Advice(urgency: s.urgency, action: s.action, title: s.title, meaning: s.meaning, steps: s.steps ?? [], note: s.note, sources: [s.source], drive: s.drive), save: { app.save(symptoms: [s.id], urgency: s.urgency) }) {
                AnswerHead(title: s.name, detail: "What you noticed") { IconTile(icon: .sound) }
            } more: { EmptyView() }
        }
    }
}
