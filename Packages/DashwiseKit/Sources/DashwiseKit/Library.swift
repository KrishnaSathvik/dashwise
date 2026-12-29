import Foundation

/// All facts that ship inside the app.
public struct Library: Sendable {
    public let art: [String: SignArt]
    public let shared: [String: String]
    public let signs: [Sign]
    public let guides: [Guide]
    public let general: Guide
    public let links: [Link]
    public let interview: Interview
    public let codes: CodeBook
    private let signByID: [String: Sign]

    public init(folder: URL) throws {
        func data(_ name: String) throws -> Data {
            let direct = folder.appendingPathComponent(name)
            if let d = try? Data(contentsOf: direct) { return d }
            return try Data(contentsOf: folder.appendingPathComponent((name as NSString).lastPathComponent))
        }
        let decoder = JSONDecoder()
        let artData = try data("art.json")
        art = try SignArt.all(from: artData)
        shared = try SignArt.shared(from: artData)
        signs = try decoder.decode([Sign].self, from: data("signs.json")).sorted { $0.order < $1.order }
        signByID = Dictionary(signs.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        guides = try Self.carIDs.map { try decoder.decode(Guide.self, from: data("cars/\($0).json")) }
        general = try decoder.decode(Guide.self, from: data("general.json"))
        links = try decoder.decode([Link].self, from: data("links.json"))
        interview = try decoder.decode(Interview.self, from: data("questions.json"))
        codes = try CodeBook(data: data("codes.json"))
    }

    /// The cars whose own manual we read, in the order they are offered.
    public static let carIDs = ["nissan-altima-2019", "toyota-rav4-2024", "honda-cr-v-2024", "honda-civic-2024", "tesla-model-y-2020"]

    public func sign(_ id: String) -> Sign? { signByID[id] }
    public func guide(_ id: String?) -> Guide { guides.first { $0.id == id } ?? general }

    /// Finds the guide for a car, or nothing. Never stretches one car's manual to another year or model.
    public func guide(make: String, model: String, year: Int) -> Guide? {
        guides.first { g in
            g.make?.plain == make.plain && (g.years ?? []).contains(year) && Self.sameModel(g.model ?? "", model)
        }
    }
    private static func sameModel(_ a: String, _ b: String) -> Bool {
        func key(_ s: String) -> String { s.plain.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "sedan", with: "") }
        return key(a) == key(b)
    }

    /// Some cars show a word where others show a picture.
    public func artName(_ sign: String, guide: Guide) -> String {
        if guide.id.hasPrefix("tesla"), let word = ["brake": "brakeWord", "park": "parkWord", "hold": "holdLetter", "brakeYellow": "brakeWord", "parkFault": "parkWord"][sign] { return word }
        return sign
    }
    public func name(_ sign: String, guide: Guide) -> String { guide.light(sign)?.name ?? self.sign(sign)?.name ?? "Unknown light" }

    /// The answer for a light: this car's own, or the general one, marked as such.
    public func light(_ sign: String, guide: Guide) -> (light: Light, isGeneral: Bool)? {
        if let own = guide.light(sign) { return (own, guide.isGeneral) }
        return general.light(sign).map { ($0, true) }
    }

    /// "Nissan owner's manual, pages 2-10 and 2-12"
    public func words(for source: Source, guide: Guide) -> String {
        let g = source.car.flatMap { id in guides.first { $0.id == id } } ?? guide
        if g.isGeneral {
            if let id = source.car, let book = general.sources?[id] { return book.title }
            return "What several owner\u{2019}s manuals agree on"
        }
        let book = "\(g.make ?? "") owner\u{2019}s manual"
        let pages = source.pages ?? []
        if pages.count == 1 { return "\(book), page \(pages[0])" }
        if pages.count > 1 { return "\(book), pages \(Self.list(pages))" }
        if let s = source.section, !s.isEmpty { return "\(book), \u{201C}\(s)\u{201D}" }
        return book
    }
    public static func list(_ items: [String]) -> String {
        guard items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " and " + items.last!
    }
}
