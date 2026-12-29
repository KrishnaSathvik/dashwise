import Foundation

/// A fault code such as "P0420", as the car itself reports it.
public struct FaultCode: Hashable, Sendable, Codable, Identifiable {
    public let code: String
    public var id: String { code }

    /// The two bytes a car sends for each code. Two zeros mean "no code".
    public init?(_ first: UInt8, _ second: UInt8) {
        guard first != 0 || second != 0 else { return nil }
        let letter = ["P", "C", "B", "U"][Int(first >> 6)]
        let digits = [Int(first >> 4) & 3, Int(first) & 15, Int(second >> 4), Int(second) & 15]
        code = letter + digits.map { String($0, radix: 16, uppercase: true) }.joined()
    }

    /// A code someone typed or that is stored in a file.
    public init?(_ text: String) {
        let c = Array(text.uppercased().filter { !$0.isWhitespace })
        guard c.count == 5, "PCBU".contains(c[0]), "0123".contains(c[1]),
              c[2...].allSatisfy({ "0123456789ABCDEF".contains($0) }), c[1...] != ["0", "0", "0", "0"] else { return nil }
        code = String(c)
    }

    public init(from decoder: any Decoder) throws {
        let box = try decoder.singleValueContainer()
        guard let value = FaultCode(try box.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: box, debugDescription: "Not a fault code")
        }
        self = value
    }

    public func encode(to encoder: any Encoder) throws {
        var box = encoder.singleValueContainer()
        try box.encode(code)
    }

    /// Which part of the car the code is about. The first letter says this and nothing more.
    public var area: String {
        switch code.first {
        case "P": "Engine, transmission or electric drive"
        case "B": "Body and cabin"
        case "C": "Brakes, steering or suspension"
        default: "The car's computers talking to each other"
        }
    }

    /// True when each carmaker decides what the code means, so a general list can't explain it.
    public var isMakerSpecific: Bool {
        let c = Array(code)
        switch (c[0], c[1]) {
        case (_, "0"), ("P", "2"), ("U", "3"): return false
        case ("P", "3"): return "0123".contains(c[2])
        default: return true
        }
    }

    /// The dashboard light this code belongs with, only where that's certain.
    public var related: String? {
        switch code {
        case "P0524": "oil"
        case "C0035", "C0040", "C0045", "C0050": "abs"
        default: code.hasPrefix("P") && !isMakerSpecific ? "engine" : nil
        }
    }
}

/// The plain meanings in codes.json. A code that isn't in the file has no meaning here: show its area instead.
public struct CodeBook: Sendable {
    public struct Entry: Codable, Hashable, Sendable {
        public let code: FaultCode
        public let meaning: String
        /// The definition as printed in the source.
        public let official: String
        public let source: URL
    }

    private let entries: [FaultCode: Entry]
    public var all: [Entry] { entries.values.sorted { $0.code.code < $1.code.code } }

    public init(data: Data) throws {
        struct File: Decodable { let codes: [Entry] }
        entries = Dictionary(try JSONDecoder().decode(File.self, from: data).codes.map { ($0.code, $0) }) { first, _ in first }
    }

    public subscript(_ code: FaultCode) -> Entry? { entries[code] }
}
