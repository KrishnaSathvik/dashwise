import Foundation

/// How urgent something is. Comes from what a manual tells the driver to do, never from a light's color.
public enum Urgency: String, Codable, Sendable, CaseIterable, Comparable {
    case stop, soon, care, unsure, info
    private var rank: Int { Self.allCases.firstIndex(of: self)! }
    /// Smaller is more urgent, so the first one of a sorted list comes first on the screen.
    public static func < (a: Self, b: Self) -> Bool { a.rank < b.rank }
}

/// Anything that ends in advice. Its title always says what to do, and never something its own steps don't say.
public protocol Advised: Sendable {
    var urgency: Urgency { get }
    /// What to do, in a few words, where the usual words don't fit.
    var act: String? { get }
    var steps: [String]? { get }
}
extension Advised {
    /// The title of the answer: "Stop now", "Get it checked soon", "Fill up soon".
    public var action: String {
        if let act { return act }
        let all = (steps ?? []).joined(separator: " / ").lowercased()
        switch urgency {
        case .stop: return "Stop now"
        case .soon: return all.contains("right away") || all.contains("immediately") ? "Get it checked right away" : "Get it checked soon"
        case .info: return steps?.first ?? "Nothing you need to do"
        case .care, .unsure: return steps?.first ?? "Look it up in your manual"
        }
    }
}

extension Advised {
    /// The advice sends the driver to someone who can check or fix it, so a repair shop nearby is worth showing.
    public var needsShop: Bool { Shop.isNeeded(action: action, steps: steps ?? []) && urgency != .info }
}
public enum Shop {
    public static func isNeeded(action: String, steps: [String]) -> Bool {
        let all = ([action] + steps).joined(separator: " / ").lowercased()
        return ["checked", "dealer", "a shop", "tire shop", "schedule", "contact tesla", "fixed", "repaired", "replaced", "serviced", "balanced"].contains { all.contains($0) }
    }
}

/// Where a fact can be read by the driver.
public struct Source: Codable, Hashable, Sendable {
    public var car: String?
    public var pages: [String]?
    public var section: String?
    public var url: String?
    public init(car: String? = nil, pages: [String]? = nil, section: String? = nil, url: String? = nil) {
        self.car = car; self.pages = pages; self.section = section; self.url = url
    }
}

public protocol Sourced: Sendable {
    var pages: [String]? { get }
    var section: String? { get }
    var url: String? { get }
}
extension Sourced {
    public var source: Source { Source(pages: pages, section: section, url: url) }
}

public enum Behavior: String, Codable, Sendable, CaseIterable { case any, steady, flashing, flashThenSteady, startup }

/// One thing a light can mean on this car.
public struct LightCase: Codable, Hashable, Sendable, Sourced, Advised {
    public let when: Behavior
    public let label: String
    public let color: LightColor?
    public let urgency: Urgency
    public let act: String?
    public let title: String
    public let meaning: String
    public let steps: [String]?
    public let note: String?
    public let with: [String]?
    public let pages: [String]?
    public let section: String?
    public let url: String?
}

public struct Light: Codable, Hashable, Sendable, Identifiable {
    public let sign: String
    public let name: String
    public let official: String?
    public let color: LightColor
    public let colorSure: Bool?
    public let looks: String?
    public let ifFitted: Bool?
    public let startup: Bool?
    public let startupText: String?
    public let states: [LightCase]
    public let basis: [String]?
    public var id: String { sign }
    public var worst: Urgency { states.map(\.urgency).min() ?? .unsure }
}

public struct CarMessage: Codable, Hashable, Sendable, Sourced, Advised {
    public let text: String
    public let sign: String?
    public let urgency: Urgency
    public let act: String?
    public let title: String
    public let meaning: String
    public let steps: [String]?
    /// "Can I keep driving?" Nil when it says to stop now, when nothing is needed, or when the car is parked anyway.
    public let drive: Drive?
    public let note: String?
    public let pages: [String]?
    public let section: String?
    public let url: String?
}

public struct Gauge: Codable, Hashable, Sendable, Sourced, Identifiable {
    public struct Row: Codable, Hashable, Sendable { public let label: String; public let text: String }
    public let id: String
    public let name: String
    public let what: String
    public let rows: [Row]?
    public let pages: [String]?
    public let section: String?
    public let url: String?
}

public struct CarButton: Codable, Hashable, Sendable, Sourced, Identifiable {
    public let id: String
    public let name: String
    public let official: String?
    public let `where`: String?
    public let label: String?
    public let what: String
    public let how: String?
    public let limits: String?
    public let pages: [String]?
    public let section: String?
    public let url: String?
}

public struct CarSystem: Codable, Hashable, Sendable, Sourced, Identifiable {
    public let id: String
    public let name: String
    public let what: String
    public let how: String?
    public let normal: String?
    public let off: String?
    public let limits: String?
    public let signs: [String]?
    public let pages: [String]?
    public let section: String?
    public let url: String?
    public let basis: [String]?
}

public struct HoodSpot: Codable, Hashable, Sendable, Sourced {
    public let id: String
    public let name: String
    public let what: String
    public let check: String?
    public let never: String?
    public let spot: String?
    public let x: Double?
    public let y: Double?
    public let engine: String?
    public let pages: [String]?
    public let section: String?
    public let url: String?
}

public struct Spec: Codable, Hashable, Sendable, Sourced, Identifiable {
    public let id: String
    public let name: String
    public let value: String
    public let note: String?
    public let pages: [String]?
    public let section: String?
    public let url: String?
}

public struct Emergency: Codable, Hashable, Sendable, Sourced, Identifiable {
    public let id: String
    public let name: String
    public let steps: [String]
    public let warn: String?
    public let pages: [String]?
    public let section: String?
    public let url: String?
    public let basis: [String]?
}

extension Emergency {
    /// Pages for a car that must not be driven on. There, calling for help is red, as on "Stop now".
    public var isStop: Bool { ["overheat", "oil-pressure", "brake-trouble", "engine-stop", "blowout", "crash", "flooded"].contains(id) }
}

public struct ServiceItem: Codable, Hashable, Sendable, Sourced, Identifiable {
    public let id: String
    public let name: String
    public let everyMiles: Int?
    public let everyMonths: Int?
    public let firstMiles: Int?
    public let kind: String?
    public let hard: String?
    public let pages: [String]?
    public let section: String?
    public let url: String?
}

public struct Symptom: Codable, Hashable, Sendable, Sourced, Identifiable, Advised {
    public enum Sense: String, Codable, Sendable, CaseIterable { case sound, smell, feel, see }
    public let id: String
    public let sense: Sense
    public let name: String
    public let urgency: Urgency
    public let act: String?
    public let title: String
    public let meaning: String
    public let steps: [String]?
    /// "Can I keep driving?" Nil when it says to stop now, when nothing is needed, or when the car is parked anyway.
    public let drive: Drive?
    public let note: String?
    public let pages: [String]?
    public let section: String?
    public let url: String?
}

public struct Startup: Codable, Hashable, Sendable { public let sign: String; public let text: String?; public let basis: [String]? }

/// Everything the app knows about one car, or the general help for cars whose manual it doesn't have.
public struct Guide: Codable, Sendable, Identifiable {
    public struct Book: Codable, Hashable, Sendable {
        public let title: String
        public let edition: String?
        public let url: String?
        public let read: String?
    }
    public let id: String
    public let make: String?
    public let model: String?
    public let years: [Int]?
    public let fuel: String?
    public let versions: [String]?
    public let manual: Book?
    public let sources: [String: Book]?
    public let lights: [Light]
    private let messages: [CarMessage]?
    private let gauges: [Gauge]?
    private let buttons: [CarButton]?
    private let systems: [CarSystem]?
    private let hood: [HoodSpot]?
    private let specs: [Spec]?
    private let emergencies: [Emergency]?
    private let service: [ServiceItem]?
    private let symptoms: [Symptom]?
    private let startup: [Startup]?

    public var isGeneral: Bool { id == "general" }
    public var isElectric: Bool { fuel == "electric" }
    public var allMessages: [CarMessage] { messages ?? [] }
    public var allGauges: [Gauge] { gauges ?? [] }
    public var allButtons: [CarButton] { buttons ?? [] }
    public var allSystems: [CarSystem] { systems ?? [] }
    public var allSpecs: [Spec] { specs ?? [] }
    public var allEmergencies: [Emergency] { emergencies ?? [] }
    public var allService: [ServiceItem] { service ?? [] }
    public var allSymptoms: [Symptom] { symptoms ?? [] }

    public func light(_ sign: String) -> Light? { lights.first { $0.sign == sign } }
    public func system(_ id: String) -> CarSystem? { allSystems.first { $0.id == id } }
    public func spec(_ id: String) -> Spec? { allSpecs.first { $0.id == id } }
    public func emergency(_ id: String) -> Emergency? { allEmergencies.first { $0.id == id } }

    /// The lights that come on for a moment when the car is switched on.
    public var startupLights: [(sign: String, text: String?)] {
        if let startup { return startup.map { ($0.sign, $0.text) } }
        return lights.filter { $0.startup == true }.map { ($0.sign, $0.startupText) }
    }
    /// The parts under the hood for one version of the car, because each engine has its own layout.
    public func hoodSpots(version: String?) -> [HoodSpot] {
        let all = hood ?? []
        let engines = hoodEngines
        guard engines.count > 1 else { return all }
        let mine = engines.first { e in version.map { $0.contains(String(e.prefix(3))) } ?? false } ?? engines[0]
        return all.filter { $0.engine == nil || $0.engine == mine }
    }
    public var hoodEngines: [String] {
        var out: [String] = []
        for h in hood ?? [] { if let e = h.engine, !out.contains(e) { out.append(e) } }
        return out
    }
    /// The plan and the parts under the hood differ between engines, so it helps to know which one it is. Asked only there.
    public var engineMatters: Bool { allService.contains { $0.name.contains(" engine)") } }
    /// The versions a driver can pick from. Seats have no facts of their own.
    public var choices: [String] { (versions ?? []).filter { !$0.contains("seats") } }
    /// The version a car number stands for, when only one fits: "2.5 liter, 4 cylinders" with "All-wheel drive".
    public func version(engine: String?, drive: String?) -> String? {
        let liters = engine.map { String($0.prefix(3)) }, wheels = drive.map { $0.lowercased() }
        let fits = choices.filter { v in
            let v = v.lowercased()
            if v.contains("engine"), let liters, !v.hasPrefix(liters) { return false }
            if v.contains("-wheel drive"), let wheels, !v.contains(wheels) { return false }
            return true
        }
        return fits.count == 1 ? fits[0] : nil
    }
    /// Service items for one version. Names carry the engine in brackets when it matters.
    public func service(version: String?) -> [ServiceItem] {
        allService.filter { item in
            if let version, version.contains("front-wheel"), item.name.hasPrefix("All-wheel") { return false }
            guard let open = item.name.lastIndex(of: "("), let version else { return !item.id.hasSuffix("-turbo") }
            return version.contains(String(item.name[item.name.index(after: open)...].prefix(3)))
        }
    }
}

extension ServiceItem {
    /// The name without the engine in brackets.
    public var shortName: String { name.replacingOccurrences(of: #" \([^)]*engine\)"#, with: "", options: .regularExpression) }
}

/// A light as people see and describe it, whatever the car.
public struct Sign: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let looks: String?
    public let color: LightColor
    public let otherColors: [LightColor]?
    public let system: String?
    public let group: String
    public let order: Int
    public let words: [String]
}
