import Foundation

/// The 17 characters that name one single car.
public struct VIN: Hashable, Sendable {
    public let text: String

    /// Takes typed or photographed text. The letters I, O and Q are never used, so they must be 1 and 0.
    public init?(_ text: String) {
        let kept = text.uppercased().filter { !$0.isWhitespace && !"-.*\u{2022}".contains($0) }
        let digits: [Character: Character] = ["O": "0", "Q": "0", "I": "1"]
        let fixed: [Character] = kept.map { digits[$0] ?? $0 }
        guard fixed.count == 17, fixed.allSatisfy({ Self.values[$0] != nil }) else { return nil }
        self.text = String(fixed)
    }

    private static let values: [Character: Int] = {
        var table: [Character: Int] = [:]
        for (letters, start) in [("ABCDEFGH", 1), ("JKLMN", 1), ("STUVWXYZ", 2), ("0123456789", 0)] {
            for (i, letter) in letters.enumerated() { table[letter] = start + i }
        }
        table["P"] = 7
        table["R"] = 9
        return table
    }()

    /// The 9th character is a sum of the others in North American cars, so a misread letter shows up here.
    public var isLikelyReal: Bool {
        let weights = [8, 7, 6, 5, 4, 3, 2, 10, 0, 9, 8, 7, 6, 5, 4, 3, 2]
        let rest = zip(text, weights).reduce(0) { $0 + Self.values[$1.0]! * $1.1 } % 11
        return Array(text)[8] == Array("0123456789X")[rest]
    }

    /// A guess from the 10th character, which repeats every 30 years. A letter in 7th place means 2010 or later.
    public var modelYear: Int? { modelYear(asOf: Calendar(identifier: .gregorian).component(.year, from: Date())) }

    func modelYear(asOf now: Int) -> Int? {
        let c = Array(text)
        guard let place = Array("ABCDEFGHJKLMNPRSTVWXY123456789").firstIndex(of: c[9]) else { return nil }
        let year = 1980 + place + (c[6].isLetter ? 30 : 0)
        return year > now + 1 ? year - 30 : year
    }

    /// Every VIN in the text, the ones with a correct check character first.
    public static func find(in text: String) -> [VIN] {
        var sure: [VIN] = [], unsure: [VIN] = []
        for line in text.uppercased().split(whereSeparator: \.isNewline) {
            let words = line.split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }.map(String.init)
            for start in words.indices {
                // A photo often splits the number into pieces.
                var joined = ""
                for end in start..<words.count where joined.count < 17 {
                    joined += words[end]
                    guard let vin = VIN(joined), vin.endsLikeOne else { continue }
                    if vin.isLikelyReal { sure.append(vin) } else if start == end { unsure.append(vin) }
                }
                // A label or a barcode can put extra characters around it.
                let word = Array(words[start])
                for i in 0..<max(0, word.count - 16) where word.count > 17 {
                    if let vin = VIN(String(word[i..<(i + 17)])), vin.endsLikeOne, vin.isLikelyReal { sure.append(vin) }
                }
            }
        }
        var seen: Set<VIN> = []
        return (sure + unsure).filter { seen.insert($0).inserted }
    }

    private var endsLikeOne: Bool { text.suffix(4).allSatisfy(\.isNumber) }

    /// The free lookup of the US road safety agency (NHTSA).
    public var lookupURL: URL { URL(string: "https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVinValues/\(text)?format=json")! }
}

/// What the NHTSA lookup knows about a VIN. Anything it doesn't know is nil.
public struct DecodedVIN: Equatable, Sendable {
    public enum Fuel: String, Sendable {
        case gas = "Gas", diesel = "Diesel", flex = "Gas or E85", hybrid = "Hybrid", plugIn = "Plug-in hybrid", electric = "Electric"
    }

    public enum Problem: Error, Equatable, Sendable { case notReadable, unknownCar }

    public let make: String
    public let model: String?
    public let year: Int?
    public let trim: String?
    public let engine: String?
    public let drive: String?
    public let fuel: Fuel?
    /// False when the lookup had to correct the VIN or couldn't read all of it. Ask the driver to check it then.
    public let isExact: Bool

    public init(data: Data) throws {
        struct Answer: Decodable { let Results: [[String: LooseText]] }
        guard let row = (try? JSONDecoder().decode(Answer.self, from: data))?.Results.first else { throw Problem.notReadable }
        func field(_ name: String) -> String? {
            guard let text = row[name]?.text?.trimmingCharacters(in: .whitespaces), !text.isEmpty, text != "Not Applicable" else { return nil }
            return text
        }
        guard let make = field("Make") else { throw Problem.unknownCar }
        self.make = CarName.make(make)
        model = field("Model").map(CarName.model)
        year = field("ModelYear").flatMap(Int.init)
        trim = field("Trim") ?? field("Series")
        isExact = field("ErrorCode") == "0"
        drive = field("DriveType").flatMap(Self.drive)
        let fuel = Self.fuel(field("FuelTypePrimary"), electric: field("ElectrificationLevel"))
        self.fuel = fuel
        engine = fuel == .electric ? nil : Self.engine(liters: field("DisplacementL"), cylinders: field("EngineCylinders"))
    }

    private static func engine(liters: String?, cylinders: String?) -> String? {
        let size = liters.flatMap(Double.init).map { String(format: "%.1f liter", $0) }
        let count = cylinders.flatMap(Int.init).map { "\($0) cylinders" }
        let parts = [size, count].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    private static func drive(_ text: String) -> String? {
        let text = text.uppercased()
        if text.hasPrefix("AWD") { return "All-wheel drive" }
        if text.hasPrefix("4WD") { return "Four-wheel drive" }
        if text.hasPrefix("FWD") { return "Front-wheel drive" }
        if text.hasPrefix("RWD") { return "Rear-wheel drive" }
        return nil
    }

    private static func fuel(_ text: String?, electric: String?) -> Fuel? {
        let electric = electric?.uppercased() ?? ""
        if electric.contains("PHEV") { return .plugIn }
        if electric.contains("BEV") { return .electric }
        if electric.contains("HEV"), !electric.contains("MILD") { return .hybrid }
        switch text {
        case "Gasoline": return .gas
        case "Diesel": return .diesel
        case "Electric": return .electric
        case .some(let text) where text.hasPrefix("Flexible Fuel"): return .flex
        default: return nil
        }
    }
}

/// Official lists print names in capitals.
enum CarName {
    static func make(_ text: String) -> String {
        let upper = text.uppercased()
        if ["BMW", "GMC", "MINI"].contains(upper) { return upper }
        if upper == "MCLAREN" { return "McLaren" }
        return text == upper ? text.capitalized : text
    }

    /// "MODEL Y" and "ALTIMA" become words. "CR-V", "CX-5" and "GLC" stay as they are.
    static func model(_ text: String) -> String {
        guard text == text.uppercased() else { return text }
        return text.split(separator: " ").map { word in
            word.count >= 4 && word.allSatisfy(\.isLetter) ? word.capitalized : String(word)
        }.joined(separator: " ")
    }
}

/// Reads a text, number, yes/no or empty value the same way, because these services mix them.
struct LooseText: Decodable {
    let text: String?
    var isTrue: Bool { ["true", "yes", "y", "1"].contains(text?.lowercased()) }

    init(from decoder: any Decoder) throws {
        let box = try decoder.singleValueContainer()
        if let value = try? box.decode(String.self) { text = value }
        else if let value = try? box.decode(Bool.self) { text = value ? "true" : "false" }
        else if let value = try? box.decode(Int.self) { text = String(value) }
        else if let value = try? box.decode(Double.self) { text = String(value) }
        else { text = nil }
    }
}
