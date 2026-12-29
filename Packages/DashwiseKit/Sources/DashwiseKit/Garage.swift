import Foundation

/// A car the driver added. Everything here stays on the phone.
public struct Car: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var make: String
    public var model: String
    public var year: Int
    public var version: String?
    public var nickname: String?
    public var vin: String?
    public var miles: Int?
    public var milesDate: Date?
    /// The guide with this car's own manual, or nil for general help.
    public var guide: String?
    /// A rental or a borrowed car.
    public var isShortStay: Bool
    public var added: Date
    public init(id: UUID = UUID(), make: String, model: String, year: Int, version: String? = nil, nickname: String? = nil, vin: String? = nil, miles: Int? = nil, milesDate: Date? = nil, guide: String? = nil, isShortStay: Bool = false, added: Date = .now) {
        self.id = id; self.make = make; self.model = model; self.year = year; self.version = version; self.nickname = nickname; self.vin = vin
        self.miles = miles; self.milesDate = milesDate; self.guide = guide; self.isShortStay = isShortStay; self.added = added
    }
    public var fullName: String { "\(year) \(make) \(model)" }
    /// "2019 Altima AWD" for the top of a screen.
    public var shortName: String {
        if let nickname, !nickname.isEmpty { return nickname }
        let awd = version?.localizedCaseInsensitiveContains("all-wheel") == true ? " AWD" : ""
        return "\(year) \(model)\(awd)"
    }
}

/// Something that happened with a car, as the driver saw it.
public struct Incident: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var car: UUID
    public var date: Date
    public var miles: Int?
    public var lights: [LitLight]
    public var messages: [String]
    public var symptoms: [String]
    /// Question id to answer id.
    public var answers: [String: String]
    public var urgency: Urgency
    public var note: String
    public var photo: String?
    public var fixed: Date?
    public var found: String
    public var repair: String
    public var cost: Double?
    public init(id: UUID = UUID(), car: UUID, date: Date = .now, miles: Int? = nil, lights: [LitLight] = [], messages: [String] = [], symptoms: [String] = [], answers: [String: String] = [:], urgency: Urgency, note: String = "", photo: String? = nil, fixed: Date? = nil, found: String = "", repair: String = "", cost: Double? = nil) {
        self.id = id; self.car = car; self.date = date; self.miles = miles; self.lights = lights; self.messages = messages; self.symptoms = symptoms; self.answers = answers
        self.urgency = urgency; self.note = note; self.photo = photo; self.fixed = fixed; self.found = found; self.repair = repair; self.cost = cost
    }
}

public struct ServiceDone: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var car: UUID
    public var item: String
    public var name: String
    public var date: Date
    public var miles: Int?
    public var cost: Double?
    public init(id: UUID = UUID(), car: UUID, item: String, name: String, date: Date = .now, miles: Int? = nil, cost: Double? = nil) {
        self.id = id; self.car = car; self.item = item; self.name = name; self.date = date; self.miles = miles; self.cost = cost
    }
}

public struct Garage: Codable, Sendable {
    public var cars: [Car] = []
    public var current: UUID?
    public var incidents: [Incident] = []
    public var services: [ServiceDone] = []
    public var helpName = ""
    public var helpNumber = ""
    public var usesKilometers = false
    public init() {}

    public var car: Car? { cars.first { $0.id == current } ?? cars.first }
    public func incidents(of car: UUID) -> [Incident] { incidents.filter { $0.car == car }.sorted { $0.date > $1.date } }
    public func services(of car: UUID) -> [ServiceDone] { services.filter { $0.car == car }.sorted { $0.date > $1.date } }
    /// Takes the car and everything about it out. Returns the photo names that can go too.
    public mutating func remove(_ car: UUID) -> [String] {
        let photos = incidents.filter { $0.car == car }.compactMap(\.photo)
        cars.removeAll { $0.id == car }; incidents.removeAll { $0.car == car }; services.removeAll { $0.car == car }
        if current == car { current = cars.first?.id }
        return photos
    }
    /// How often one light has come on in this car, this time included.
    public func times(_ sign: String, car: UUID) -> Int { incidents.filter { $0.car == car && $0.lights.contains { $0.sign == sign } }.count }
}

/// When a service is due, from the manual's own numbers.
public struct ServiceDue: Sendable, Hashable, Identifiable {
    public enum Standing: Sendable, Hashable { case overdue, soon, later, unknown }
    public let item: ServiceItem
    public let last: ServiceDone?
    public let dueMiles: Int?
    public let dueDate: Date?
    public let standing: Standing
    public var id: String { item.id }

    public static func list(_ items: [ServiceItem], done: [ServiceDone], miles: Int?, now: Date = .now) -> [ServiceDue] {
        let calendar = Calendar(identifier: .gregorian)
        return items.map { item in
            let last = done.filter { $0.item == item.id }.max { $0.date < $1.date }
            var dueMiles: Int?, dueDate: Date?
            if let last {
                if let every = item.everyMiles, let at = last.miles { dueMiles = at + every }
                if let months = item.everyMonths { dueDate = calendar.date(byAdding: .month, value: months, to: last.date) }
            } else if let miles, let every = item.everyMiles {
                // Nothing recorded: the next round number in the manual's plan.
                let first = item.firstMiles ?? every
                dueMiles = miles < first ? first : first + ((miles - first) / every + 1) * every
            }
            var standing = Standing.unknown
            if last != nil || miles != nil {
                standing = .later
                if let d = dueMiles, let miles { if last != nil, miles >= d { standing = .overdue } else if d - miles <= 1000 { standing = .soon } }
                if let d = dueDate { if d < now { standing = .overdue } else if standing != .overdue, d.timeIntervalSince(now) < 30 * 86_400 { standing = .soon } }
                if dueMiles == nil, dueDate == nil { standing = .unknown }
            }
            return ServiceDue(item: item, last: last, dueMiles: dueMiles, dueDate: dueDate, standing: standing)
        }
    }
}
