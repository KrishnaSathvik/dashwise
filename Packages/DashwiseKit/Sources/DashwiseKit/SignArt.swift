import Foundation

/// One drawing of a light: a single filled outline.
public struct SignArt: Sendable, Hashable {
    public enum Step: Sendable, Hashable {
        case move(Double, Double), line(Double, Double), quad(Double, Double, Double, Double)
        case cubic(Double, Double, Double, Double, Double, Double), close
    }
    public let width: Double
    public let height: Double
    public let steps: [Step]
    /// Made of fine lines that need more weight when the drawing is small.
    public let isThin: Bool

    /// Reads the small part of the SVG path language that our drawings use: M L Q C Z with absolute numbers.
    public static func steps(_ d: String) -> [Step] {
        var out: [Step] = [], numbers: [Double] = [], command: Character = "M", token = ""
        func flushNumber() { if let n = Double(token) { numbers.append(n) }; token = "" }
        func need(_ c: Character) -> Int { switch c { case "M", "L": 2; case "Q": 4; case "C": 6; default: 0 } }
        func emit() {
            let n = need(command)
            guard n > 0 else { return }
            while numbers.count >= n {
                let v = Array(numbers.prefix(n)); numbers.removeFirst(n)
                switch command {
                case "M": out.append(.move(v[0], v[1])); command = "L"
                case "L": out.append(.line(v[0], v[1]))
                case "Q": out.append(.quad(v[0], v[1], v[2], v[3]))
                default: out.append(.cubic(v[0], v[1], v[2], v[3], v[4], v[5]))
                }
            }
        }
        for c in d {
            switch c {
            case "M", "L", "Q", "C", "Z":
                flushNumber(); emit(); numbers = []
                if c == "Z" { out.append(.close); command = "M" } else { command = c }
            case " ", ",": flushNumber()
            case "-": flushNumber(); token = "-"
            default: token.append(c)
            }
        }
        flushNumber(); emit()
        return out
    }

    public static func all(from data: Data) throws -> [String: SignArt] {
        struct Raw: Decodable { let w: Double?; let h: Double?; let d: String?; let same: String? }
        let raw = try JSONDecoder().decode([String: Raw].self, from: data)
        var out: [String: SignArt] = [:]
        for (k, v) in raw { if let d = v.d, let w = v.w, let h = v.h { out[k] = SignArt(width: w, height: h, steps: steps(d), isThin: k == "engine") } }
        for (k, v) in raw { if let s = v.same, let art = out[s] { out[k] = art } }
        return out
    }
    /// Which drawing a sign really uses, for signs that share one.
    public static func shared(from data: Data) throws -> [String: String] {
        struct Raw: Decodable { let same: String? }
        return try JSONDecoder().decode([String: Raw].self, from: data).compactMapValues(\.same)
    }
}
