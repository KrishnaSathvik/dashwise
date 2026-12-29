import DashwiseKit
import SwiftUI

/// Every light with its name, sorted the way a driver sees them: by color.
struct AllLightsScreen: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Screen(isDark: true) { Text("All lights") } dash: { EmptyView() } page: {
            Button { app.open(.describe("")) } label: {
                HStack { Text("Search by name, shape or color").type(16, 480).foregroundStyle(Look.dim).frame(maxWidth: .infinity, alignment: .leading) }.padding(.horizontal, 16).frame(minHeight: 50)
                    .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color(hex: 0x5A5C63), lineWidth: 1.5) }.contentShape(.rect)
            }
            .buttonStyle(Quiet()).padding(.top, 6).accessibilityIdentifier("search-lights")
            LightGrid { app.open(app.page(for: $0)) }
            if app.guide.isGeneral { GeneralNote().colorInvert().padding(.top, 20) }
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
                Text(c.word).type(18, 700).padding(.top, 26).padding(.bottom, 8).accessibilityAddTraits(.isHeader)
                Color(hex: 0x33343A).frame(height: 1)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: type.isAccessibilitySize ? 2 : 3), spacing: 6) {
                    ForEach(here, id: \.self) { s in
                        Button { tap(s) } label: {
                            VStack(spacing: 10) {
                                Lamp(app.art(s), c, height: 40, maxWidth: 62).frame(height: 46)
                                Text(app.name(s)).type(14, 560).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85).frame(minHeight: 36, alignment: .top)
                            }
                            .foregroundStyle(.white).padding(.top, 16).padding(.bottom, 6).frame(maxWidth: .infinity)
                            .overlay { if chosen.contains(s) { RoundedRectangle(cornerRadius: 10).strokeBorder(.white, lineWidth: 2) } }
                            .overlay(alignment: .topTrailing) { if chosen.contains(s) { Glyph(.check, size: 15, color: Look.ink).padding(4).background(.white, in: .circle).padding(5) } }
                            .contentShape(.rect)
                        }
                        .buttonStyle(Quiet()).accessibilityIdentifier("light-" + s).accessibilityAddTraits(chosen.contains(s) ? .isSelected : [])
                    }
                }
                .padding(.top, 6)
            }
        }
    }
}

/// "Which others are on?"
struct PickLightsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let have: [String]
    @State private var chosen: [String] = []
    var body: some View {
        Screen(isDark: true) { Text("Tap every light that is on") } dash: { EmptyView() } page: {
            LightGrid(chosen: Set(chosen)) { s in if let i = chosen.firstIndex(of: s) { chosen.remove(at: i) } else { chosen.append(s) } }
        } foot: {
            Button(chosen.count < 2 ? "Show what it means" : "Show what these \(chosen.count) mean") {
                let lit = chosen.map { LitLight($0) }
                dismiss()
                if app.photo != nil, (app.paths[app.tab] ?? []).contains(where: { if case .results = $0 { true } else { false } }) { app.photo?.added = chosen.filter { s in !(app.photo?.matches.compactMap { app.photo?.sign($0) }.contains(s) ?? false) } }
                else if lit.count == 1 { app.open(app.page(for: lit[0].sign)) } else { app.open(.together(lit)) }
            }
            .buttonStyle(.onDark).disabled(chosen.isEmpty).accessibilityIdentifier("chosen-done")
        }
        .environment(\.goBack, { dismiss() })
        .onAppear { chosen = have.filter { !$0.isEmpty } }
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
        Screen { Text("Describe the light") } dash: { Color.clear.frame(height: 10) } page: {
            HStack(spacing: 10) {
                Field(hint: "What does it look like?", text: $text, id: "describe-field", caps: .never).focused($isTyping)
                Button { isTyping = false; Task { await listener.toggle() } } label: {
                    Glyph(listener.status == .listening ? .stop : .mic, size: 24, color: listener.status == .listening ? .white : Look.ink).frame(width: 54, height: 54)
                        .background(listener.status == .listening ? Look.ink : .clear, in: .rect(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Look.edge, lineWidth: 1.5) }
                }
                .buttonStyle(Quiet()).accessibilityLabel(listener.status == .listening ? "Stop listening" : "Say it").accessibilityIdentifier("mic")
            }
            .padding(.top, 20)
            switch listener.status {
            case .listening: Para("Listening. Say the color and the shape.", size: 15.5).padding(.top, 10)
            case .refused: Para("The microphone is turned off for Dashwise. You can type instead, or turn it on in Settings.", size: 15.5).padding(.top, 10)
            case .unavailable: Para("Voice isn\u{2019}t available on this phone right now. You can type instead.", size: 15.5).padding(.top, 10)
            case .idle: EmptyView()
            }
            if text.plain.isEmpty { hints } else if hits.isEmpty { nothing } else {
                Text(mine.count == 1 ? "This could be it" : mine.isEmpty ? "Not on your car\u{2019}s list" : "Which one looks right?").type(22, 700).tracking(-0.22).padding(.top, 26).padding(.bottom, 10).accessibilityAddTraits(.isHeader)
                Rule()
                ForEach(mine) { hit($0.sign) }
                if !others.isEmpty, mine.count < 2 {
                    if mine.isEmpty { Para("Your car\u{2019}s manual doesn\u{2019}t show these, so the answer is general.", size: 15.5).foregroundStyle(Look.soft).padding(.vertical, 10); Rule() } else { SectionTitle("On other cars"); Rule() }
                    ForEach(others.prefix(4)) { hit($0.sign) }
                }
                Button { app.open(.allLights) } label: { RowLabel("None of these. Show all lights") }.buttonStyle(Quiet())
            }
        }
        .onChange(of: listener.text) { _, t in if !t.isEmpty { text = t } }
        .onAppear { if startsListening { Task { await listener.start() } } else if startsTyping, !Launch.isStill { isTyping = true } }
        .onDisappear { listener.stop() }
    }
    private func hit(_ s: String) -> some View {
        Row(id: "hit-" + s) { app.open(app.page(for: s)) } label: {
            RowLabel(title: app.name(s), detail: app.library.light(s, guide: app.guide)?.light.looks ?? app.library.sign(s)?.looks) { LampTile(art: app.art(s), color: app.color(s), size: 62) }
        }
    }
    @ViewBuilder private var hints: some View {
        Text("Say what you see, like").type(16, 620).padding(.top, 26).padding(.bottom, 10)
        Rule()
        ForEach(["Yellow car with squiggly lines", "Orange horseshoe with an exclamation mark", "Red oil can", "Steering wheel with an exclamation mark", "Two cars crashing"], id: \.self) { h in Row { text = h; isTyping = false } label: { RowLabel(h, hasChevron: false) } }
    }
    @ViewBuilder private var nothing: some View {
        Text("No light matches that").type(22, 700).tracking(-0.22).padding(.top, 26).accessibilityIdentifier("no-match")
        Para("Try the color and one shape you can see, like \u{201C}red battery\u{201D}. Or look through all of them.").padding(.top, 8)
        Button("Show all lights") { app.open(.allLights) }.buttonStyle(.main).padding(.top, 18)
    }
}

/// The words on the car's screen.
struct MessagesScreen: View {
    @Environment(AppModel.self) private var app
    @State private var text = ""
    var body: some View {
        let all = app.guide.allMessages
        let found = text.plain.isEmpty ? all.indices.sorted { (all[$0].urgency, all[$0].text) < (all[$1].urgency, all[$1].text) } : MessageFinder(app.guide).find(text).map(\.index)
        Screen { Text("Messages on the screen") } dash: { CarScreenText(text: text.isEmpty ? "What does\nit say?" : text) } page: {
            if all.isEmpty {
                Text("We don\u{2019}t have your car\u{2019}s messages").headline(27).padding(.top, 24)
                Para(app.garage.car == nil ? "Messages differ from car to car. Add yours to see its own." : "Messages differ from car to car, and we haven\u{2019}t read this car\u{2019}s manual. If a light is on with the message, look that up instead.").padding(.top, 8)
                Button(app.garage.car == nil ? "Add my car" : "Look up a light") { app.garage.car == nil ? (app.cover = .addCar) : app.open(.allLights) }.buttonStyle(.main).padding(.top, 18)
            } else {
                Field(hint: "Type the words you see", text: $text, id: "message-field").padding(.top, 20).padding(.bottom, 12)
                Rule()
                ForEach(found, id: \.self) { i in
                    Row(id: "message-\(i)") { app.open(.message(i)) } label: { RowLabel("\u{201C}\(all[i].text)\u{201D}", detail: all[i].urgency.words) }
                }
                if found.isEmpty { Para("Your car\u{2019}s manual has no message like that. Check the spelling, or look up the light that is on.").padding(.vertical, 16); Button("Show all lights") { app.open(.allLights) }.buttonStyle(.main) }
            }
        }
    }
}

struct SymptomsScreen: View {
    @Environment(AppModel.self) private var app
    @State private var sense = Symptom.Sense.sound
    var body: some View {
        let all = app.guide.allSymptoms
        Screen { Text("Something is wrong") } dash: { Color.clear.frame(height: 12) } page: {
            if all.isEmpty {
                Text("What do you notice?").headline().padding(.top, 26)
                Para("Sounds and smells differ from car to car, so we only list them for cars whose manual we have read. These steps are for any car.").padding(.top, 8).padding(.bottom, 12)
                Rule()
                ForEach(app.guide.allEmergencies) { e in Row { app.open(.emergency(e.id)) } label: { RowLabel(e.name) } }
            } else {
                Text("What do you notice?").headline().padding(.top, 26).padding(.bottom, 16)
                HStack(spacing: 8) {
                    ForEach(Symptom.Sense.allCases.filter { s in all.contains { $0.sense == s } }, id: \.self) { s in
                        Button { sense = s } label: { Text(s.word).type(16.5, 640).foregroundStyle(sense == s ? .white : Look.ink).frame(maxWidth: .infinity, minHeight: 46).background(sense == s ? Look.ink : .white, in: .rect(cornerRadius: 10)).overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(sense == s ? Look.ink : Look.edge, lineWidth: 1.5) } }
                            .buttonStyle(Quiet()).accessibilityAddTraits(sense == s ? .isSelected : []).accessibilityIdentifier("sense-" + s.rawValue)
                    }
                }
                .padding(.bottom, 10)
                ForEach(all.filter { $0.sense == sense }.sorted { $0.urgency < $1.urgency }) { s in Row(id: "symptom") { app.open(.symptom(s.id)) } label: { RowLabel(s.name, detail: s.urgency.words) } }
                Para("Can\u{2019}t find it? If the car feels unsafe, stop somewhere safe and call for help.", size: 15.5).foregroundStyle(Look.soft).padding(.top, 16)
            }
        } foot: { HelpButtons() }
    }
}
extension Symptom.Sense { var word: String { switch self { case .sound: "Sound"; case .smell: "Smell"; case .feel: "Feel"; case .see: "Sight" } } }
