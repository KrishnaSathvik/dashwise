import Foundation
import Testing
@testable import DashwiseKit

private let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Dashwise/Resources/Content")
private let library = try! Library(folder: folder)
private var altima: Guide { library.guide("nissan-altima-2019") }

@Suite struct ContentTests {
    @Test func everyLightHasADrawingAndASource() {
        for g in library.guides + [library.general] {
            for l in g.lights {
                #expect(library.art[library.artName(l.sign, guide: g)] != nil, "\(g.id) \(l.sign)")
                #expect(library.sign(l.sign) != nil, "\(g.id) \(l.sign)")
                #expect(!l.states.isEmpty)
                for s in l.states where !g.isGeneral {
                    #expect(!(s.pages ?? []).isEmpty || s.url != nil, "\(g.id) \(l.sign) \(s.title)")
                    if s.urgency == .stop || s.urgency == .soon { #expect(!(s.steps ?? []).isEmpty, "\(g.id) \(l.sign) \(s.title)") }
                }
            }
            #expect(!g.allEmergencies.isEmpty && !g.allSystems.isEmpty && !g.startupLights.isEmpty, "\(g.id)")
        }
        for l in library.links { for s in l.signs { #expect(library.sign(s) != nil, "\(l.id) \(s)") } }
    }
    /// With a car's own manual, two lights never look the same, so a tap on a light can't open the answer of another one.
    /// Tesla's two gray H lights are the exception: both only say that the car is holding still.
    @Test func noTwoLightsLookTheSame() {
        for g in library.guides where !g.isGeneral {
            var seen: [String: String] = [:]
            for l in g.lights where l.states.contains(where: { $0.urgency != .info }) {
                let look = "\(l.color) \(library.art[library.artName(l.sign, guide: g)]!.steps)"
                #expect(seen[look] == nil, "\(g.id): \(l.sign) looks like \(seen[look] ?? "")")
                seen[look] = l.sign
            }
        }
    }
    @Test func noJargonOrDashes() {
        for g in library.guides + [library.general] {
            var all: [String] = []
            for l in g.lights {
                all += [l.name, l.looks ?? "", l.startupText ?? ""]
                for s in l.states { all += [s.label, s.title, s.meaning, s.note ?? ""]; all += s.steps ?? [] }
            }
            for m in g.allMessages { all += [m.title, m.meaning, m.note ?? ""]; all += m.steps ?? [] }
            for s in g.allSystems { all += [s.name, s.what, s.how ?? "", s.normal ?? "", s.off ?? "", s.limits ?? ""] }
            for s in g.allSymptoms { all += [s.name, s.title, s.meaning]; all += s.steps ?? [] }
            for e in g.allEmergencies { all += [e.name, e.warn ?? ""]; all += e.steps }
            for t in all {
                for bad in ["\u{2014}", "\u{2013}", ";", "malfunction", "illuminat", "VDC", "VSA", "TPMS", "alternator", "safe to drive", "MIL "] { #expect(!t.contains(bad), "\(g.id): \(t)") }
                // A shop's word only with its meaning beside it.
                #expect(!t.contains("catalytic") || t.contains("cleans the exhaust"), "\(g.id): \(t)")
                for odd in ["Swap the tires", "Belt on the engine", "turns a minute", "wheel nut", "Engine pause ", "crash help", "teering help", "big battery"] { #expect(!t.contains(odd), "\(g.id): \(t)") }
            }
        }
    }
    /// Every title says what to do, and never something else than "Can I keep driving?" or the steps under it.
    @Test func titlesSayWhatToDo() {
        func check(_ a: some Advised, _ drive: Drive?, _ place: String) {
            let t = a.action, steps = a.steps ?? [], stopsFirst = ["Stop and ", "Pull over and ", "Park and "].contains { t.hasPrefix($0) }
            #expect(t.count <= 34 && !t.isEmpty && !t.hasSuffix("."), "\(place): \(t)")
            for vague in ["take care", "just so you know", "not sure"] { #expect(!t.lowercased().contains(vague), "\(place): \(t)") }
            if a.act == nil {
                #expect(a.urgency != .care && a.urgency != .unsure, "\(place) has no title of its own")
                #expect(a.urgency != .info || steps.isEmpty, "\(place) says there is nothing to do, but has steps")
            }
            switch drive {
            case .stopFirst: #expect(stopsFirst, "\(place): \(t), but the driver should stop first")
            case let d? where d.goesOn || d == .toShop: #expect(!stopsFirst && !t.hasPrefix("Stop now"), "\(place): \(t), but the driver may go on")
            case .stepsFirst: #expect(!stopsFirst && !steps.isEmpty && t != "Nothing you need to do", "\(place): \(t)")
            case .no: #expect(["Stop now", "Slow down and stop", "Get away now"].contains(t), "\(place): \(t)")
            default: break
            }
            #expect(a.urgency == .stop || t != "Stop now", "\(place)")
        }
        for g in library.guides + [library.general] {
            for l in g.lights { for s in l.states { check(s, Drive.advice(s.urgency, steps: s.steps ?? []), "\(g.id) \(l.sign) \(s.label)") } }
            for m in g.allMessages { check(m, m.urgency == .stop ? .no : m.drive, "\(g.id) \(m.text)") }
            for s in g.allSymptoms { check(s, s.urgency == .stop ? .no : s.drive, "\(g.id) \(s.name)") }
        }
        for l in library.links {
            let drive = Drive.advice(l.urgency, steps: l.steps), stopsFirst = l.action.hasPrefix("Stop and ")
            #expect((drive == .stopFirst) == stopsFirst, "\(l.id): \(l.action)")
            #expect((drive == .no) == (l.action == "Stop now"), "\(l.id): \(l.action)")
        }
        #expect(altima.light("tire")?.states[0].action == "Pull over and check your tires")
        #expect(library.action(of: LitLight("oil"), guide: altima) == "Stop now")
    }
    /// The step that helps someone tell flashing from steady is for exactly these, and both answers must exist.
    @Test func onlySomeLightsNeedTheFlashingStep() {
        var found: [String] = []
        for g in library.guides + [library.general] {
            for l in g.lights where library.whenFlashing(l.sign, guide: g) == .stop {
                found.append("\(g.id) \(l.sign)")
                #expect(l.states.contains { $0.when == .flashing && $0.urgency == .stop } && l.states.contains { ($0.when == .steady || $0.when == .any) && $0.urgency > .stop })
            }
        }
        #expect(found.sorted() == ["general engine", "honda-civic-2024 engine", "honda-cr-v-2024 engine", "nissan-altima-2019 engine"])
    }
    @Test func picksTheRightManual() {
        #expect(library.guide(make: "NISSAN", model: "Altima", year: 2019)?.id == "nissan-altima-2019")
        #expect(library.guide(make: "Nissan", model: "Altima", year: 2020) == nil)
        #expect(library.guide(make: "HONDA", model: "CR-V", year: 2024)?.id == "honda-cr-v-2024")
        #expect(library.guide(make: "Honda", model: "Civic", year: 2024)?.id == "honda-civic-2024")
        #expect(library.guide(make: "Tesla", model: "Model Y", year: 2022)?.id == "tesla-model-y-2020")
        #expect(library.guide(make: "Toyota", model: "RAV4 Hybrid", year: 2024) == nil)
        #expect(library.guide("nothing").isGeneral)
    }
    @Test func drawingsRead() {
        let steps = SignArt.steps("M1 2L3 -4C1 1 2 2 3 3Q4 4 5 5.5ZM0 0L1 1Z")
        let right: [SignArt.Step] = [.move(1, 2), .line(3, -4), .cubic(1, 1, 2, 2, 3, 3), .quad(4, 4, 5, 5.5), .close, .move(0, 0), .line(1, 1), .close]
        #expect(steps == right)
        #expect(library.art["oil"]!.steps.count > 10)
    }
}

@Suite struct FindingTests {
    let describer = Describer(library.signs)
    @Test(arguments: [
        ("yellow car with squiggly lines", "slip"), ("orange horseshoe with an exclamation mark", "tire"), ("red oil container", "oil"), ("two cars crashing into each other", "emergencyBrake"),
        ("steering wheel with an exclamation mark", "steering"), ("red thermometer floating above water", "temp"), ("green foot pressing a pedal", "brakePedal"), ("blue headlight symbol", "high"), ("orange engine-shaped light", "engine"),
        ("genie lamp", "oil"), ("aladdin lamp", "oil"), ("exclamacion llanta", "tire"), ("check engin", "engine"), ("batery", "charge"), ("abs", "abs"), ("guy with seatbelt", "belt"),
    ]) func describe(_ text: String, _ sign: String) {
        let hits = describer.find(text).prefix(3).map(\.sign)
        #expect(hits.contains(sign), "\(text): \(hits)")
    }
    @Test func colorsAloneAndNonsense() {
        #expect(describer.find("blue").contains { $0.sign == "high" })
        #expect(describer.find("qqqzzzx").isEmpty)
        #expect(describer.find("").isEmpty)
    }
    @Test func messages() {
        let f = MessageFinder(altima)
        let i = f.find("low oil pressure").first
        #expect(i.map { altima.allMessages[$0.index].text.contains("Low Oil Pressure") } == true)
        #expect(f.find("banana split").isEmpty)
        #expect(f.read(["6:48", "Low Oil Pressure:", "See Owner's", "Manual", "31\u{00B0}F"]).first.map { altima.allMessages[$0].text.contains("Low Oil Pressure") } == true)
        #expect(f.read(["70 mph", "FM 98.7"]).isEmpty)
    }
    @Test(arguments: [
        ("What tire pressure does it need?", "Tire pressure"), ("what gas should I use", "Fuel"), ("how do I jump start it", "Dead battery"), ("where is the fuse box", "Fuse box"), ("how often should I change the oil", "Engine oil and filter"),
        ("how do I turn on the hazard lights", "Hazard lights"), ("my key is dead", "Key battery is dead"), ("what oil does it take", "Engine oil"),
        ("how do I reset the tire light?", "tire"), ("why is the check engine light on", "engine needs checking"),
    ]) func ask(_ q: String, _ title: String) {
        let found = Asker(altima, signs: library.signs).ask(q).map(\.title)
        #expect(found.prefix(3).contains { $0.localizedCaseInsensitiveContains(title) }, "\(q): \(found)")
    }
    @Test func askNonsense() {
        let a = Asker(altima, signs: library.signs)
        #expect(a.ask("who won the world cup").isEmpty, "\(a.ask("who won the world cup").map(\.title))")
        #expect(a.ask("").isEmpty)
    }
}

@Suite struct ThinkingTests {
    @Test func threeLightsOneCause() {
        let t = library.together([LitLight("slip"), LitLight("abs"), LitLight("slipOff")], guide: altima)
        #expect(t.link?.id == "abs-slip" && t.urgency == .soon && t.link?.isGuess == true)
        let worse = library.together([LitLight("abs"), LitLight("brake"), LitLight("slip")], guide: altima)
        #expect(worse.urgency == .stop)
        let none = library.together([LitLight("belt"), LitLight("high")], guide: altima)
        #expect(none.link == nil && none.lights.first?.sign == "belt")
    }
    @Test func stayingOnAndFlashing() {
        // A solid check engine light isn't told to stop, but what flashing means is never left out.
        #expect(library.urgency(of: LitLight("engine"), guide: altima) == .soon && library.whenFlashing("engine", guide: altima) == .stop)
        #expect(library.urgency(of: LitLight("tire"), guide: altima) == .care && library.whenFlashing("tire", guide: altima) == nil)
        #expect(library.urgency(of: LitLight("oil"), guide: altima) == .stop && library.urgency(of: LitLight("brake"), guide: altima) == .stop)
        for g in library.guides + [library.general] { for l in g.lights {
            let u = library.urgency(of: LitLight(l.sign), guide: g), f = library.whenFlashing(l.sign, guide: g)
            #expect(l.worst != .stop || u == .stop || f == .stop || l.states.contains { $0.urgency == .stop && ($0.when == .startup || !($0.with ?? []).isEmpty) }, "\(g.id) \(l.sign)")
        } }
    }
    @Test func recallParts() throws {
        #expect(try Recall.list(from: Data(#"{"results":[{"NHTSACampaignNumber":"19V654000","Component":"BACK OVER PREVENTION: SENSING SYSTEM: CAMERA"},{"NHTSACampaignNumber":"25V437000","Component":"ENGINE AND ENGINE COOLING:ENGINE:HARD PARTS INTERNAL/MECHANICAL"},{"NHTSACampaignNumber":"20V1","Component":"SOMETHING NEW:PART"}]}"#.utf8)).map(\.part).sorted() == ["Backup camera", "Engine", "Something new"])
    }
    @Test func neverCalmer() {
        // Whatever is lit together, the answer is at least as urgent as the worst light.
        let signs = altima.lights.map(\.sign)
        for a in signs { for b in signs where a < b {
            let t = library.together([LitLight(a), LitLight(b)], guide: altima)
            for one in [a, b] { let u = library.urgency(of: LitLight(one), guide: altima, together: [a, b]); #expect(t.urgency <= u) }
        } }
    }
    @Test func interview() {
        let lit = [LitLight("abs", state: 0)]
        let q = library.interview.questions(for: lit)
        #expect(q.contains { $0.id == "pedal" } && !q.contains { $0.id == "acts" } && q.count <= library.interview.most)
        let calm = library.interview.outcome(["pedal": "normal", "when": "driving"], lit: lit, start: .soon, guide: altima)
        #expect(calm.urgency == .soon && calm.tells.count == 2 && calm.reasons.isEmpty)
        let bad = library.interview.outcome(["pedal": "soft"], lit: lit, start: .soon, guide: altima)
        #expect(bad.urgency == .stop && bad.reasons.count == 1)
    }
    /// Every sound, smell and message answers "Can I keep driving?", unless it says to stop now, needs nothing, or the car isn't driving.
    @Test func drivingOnWithASoundOrAMessage() {
        for g in library.guides {
            let list = g.allSymptoms.map { ($0.name, $0.urgency, $0.action, $0.steps, $0.drive) } + g.allMessages.map { ($0.text, $0.urgency, $0.action, $0.steps, $0.drive) }
            for (name, urgency, action, steps, drive) in list {
                let words = (steps ?? []).joined(separator: " ").lowercased()
                if urgency == .stop || action == "Nothing you need to do" { #expect(drive == nil, "\(g.id) \(name)"); continue }
                #expect(drive != .no, "\(g.id) \(name)")
                if drive?.goesOn == true { for bad in ["pull over", "stop somewhere", "stop safely", "park somewhere", "don\u{2019}t drive", "right away", "immediately"] { #expect(!words.contains(bad), "\(g.id) \(name): \(words)") } }
                if words.contains("pull over") || words.contains("stop somewhere") || words.contains("park somewhere") { #expect(drive == .stopFirst, "\(g.id) \(name)") }
            }
            #expect(g.allSymptoms.allSatisfy { $0.drive != nil || $0.urgency == .stop || $0.action == "Nothing you need to do" || $0.id == "slow-crank" }, "\(g.id)")
        }
        #expect(altima.allSymptoms.first { $0.id == "brake-screech" }?.drive == .unsaid)
        #expect(altima.allSymptoms.first { $0.id == "exhaust-smell" }?.drive == .airedOut)
    }
    /// "Get it checked" always comes with a way to find someone, and "Fill up soon" doesn't.
    @Test func shopsWhereTheyHelp() {
        for g in library.guides + [library.general] {
            for l in g.lights { for s in l.states where s.urgency == .soon { #expect(s.needsShop, "\(g.id) \(l.sign): \(s.action)") } }
        }
        #expect(altima.light("fuel") == nil || altima.light("fuel")!.states[0].needsShop == false)
        #expect(library.general.light("fuel")!.states[0].needsShop == false)
        #expect(library.general.light("engine")!.states.first { $0.urgency == .soon }!.needsShop)
    }
    /// The engine is only asked for where the manual has other facts for it, and a VIN can answer it.
    @Test func engineOnlyWhereItMatters() {
        #expect(library.guides.filter(\.engineMatters).map(\.id) == ["nissan-altima-2019"])
        #expect(altima.version(engine: "2.5 liter, 4 cylinders", drive: "All-wheel drive") == "2.5 engine, all-wheel drive")
        #expect(altima.version(engine: "2.0 liter, 4 cylinders", drive: "Front-wheel drive") == "2.0 turbo engine")
        #expect(altima.version(engine: nil, drive: nil) == nil)
        #expect(!altima.service(version: "2.5 engine, front-wheel drive").contains { $0.name.hasPrefix("All-wheel") })
        #expect(altima.service(version: nil).contains { $0.shortName == "Rotate the tires" })
    }
    /// Where a manual says "immediately", the answer says "right away", also with several lights on.
    @Test func asUrgentAsTheManual() {
        let rav4 = library.guide("toyota-rav4-2024"), crv = library.guide("honda-cr-v-2024")
        for g in [rav4, crv, library.general] {
            #expect(library.action(of: LitLight("abs"), guide: g) == "Get it checked right away" && library.action(of: LitLight("engine"), guide: g) == "Get it checked right away")
            #expect(library.together([LitLight("abs"), LitLight("slip")], guide: g).link?.action == "Get it checked right away")
        }
        #expect(library.together([LitLight("abs"), LitLight("slip")], guide: altima).link?.action == "Get it checked soon")
        #expect(Drive.advice(.soon, steps: ["Have it checked right away"]) == .toShop)
    }
    /// "Can I keep driving?" never says yes where the advice says to stop.
    @Test func driving() {
        for g in library.guides + [library.general] { for l in g.lights { for s in l.states {
            let d = Drive.advice(s.urgency, steps: s.steps ?? []), words = (s.steps ?? []).joined(separator: " ").lowercased()
            #expect((d == .no) == (s.urgency == .stop))
            if d?.goesOn == true { for bad in ["pull over", "stop somewhere", "don\u{2019}t drive", "right away", "immediately"] { #expect(!words.contains(bad), "\(g.id) \(l.sign): \(words)") } }
        } } }
        let engine = altima.light("engine")!
        #expect(engine.states.contains { $0.when == .steady && Drive.advice($0.urgency, steps: $0.steps ?? []) == .forNow })
        #expect(library.whenFlashing("engine", guide: altima) == .stop)
    }
    @Test func service() {
        let items = altima.service(version: "2.5 engine, all-wheel drive")
        #expect(items.contains { $0.id == "engine-oil" } && !items.contains { $0.id == "engine-oil-turbo" })
        #expect(altima.service(version: "2.0 turbo engine").contains { $0.id == "engine-oil-turbo" })
        let car = UUID(), now = Date(timeIntervalSince1970: 1_800_000_000)
        let done = [ServiceDone(car: car, item: "engine-oil", name: "Oil", date: now - 400 * 86_400, miles: 40_000)]
        let due = ServiceDue.list(items, done: done, miles: 46_500)
        #expect(due.first { $0.item.id == "engine-oil" }?.nextMiles == 50_000)
        #expect(due.first { $0.item.id == "tire-rotation" }?.nextMiles == 50_000)
        #expect(ServiceDue.list(items, done: [], miles: nil).allSatisfy { $0.nextMiles == nil && $0.nextDate == nil })
        #expect(altima.hoodSpots(version: "2.0 turbo engine").count == 8 && altima.hoodSpots(version: nil).count == 8)
    }
    @Test func report() {
        var g = Garage()
        let car = Car(make: "Nissan", model: "Altima", year: 2019, version: "2.5 engine, all-wheel drive", miles: 46_210, guide: "nissan-altima-2019")
        g.cars = [car]
        #expect(car.shortName == "2019 Altima AWD")
        g.incidents = [Incident(car: car.id, date: .init(timeIntervalSince1970: 0), lights: [LitLight("abs", state: 0)], answers: ["pedal": "normal"], urgency: .soon, note: "Noisy", photo: "a.jpg"), Incident(car: car.id, lights: [LitLight("abs")], urgency: .soon)]
        let t = Report(car: car, incidents: g.incidents, garage: g, library: library).text(date: { _ in "Jan 1" }, distance: { "\($0) miles" })
        #expect(t.contains("Anti-lock brakes (Anti-lock Braking System") && t.contains("The brake pedal feels normal.") && t.contains("written down 2 times"))
        #expect(Report(car: nil, incidents: [Incident(car: nil, lights: [LitLight("oil")], urgency: .stop)], garage: g, library: library).items.first?.lights.count == 1)
        #expect(g.remove(car.id) == ["a.jpg"] && g.incidents.isEmpty && g.car == nil)
    }
    @Test func photoMatches() {
        let box = Box(x: 0, y: 0, width: 0.1, height: 0.1)
        let r = PhotoReading(lights: [
            FoundLight(id: 0, box: box, color: .yellow, guesses: [Guess(art: "brake", score: 0.9)], certainty: .clear),
            FoundLight(id: 1, box: box, color: .red, guesses: [Guess(art: "brake", score: 0.9), Guess(art: "park", score: 0.1)], certainty: .clear),
            FoundLight(id: 2, box: box, color: .yellow, guesses: [Guess(art: "slip", score: 0.5), Guess(art: "slipOff", score: 0.4)], certainty: .unsure)], problem: nil)
        let m = library.matches(r, guide: altima)
        #expect(m[0].signs.first == "parkFault")
        #expect(m[1].signs.first == "brake")
        #expect(m[2].signs == ["slip", "slipOff"])
        #expect(!m[2].isClear)
    }
}
