import Foundation

/// Answers typed questions with passages from the car's own facts. It only finds, it never writes an answer of its own.
public struct Asker: Sendable {
    public enum Place: Hashable, Sendable {
        case light(String, Int), message(Int), button(String), system(String), spec(String), emergency(String), service(String), hood(String), symptom(String), gauge(String)
    }
    public struct Found: Sendable, Identifiable {
        public let place: Place
        public let title: String
        public let text: String
        public let source: Source
        public let score: Double
        public var id: Place { place }
    }
    private struct Passage: Sendable { let place: Place; let title: String; let text: String; let source: Source; let words: [String: Double] }
    private let passages: [Passage]
    private let rarity: [String: Double]

    static let same: [String: [String]] = [
        "gas": ["fuel"], "petrol": ["fuel", "gas"], "gasoline": ["fuel", "gas"], "tyre": ["tire"], "psi": ["pressure", "tire"], "pressure": ["tire"], "wheel": ["tire"], "flat": ["tire", "dead"], "puncture": ["flat", "tire"],
        "jump": ["dead", "battery"], "start": ["starter"], "key": ["fob"], "fob": ["key"], "hot": ["temperature", "overheat"], "overheating": ["hot", "temperature"], "overheat": ["hot"], "tpms": ["tire", "pressure"], "abs": ["anti", "lock"], "cel": ["check", "engine"],
        "trunk": ["door"], "foggy": ["defroster", "fog"], "defog": ["defroster"], "defrost": ["defroster"], "snow": ["slippery", "stuck"], "ice": ["slippery"], "charge": ["charging", "battery"], "towed": ["tow"], "towing": ["tow", "trailer"], "windshield": ["washer", "wipers"], "wiper": ["wipers"], "octane": ["fuel"], "premium": ["fuel"], "regular": ["fuel"], "noise": ["sound", "squeal"], "locked": ["key", "unlock"], "seatbelt": ["seat", "belt"], "cap": ["fuel"], "clock": ["time"],
    ]
    static let empty: Set<String> = Set(["a", "an", "the", "is", "are", "was", "do", "does", "did", "i", "my", "me", "we", "it", "its", "of", "to", "in", "on", "at", "for", "and", "or", "if", "be", "can", "should", "would", "could", "how", "what", "when", "where", "why", "which", "who", "much", "many", "often", "car", "cars", "this", "that", "there", "with", "need", "use", "get", "have", "has", "mean", "means", "you", "your", "please", "tell", "about", "kind", "type", "take", "put", "go", "drive", "driving", "keep", "s", "t", "light", "will", "am", "from", "nissan", "honda", "toyota", "tesla", "altima", "civic", "rav4", "cr", "v", "model"])

    public init(_ guide: Guide, signs: [Sign]) {
        var list: [Passage] = []
        func add(_ place: Place, _ title: String, _ text: String, _ source: Source, _ extra: String = "") {
            var words: [String: Double] = [:]
            func put(_ s: String, _ weight: Double) {
                for w in s.plain.split(separator: " ").map(String.init) where !Self.empty.contains(w) { let k = Describer.stem(w); words[k] = max(words[k] ?? 0, weight) }
            }
            put(text, 0.5); put(extra, 0.9); put(title, 1.4)
            list.append(Passage(place: place, title: title, text: text, source: source, words: words))
        }
        let byID = Dictionary(signs.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for l in guide.lights { for (i, s) in l.states.enumerated() { add(.light(l.sign, i), s.title, [s.meaning, s.note].compactMap { $0 }.joined(separator: " "), s.source, l.name + " " + s.label + " " + (byID[l.sign]?.words.prefix(12).joined(separator: " ") ?? "")) } }
        for (i, m) in guide.allMessages.enumerated() { add(.message(i), m.title, m.meaning, m.source, m.text) }
        for b in guide.allButtons { add(.button(b.id), b.name, [b.what, b.how].compactMap { $0 }.joined(separator: " "), b.source, [b.label, b.where].compactMap { $0 }.joined(separator: " ")) }
        for s in guide.allSystems { add(.system(s.id), s.name, [s.what, s.how].compactMap { $0 }.joined(separator: " "), s.source, [s.off, s.limits].compactMap { $0 }.joined(separator: " ")) }
        for s in guide.allSpecs { add(.spec(s.id), s.name, [s.value, s.note].compactMap { $0 }.joined(separator: ". "), s.source, s.id.replacingOccurrences(of: "-", with: " ")) }
        for e in guide.allEmergencies { add(.emergency(e.id), e.name, e.steps.prefix(2).joined(separator: " "), e.source, e.id.replacingOccurrences(of: "-", with: " ") + " " + e.steps.joined(separator: " ")) }
        for s in guide.allService where !s.id.hasSuffix("-turbo") {
            var when: [String] = []
            if let m = s.everyMiles { when.append("\(m.formatted(.number.locale(Locale(identifier: "en_US")))) miles") }
            if let m = s.everyMonths { when.append("\(m) months") }
            add(.service(s.id), s.shortName, when.isEmpty ? (s.hard ?? "") : "Every " + when.joined(separator: " or ") + ", whichever comes first.", s.source, "often change service interval")
        }
        var seen: Set<String> = []
        for h in guide.hoodSpots(version: nil) where seen.insert(h.id).inserted { add(.hood(h.id), h.name, [h.what, h.check].compactMap { $0 }.joined(separator: " "), h.source, "where under hood") }
        for s in guide.allSymptoms { add(.symptom(s.id), s.name, s.meaning, s.source, s.title) }
        for g in guide.allGauges { add(.gauge(g.id), g.name, g.what, g.source, (g.rows ?? []).map { $0.label + " " + $0.text }.joined(separator: " ")) }
        passages = list
        var counts: [String: Int] = [:]
        for p in list { for w in p.words.keys { counts[w, default: 0] += 1 } }
        let n = Double(list.count)
        rarity = counts.mapValues { log(1 + n / Double($0)) }
    }

    public func ask(_ question: String, limit: Int = 4) -> [Found] {
        let raw = question.plain.split(separator: " ").map(String.init)
        let words = raw.filter { !Self.empty.contains($0) }
        guard !words.isEmpty else { return [] }
        var wanted: [(word: String, weight: Double)] = words.map { (Describer.stem($0), 1) }
        for w in words { for s in Self.same[w] ?? [] { wanted.append((Describer.stem(s), 0.45)) } }
        let wantsNumber = raw.contains("much") || raw.contains("many") || raw.contains("pressure") || raw.contains("which") || raw.contains("kind") || raw.contains("type")
        let isAboutLight = raw.contains { ["light", "lights", "lamp", "warning", "symbol"].contains($0) } && !raw.contains { ["bulb", "replace", "turn"].contains($0) }
        let wantsPlace = raw.contains("where"), wantsTime = raw.contains("often") || raw.contains("when")
        var found: [Found] = []
        for p in passages {
            var score = 0.0, direct = 0
            for (w, weight) in wanted {
                if let have = p.words[w] { score += have * weight * (rarity[w] ?? 1); if weight == 1 { direct += 1 } }
                else if weight == 1, let near = p.words.keys.first(where: { Describer.nearly(w, $0) }) { score += 0.7 * (p.words[near] ?? 0) * (rarity[near] ?? 1); direct += 1 }
            }
            guard direct > 0 || score > 2.2 else { continue }
            score *= 0.45 + 0.55 * min(1, Double(direct) / Double(words.count))
            switch p.place {
            case .light: if isAboutLight { score *= 2.2 }
            case .spec: if wantsNumber { score *= 1.6 }
            case .hood: if wantsPlace { score *= 1.6 }
            case .button: if wantsPlace || raw.contains("button") || raw.contains("turn") { score *= 1.25 }
            case .service: if wantsTime { score *= 1.6 }
            case .emergency: if !wantsNumber { score *= 1.15 }
            default: break
            }
            found.append(Found(place: p.place, title: p.title, text: p.text, source: p.source, score: score))
        }
        found.sort { $0.score > $1.score }
        guard let best = found.first?.score, best > 2 else { return [] }
        var titles: Set<String> = []
        return Array(found.filter { $0.score > best * 0.5 && titles.insert($0.title).inserted }.prefix(limit))
    }
}
