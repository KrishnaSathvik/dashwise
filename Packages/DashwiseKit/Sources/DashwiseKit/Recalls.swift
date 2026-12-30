import Foundation

/// A safety recall from the US road safety agency (NHTSA), in its own words.
/// The list is for a model and year. It doesn't say whether one exact car is affected or already fixed:
/// for that, the driver enters the VIN at `checkPage`.
public struct Recall: Identifiable, Hashable, Sendable {
    /// NHTSA's campaign number, such as "19V316000".
    public let id: String
    public let component: String
    public let summary: String
    public let risk: String
    public let remedy: String
    /// Noon UTC on the day NHTSA got the report, so it shows as the same day all over the US.
    public let date: Date?
    /// NHTSA says not to drive the car until it's fixed.
    public let parkIt: Bool
    /// NHTSA says to park outside, away from buildings, until it's fixed.
    public let parkOutside: Bool
    /// The fix comes as a software update without a visit.
    public let overTheAir: Bool

    public enum Problem: Error, Equatable, Sendable { case notReadable }

    public static let checkPage = URL(string: "https://www.nhtsa.gov/recalls")!

    public static func url(make: String, model: String, year: Int) -> URL {
        var parts = URLComponents(string: "https://api.nhtsa.gov/recalls/recallsByVehicle")!
        parts.queryItems = [
            URLQueryItem(name: "make", value: make.lowercased()),
            URLQueryItem(name: "model", value: model.lowercased()),
            URLQueryItem(name: "modelYear", value: String(year)),
        ]
        return parts.url!
    }

    /// The recalls in NHTSA's answer, newest first. An empty list means it knows of none for this model and year.
    public static func list(from data: Data) throws -> [Recall] {
        struct Answer: Decodable { let results: [[String: LooseText]] }
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data) else { throw Problem.notReadable }
        var list: [Recall] = []
        for row in answer.results {
            guard let recall = Recall(row) else { throw Problem.notReadable }
            // One campaign can be listed once for each part of the car.
            if let i = list.firstIndex(where: { $0.id == recall.id }) { list[i] = list[i].adding(recall) } else { list.append(recall) }
        }
        return list.sorted { ($0.date ?? .distantPast, $0.id) > ($1.date ?? .distantPast, $1.id) }
    }

    private init?(_ row: [String: LooseText]) {
        func field(_ name: String) -> String {
            (row[name]?.text ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }
        guard !field("NHTSACampaignNumber").isEmpty else { return nil }
        self.init(
            id: field("NHTSACampaignNumber"), component: Self.tidy(component: field("Component")),
            summary: field("Summary"), risk: field("Consequence"), remedy: field("Remedy"),
            date: Self.date(field("ReportReceivedDate")), parkIt: row["parkIt"]?.isTrue ?? false,
            parkOutside: row["parkOutSide"]?.isTrue ?? false, overTheAir: row["overTheAirUpdate"]?.isTrue ?? false)
    }

    private init(id: String, component: String, summary: String, risk: String, remedy: String, date: Date?, parkIt: Bool, parkOutside: Bool, overTheAir: Bool) {
        self.id = id
        self.component = component
        self.summary = summary
        self.risk = risk
        self.remedy = remedy
        self.date = date
        self.parkIt = parkIt
        self.parkOutside = parkOutside
        self.overTheAir = overTheAir
    }

    private func adding(_ other: Recall) -> Recall {
        let both = component == other.component ? component : [component, other.component].filter { !$0.isEmpty }.joined(separator: ", ")
        return Recall(id: id, component: both, summary: summary, risk: risk, remedy: remedy, date: date ?? other.date,
                      parkIt: parkIt || other.parkIt, parkOutside: parkOutside || other.parkOutside, overTheAir: overTheAir || other.overTheAir)
    }

    /// The part in everyday words. The agency's own word for it, tidied up, when it isn't one we know.
    public var part: String {
        let c = component.lowercased()
        for (word, plain) in Self.parts where c.contains(word) { return plain }
        return String(component.prefix { $0 != ":" })
    }
    private static let parts: [(String, String)] = [
        ("back over prevention", "Backup camera"), ("forward collision", "Crash warning and emergency braking"), ("lane departure", "Lane assist"), ("stability control", "Skid control"),
        ("air bag", "Airbags"), ("seat belt", "Seat belts"), ("child seat", "Child seats"), ("seats", "Seats"), ("fuel pump", "Fuel pump"), ("fuel system", "Fuel system"),
        ("brake light", "Brake lights"), ("headlight", "Headlights"), ("turn signal", "Turn signals"), ("exterior lighting", "Outside lights"), ("interior lighting", "Inside lights"),
        ("parking brake", "Parking brake"), ("brakes", "Brakes"), ("steering", "Steering"), ("suspension", "Suspension"), ("tires", "Tires"), ("wheels", "Wheels"),
        ("automatic transmission", "Transmission"), ("power train", "Transmission and drive"), ("engine", "Engine"), ("hybrid propulsion", "Electric drive"), ("propulsion", "Electric drive"),
        ("speed control", "Speed control"), ("latches", "Doors, hood and locks"), ("visibility", "Windows and wipers"), ("structure", "Body of the car"), ("electrical system", "Electrical system"),
    ]

    /// "FUEL SYSTEM, GASOLINE:DELIVERY:FUEL PUMP" becomes "Fuel system, gasoline: delivery: fuel pump".
    static func tidy(component: String) -> String {
        guard component == component.uppercased() else { return component }
        let spaced = component.split(separator: ":").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: ": ")
        var out = "", word = ""
        func close() {
            let isUnit = word == "V" && out.last?.isNumber == true   // 12V
            out += isUnit || ["ABS", "ADAS", "LED", "USB", "HVAC", "ECU"].contains(word) ? word : word.lowercased()
            word = ""
        }
        for c in spaced { if c.isLetter { word.append(c) } else { close(); out.append(c) } }
        close()
        return out.prefix(1).uppercased() + out.dropFirst()
    }

    /// NHTSA writes the day first ("18/04/2019"). Older answers used "/Date(1555560000000-0400)/", and month first is read too when that's the only way it fits.
    static func date(_ text: String) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func noon(_ year: Int, _ month: Int, _ day: Int) -> Date? {
            let parts = DateComponents(year: year, month: month, day: day, hour: 12)
            guard (1900...2200).contains(year), let date = calendar.date(from: parts),
                  calendar.component(.month, from: date) == month, calendar.component(.day, from: date) == day else { return nil }
            return date
        }
        if text.hasPrefix("/Date(") {
            let inner = text.dropFirst(6).prefix { $0 != ")" }
            let digits = inner.prefix { $0.isNumber }
            guard let milliseconds = Double(digits) else { return nil }
            var seconds = milliseconds / 1000
            let zone = inner.dropFirst(digits.count)
            if zone.count == 5, let offset = Int(zone.dropFirst()) {
                seconds += (zone.first == "-" ? -1 : 1) * Double(offset / 100 * 3600 + offset % 100 * 60)
            }
            let day = calendar.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: seconds))
            return noon(day.year!, day.month!, day.day!)
        }
        let n = text.prefix(10).split { $0 == "/" || $0 == "-" }.compactMap { Int($0) }
        guard n.count == 3 else { return nil }
        if n[0] > 31 { return noon(n[0], n[1], n[2]) }
        return noon(n[2], n[1], n[0]) ?? noon(n[2], n[0], n[1])
    }
}
