#if DEBUG
import DashwiseKit
import Foundation

/// A made-up garage for pictures and tests.
enum Example {
    static func garage(car wanted: String?) -> Garage {
        var g = Garage()
        let day = 86_400.0, now = Date.now
        var altima = Car(make: "Nissan", model: "Altima", year: 2019, version: "2.5 engine, all-wheel drive", miles: 46_210, milesDate: now - 3 * day, guide: "nissan-altima-2019", added: now - 300 * day)
        altima.id = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        var rav = Car(make: "Toyota", model: "RAV4", year: 2024, version: "2.5 engine, front-wheel drive", guide: "toyota-rav4-2024", isShortStay: true, added: now - 2 * day)
        rav.id = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
        var other = Car(make: "Subaru", model: "Outback", year: 2017, miles: 98_400, added: now - 40 * day)
        other.id = UUID(uuidString: "00000000-0000-0000-0000-000000000003")!
        g.cars = [altima, rav]
        if wanted == "other" { g.cars.append(other); g.current = other.id }
        if let id = Library.carIDs.first(where: { $0 == wanted }) {
            var c = Car(make: id.split(separator: "-")[0].capitalized, model: ["nissan-altima-2019": "Altima", "toyota-rav4-2024": "RAV4", "honda-cr-v-2024": "CR-V", "honda-civic-2024": "Civic", "tesla-model-y-2020": "Model Y"][id]!, year: id.hasSuffix("2020") ? 2022 : Int(id.suffix(4))!, guide: id)
            c.id = UUID(uuidString: "00000000-0000-0000-0000-000000000004")!
            g.cars = [c]
        }
        g.incidents = [
            Incident(id: UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!, car: altima.id, date: now - 2 * day, miles: 46_180, lights: [LitLight("abs", state: 0), LitLight("slip"), LitLight("slipOff")], answers: ["pedal": "normal", "when": "driving", "feel": "no", "again": "few"], urgency: .soon, note: "Came on after a pothole near the highway exit. Went off when I parked, back on the next morning."),
            Incident(id: UUID(uuidString: "00000000-0000-0000-0000-0000000000A2")!, car: altima.id, date: now - 41 * day, miles: 44_950, lights: [LitLight("tire", state: 0)], answers: ["tires": "cold"], urgency: .care, fixed: now - 40 * day, found: "Back left tire was at 26 psi.", repair: "Added air to all four."),
            Incident(id: UUID(uuidString: "00000000-0000-0000-0000-0000000000A3")!, car: altima.id, date: now - 96 * day, miles: 43_020, lights: [LitLight("abs", state: 0)], answers: ["pedal": "normal", "when": "start"], urgency: .soon, note: "Gone after a restart."),
            Incident(id: UUID(uuidString: "00000000-0000-0000-0000-0000000000A4")!, car: altima.id, date: now - 210 * day, miles: 38_700, lights: [LitLight("engine", state: 0)], urgency: .soon, fixed: now - 205 * day, found: "Fuel cap seal was cracked.", repair: "New fuel cap.", cost: 24),
        ]
        g.services = [
            ServiceDone(car: altima.id, item: "engine-oil", name: "Engine oil and filter", date: now - 330 * day, miles: 36_900, cost: 68),
            ServiceDone(car: altima.id, item: "tire-rotation", name: "Swap the tires around", date: now - 120 * day, miles: 41_300),
            ServiceDone(car: altima.id, item: "cabin-filter", name: "Cabin air filter", date: now - 330 * day, miles: 36_900, cost: 32),
        ]
        g.helpName = "My roadside plan"; g.helpNumber = "555-0100"
        return g
    }
}
#endif
