import Foundation

/// Finds a light from how someone describes it: "yellow car with squiggly lines".
public struct Describer: Sendable {
    public struct Hit: Sendable, Identifiable, Hashable { public let sign: String; public let score: Double; public var id: String { sign } }
    private struct Entry: Sendable { let sign: Sign; let words: [String: Double]; let phrases: [String] }
    private let entries: [Entry]
    private let rarity: [String: Double]

    static let colors: [String: LightColor] = [
        "red": .red, "rojo": .red, "roja": .red, "yellow": .yellow, "orange": .yellow, "amber": .yellow, "gold": .yellow, "amarillo": .yellow, "amarilla": .yellow, "naranja": .yellow,
        "green": .green, "verde": .green, "blue": .blue, "azul": .blue, "white": .white, "grey": .white, "gray": .white, "blanco": .white, "blanca": .white,
    ]
    static let empty: Set<String> = ["a", "an", "the", "with", "and", "of", "in", "on", "it", "is", "my", "light", "lights", "symbol", "sign", "icon", "like", "looks", "look", "shaped", "shape", "that", "this", "there", "thing", "some", "kind", "dash", "dashboard", "s", "i", "to", "at", "came", "come", "just", "un", "una", "el", "la", "los", "las", "de", "con", "y", "luz", "small", "little", "big", "two", "one"]

    public init(_ signs: [Sign]) {
        var counts: [String: Int] = [:]
        entries = signs.map { s in
            var words: [String: Double] = [:]
            func add(_ text: String, _ weight: Double) {
                for w in text.plain.split(separator: " ").map(String.init) where !Self.empty.contains(w) && Self.colors[w] == nil {
                    words[Self.stem(w)] = max(words[Self.stem(w)] ?? 0, weight)
                }
            }
            add(s.name, 1); add(s.looks ?? "", 0.7)
            for w in s.words { add(w, 1) }
            for w in words.keys { counts[w, default: 0] += 1 }
            return Entry(sign: s, words: words, phrases: ([s.name] + s.words).map(\.plain))
        }
        let n = Double(signs.count)
        rarity = counts.mapValues { log(1 + n / Double($0)) }
    }

    static func stem(_ w: String) -> String {
        for end in ["ing", "es", "ed", "s"] where w.count > end.count + 3 && w.hasSuffix(end) { return String(w.dropLast(end.count)) }
        return w
    }

    /// One letter wrong, missing, extra or swapped.
    static func nearly(_ a: String, _ b: String) -> Bool {
        let x = Array(a), y = Array(b)
        guard x.count >= 5, abs(x.count - y.count) <= 1, x.first == y.first else { return false }
        var i = 0
        while i < min(x.count, y.count), x[i] == y[i] { i += 1 }
        if x.count == y.count {
            if i == x.count { return true }
            if Array(x[(i + 1)...]) == Array(y[(i + 1)...]) { return true }
            return i + 1 < x.count && x[i] == y[i + 1] && x[i + 1] == y[i] && Array(x[(i + 2)...]) == Array(y[(i + 2)...])
        }
        return x.count > y.count ? Array(x[(i + 1)...]) == Array(y[i...]) : Array(y[(i + 1)...]) == Array(x[i...])
    }

    public func find(_ text: String, limit: Int = 12) -> [Hit] {
        let all = text.plain.split(separator: " ").map(String.init)
        guard !all.isEmpty else { return [] }
        let color = all.compactMap { Self.colors[$0] }.first
        let words = all.filter { !Self.empty.contains($0) && Self.colors[$0] == nil }.map(Self.stem)
        let whole = all.joined(separator: " ")
        var hits: [Hit] = []
        for e in entries {
            var score = 0.0
            for w in words {
                if let weight = e.words[w] { score += weight * (rarity[w] ?? 1); continue }
                if let near = e.words.keys.filter({ Self.nearly(w, $0) || ($0.count > 4 && w.count > 3 && $0.hasPrefix(w)) }).max(by: { (rarity[$0] ?? 0) < (rarity[$1] ?? 0) }) {
                    score += 0.7 * (e.words[near] ?? 0) * (rarity[near] ?? 1)
                }
            }
            if whole.count > 3, e.phrases.contains(where: { $0 == whole || (" " + whole + " ").contains(" " + $0 + " ") && $0.contains(" ") }) { score += 3 }
            if let color {
                let fits = e.sign.color == color ? 1.0 : (e.sign.otherColors ?? []).contains(color) ? 0.75 : 0
                if words.isEmpty { score = fits } else if score > 0 { score *= fits == 0 ? 0.55 : 1 + 0.25 * fits }
            }
            if score > 0.05 { hits.append(Hit(sign: e.sign.id, score: score)) }
        }
        let order = Dictionary(entries.map { ($0.sign.id, $0.sign.order) }, uniquingKeysWith: { a, _ in a })
        hits.sort { ($0.score, -(order[$0.sign] ?? 0)) > ($1.score, -(order[$1.sign] ?? 0)) }
        guard let best = hits.first?.score else { return [] }
        // A lone color lists every light of that color. Otherwise weak matches only confuse.
        return Array(hits.filter { words.isEmpty || $0.score > best * 0.3 }.prefix(words.isEmpty ? 40 : limit))
    }
}

/// Matches words read from the car's screen, or typed by the driver, with the messages in the manual.
public struct MessageFinder: Sendable {
    private let messages: [(index: Int, words: Set<String>, plain: String)]
    public init(_ guide: Guide) {
        messages = guide.allMessages.enumerated().map { i, m in (i, Set(m.text.plain.split(separator: " ").map(String.init)), m.text.plain) }
    }
    public func find(_ text: String) -> [(index: Int, score: Double)] {
        let q = text.plain, words = q.split(separator: " ").map(String.init)
        guard !words.isEmpty else { return [] }
        return messages.compactMap { m in
            if m.plain == q { return (m.index, 2) }
            var hit = 0.0
            for w in Set(words) {
                if m.words.contains(w) { hit += 1 }
                else if m.words.contains(where: { Describer.nearly(w, $0) || (w.count > 2 && $0.hasPrefix(w)) }) { hit += 0.7 }
            }
            let score = hit / Double(Set(words).count) * 0.6 + hit / Double(max(m.words.count, 1)) * 0.4
            return score > 0.42 ? (m.index, min(score, 1)) : nil
        }.sorted { ($0.score, -$0.index) > ($1.score, -$1.index) }
    }
    /// Messages that stand in a photo of the dash. Strict, because a photo holds many other words.
    public func read(_ lines: [String]) -> [Int] {
        let seen = Set(lines.joined(separator: " ").plain.split(separator: " ").map(String.init))
        return messages.compactMap { m -> (Int, Double)? in
            let hit = m.words.filter { w in seen.contains(w) || seen.contains { Describer.nearly($0, w) } }.count
            let share = Double(hit) / Double(max(m.words.count, 1))
            return hit >= 2 && share >= 0.75 ? (m.index, share * Double(m.words.count)) : nil
        }.sorted { $0.1 > $1.1 }.prefix(2).map(\.0)
    }
}
