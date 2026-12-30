import DashwiseKit
import SwiftUI

/// Every light with its name, sorted the way a driver sees them: by color.
struct AllLightsScreen: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Screen("All lights") {
            Hint("Tap the one that looks like yours.").padding(.top, -8).padding(.bottom, 16)
            VStack(spacing: 0) {
                Button { app.open(.describe("")) } label: { HStack(spacing: 10) { Glyph(.search, size: 18, color: Look.soft); Text("Search by name, shape or color").type(17).foregroundStyle(Look.soft); Spacer(minLength: 0) }.padding(.horizontal, 14).frame(minHeight: 50).background(Look.card, in: .rect(cornerRadius: Look.Corner.tile)).contentShape(.rect) }
                    .buttonStyle(Quiet()).accessibilityIdentifier("search-lights")
                Button("More than one is on? Pick them all") { app.cover = .pickLights([]) }.buttonStyle(TextButton()).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6).accessibilityIdentifier("pick-several")
            }
            LightGrid { app.open(.check($0)) }
            if app.guide.isGeneral { GeneralNote().padding(.top, 14) }
        }
    }
}

struct LightGrid: View {
    @Environment(AppModel.self) private var app
    var chosen: Set<String> = []
    let tap: (String) -> Void
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        let signs = app.library.signs.map(\.id).filter { app.guide.light($0) != nil }
        ForEach(LightColor.allCases, id: \.self) { c in
            let here = signs.filter { app.color($0) == c }
            if !here.isEmpty {
                SectionTitle(c.word)
                DashPanel {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: type.isAccessibilitySize ? 2 : 3), spacing: 4) {
                        ForEach(here, id: \.self) { cell($0, c) }
                    }
                    .padding(8)
                }
            }
        }
    }
    private func cell(_ s: String, _ c: LightColor) -> some View {
        let on = chosen.contains(s)
        return Button { tap(s) } label: {
            VStack(spacing: 10) {
                Lamp(app.art(s), c, height: 40, maxWidth: 60).frame(height: 46)
                Text(app.name(s)).type(13, 540).foregroundStyle(Color(hex: 0xD5DEEC)).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.85).frame(minHeight: 34, alignment: .top)
            }
            .padding(.horizontal, 4).padding(.top, 18).padding(.bottom, 8).frame(maxWidth: .infinity)
            .background { if on { RoundedRectangle(cornerRadius: 20).fill(Color(hex: 0x173B7D)) } }
            .overlay(alignment: .topTrailing) { if on { Image(systemName: "checkmark.circle.fill").font(.system(size: 21, weight: .semibold)).foregroundStyle(.white, Look.blue).padding(8) } }
            .contentShape(.rect)
        }
        .buttonStyle(Quiet()).accessibilityIdentifier("light-" + s).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// "Which others are on?"
struct PickLightsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let have: [String]
    @State private var chosen: [String] = []
    var body: some View {
        Screen("Tap every light that is on", page: {
            VStack(alignment: .leading, spacing: 0) { LightGrid(chosen: Set(chosen)) { s in if let i = chosen.firstIndex(of: s) { chosen.remove(at: i) } else { chosen.append(s) } } }.padding(.top, -14)
        }, foot: {
            Button(chosen.count < 2 ? "Show what it means" : "Show what these \(chosen.count) mean") {
                let lit = chosen.map { LitLight($0) }
                dismiss()
                if app.photo != nil, (app.paths[app.tab] ?? []).contains(where: { if case .results = $0 { true } else { false } }) { app.photo?.added = chosen.filter { s in !(app.photo?.matches.compactMap { app.photo?.sign($0) }.contains(s) ?? false) }; backToPhoto() }
                else if lit.count == 1 { app.open(.check(lit[0].sign)) } else { app.open(.together(lit)) }
            }
            .buttonStyle(.main).disabled(chosen.isEmpty).accessibilityIdentifier("chosen-done")
        })
        .environment(\.goBack, { dismiss() })
        .onAppear { chosen = have.filter { !$0.isEmpty } }
    }
    /// The photo's own list shows everything that is on.
    private func backToPhoto() { while let last = app.paths[app.tab]?.last { if case .results = last { return }; app.back() } }
}

/// The microphone next to a text field.
struct MicButton: View {
    let listener: Listener
    let action: () -> Void
    var body: some View {
        let on = listener.status == .listening
        Button(action: action) { Glyph(on ? .stop : .mic, size: 21, color: on ? .white : Look.onTint).frame(width: 54, height: 54).background(on ? Look.blue : Look.tint, in: .rect(cornerRadius: Look.Corner.button)) }
            .buttonStyle(Quiet()).accessibilityLabel(on ? "Stop listening" : "Say it").accessibilityIdentifier("mic")
    }
}

/// Finds a light from everyday words, typed or spoken.
struct DescribeScreen: View {
    @Environment(AppModel.self) private var app
    @State var text: String
    @State private var listener = Listener()
    @FocusState private var isTyping: Bool
    init(text: String) { _text = State(initialValue: text == "\u{1F3A4}" ? "" : text); startsListening = text == "\u{1F3A4}"; startsTyping = text.isEmpty }
    private let startsListening: Bool, startsTyping: Bool
    var body: some View {
        let hits = app.describer.find(text)
        let mine = hits.filter { app.guide.light($0.sign) != nil }, others = app.guide.isGeneral ? [] : hits.filter { app.guide.light($0.sign) == nil && app.library.general.light($0.sign) != nil }
        Screen("Describe the light") {
            HStack(spacing: 10) {
                Field(hint: "What does it look like?", text: $text, id: "describe-field", caps: .never).focused($isTyping)
                MicButton(listener: listener) { isTyping = false; Task { await listener.toggle() } }
            }
            switch listener.status {
            case .listening: Hint("Listening. Say the color and the shape.").padding(.top, 10)
            case .refused: Hint("The microphone is turned off for Dashwise. You can type instead, or turn it on in Settings.").padding(.top, 10)
            case .unavailable: Hint("Voice isn\u{2019}t available on this phone right now. You can type instead.").padding(.top, 10)
            case .idle: EmptyView()
            }
            if text.plain.isEmpty { hints } else if hits.isEmpty { nothing } else {
                SectionTitle(mine.count == 1 ? "This could be it" : mine.isEmpty ? "Not on your car\u{2019}s list" : "Which one looks right?")
                if !mine.isEmpty { Card { ForEach(mine) { hit($0.sign) } } }
                if !others.isEmpty, mine.count < 2 {
                    if mine.isEmpty { Hint("Your car\u{2019}s manual doesn\u{2019}t show these, so the answer is general.").padding(.bottom, 12) } else { SectionTitle("On other cars") }
                    Card { ForEach(others.prefix(4)) { hit($0.sign) } }
                }
                Button("None of these. Show all lights") { app.open(.allLights) }.buttonStyle(.tinted).padding(.horizontal, 16 - Look.side).padding(.top, 16)
            }
        }
        .onChange(of: listener.text) { _, t in if !t.isEmpty { text = t } }
        .onAppear { if startsListening { Task { await listener.start() } } else if startsTyping, !Launch.isStill { isTyping = true } }
        .onDisappear { listener.stop() }
    }
    private func hit(_ s: String) -> some View {
        Row(id: "hit-" + s) { app.open(.check(s)) } label: {
            RowLabel(title: app.name(s), detail: app.library.light(s, guide: app.guide)?.light.looks ?? app.library.sign(s)?.looks) { LampTile(art: app.art(s), color: app.color(s), size: 54) }
        }
    }
    @ViewBuilder private var hints: some View {
        SectionTitle("Say what you see, like")
        // Only lights this car has, so that every example leads somewhere.
        let ideas = [("slip", "Yellow car with squiggly lines"), ("tire", "Orange horseshoe with an exclamation mark"), ("oil", "Red oil can"), ("charge", "Red battery"), ("steering", "Steering wheel with an exclamation mark"), ("brake", "Red circle with an exclamation mark")]
        Card { ForEach(ideas.filter { app.guide.light($0.0) != nil }, id: \.0) { s, h in Row { text = h; isTyping = false } label: { RowLabel(title: "\u{201C}\(h)\u{201D}", hasChevron: false) { LampTile(art: app.art(s), color: app.color(s)) } } } }
        Card {
            Row(id: "describe-photo") { app.cover = .camera } label: { RowLabel(title: "Take a photo instead") { RowIcon("camera") } }
            Row(id: "describe-all") { app.open(.allLights) } label: { RowLabel(title: "Look through all lights") { RowIcon("square.grid.2x2") } }
        }
        .padding(.top, 14)
    }
    @ViewBuilder private var nothing: some View {
        Blank(icon: "magnifyingglass", title: "No light matches that", text: "Try the color and one shape you can see, like \u{201C}red battery\u{201D}. Or find it another way.", id: "no-match").padding(.top, 16)
        VStack(spacing: 10) {
            Button("Show all lights") { app.open(.allLights) }.buttonStyle(.main)
            Button { app.cover = .camera } label: { IconLabel(.camera, "Take a photo") }.buttonStyle(.tinted)
        }
        .padding(.horizontal, 16 - Look.side).padding(.top, 22)
    }
}

/// The words on the car's screen.
struct MessagesScreen: View {
    @Environment(AppModel.self) private var app
    @State private var text = ""
    var body: some View {
        let all = app.guide.allMessages
        let found = text.plain.isEmpty ? Array(all.indices) : MessageFinder(app.guide).find(text).map(\.index)
        Screen("What does your car\u{2019}s screen say?") {
            if all.isEmpty {
                Blank(icon: "text.alignleft", title: app.garage.car == nil ? "Every car has its own words" : "We don\u{2019}t have this car\u{2019}s messages", text: app.garage.car == nil ? "Add your car to look up the message it shows. If a light is on too, you can look that up right now." : "We haven\u{2019}t read its manual. If a light is on with the message, look that up instead.").padding(.top, -10)
                VStack(spacing: 10) {
                    if app.garage.car == nil { Button("Add my car") { app.cover = .addCar }.buttonStyle(.main).accessibilityIdentifier("messages-add-car") }
                    Button("Look up a light") { app.open(.allLights) }.buttonStyle(MainButton(kind: app.garage.car == nil ? .tinted : .filled))
                }
                .padding(.horizontal, 16 - Look.side).padding(.top, 18)
            } else {
                Field(hint: "Type the words you see", text: $text, id: "message-field").padding(.bottom, 14)
                if found.isEmpty {
                    Para("Your car\u{2019}s manual has no message like that. Check the spelling, or look up the light that is on.").padding(.vertical, 8)
                    Button("Show all lights") { app.open(.allLights) }.buttonStyle(.main).padding(.horizontal, 16 - Look.side).padding(.top, 10)
                } else {
                    if text.plain.isEmpty {
                        ForEach(Self.groups, id: \.title) { g in
                            let here = found.filter { g.has.contains(all[$0].urgency) }.sorted { all[$0].text < all[$1].text }
                            if !here.isEmpty { SectionTitle(g.title); list(here, all) }
                        }
                    } else { list(found, all) }
                }
            }
        }
    }
}

private extension MessagesScreen {
    /// The ones that can't wait come first, because nobody reads a long list to the end.
    static let groups: [(title: String, has: [Urgency])] = [("Stop for these", [.stop]), ("Get these checked", [.soon]), ("Things to do yourself", [.care, .unsure]), ("Just telling you something", [.info])]
    func list(_ found: [Int], _ all: [CarMessage]) -> some View {
        Card { ForEach(found, id: \.self) { i in
            let m = all[i]
            Row(id: "message-\(i)") { app.open(.message(i)) } label: { RowLabel(title: "\u{201C}\(m.text)\u{201D}", detail: m.title) { if m.urgency == .stop { RowIcon("exclamationmark.octagon.fill", color: Look.stop) } } }
        } }
    }
}

struct SymptomsScreen: View {
    @Environment(AppModel.self) private var app
    @State private var sense = Symptom.Sense.sound
    var body: some View {
        let all = app.guide.allSymptoms
        Screen("What do you notice?", page: {
            if all.isEmpty {
                Para("We list sounds and smells only for cars whose manual we have read. These steps work for any car.").padding(.bottom, 16)
                Card { ForEach(app.guide.allEmergencies) { e in Row { app.open(.emergency(e.id)) } label: { RowLabel(title: e.name) { RowIcon(e.icon) } } } }
            } else {
                HStack(spacing: 8) {
                    ForEach(Symptom.Sense.allCases.filter { s in all.contains { $0.sense == s } }, id: \.self) { s in Choice(title: s.word, isOn: sense == s, id: "sense-" + s.rawValue) { sense = s } }
                }
                .padding(.horizontal, 16 - Look.side).padding(.bottom, 14)
                Card { ForEach(all.filter { $0.sense == sense }.sorted { $0.urgency < $1.urgency }) { s in Row(id: "symptom") { app.open(.symptom(s.id)) } label: { RowLabel(s.name, detail: s.action, detailColor: s.urgency == .stop ? Look.stop : Look.soft) } } }
                Hint("Can\u{2019}t find it? If the car feels unsafe, stop somewhere safe and call for help.").padding(.top, 14)
            }
        }, foot: { CallButton() })
    }
}
extension Symptom.Sense { var word: String { switch self { case .sound: "Sound"; case .smell: "Smell"; case .feel: "Feel"; case .see: "Sight" } } }
