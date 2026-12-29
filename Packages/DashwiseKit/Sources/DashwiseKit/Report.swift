import Foundation

/// The page for the mechanic: what the driver saw, kept apart from what a mechanic found.
public struct Report: Sendable, Hashable {
    public struct Item: Sendable, Hashable, Identifiable {
        public let id: UUID
        public let date: Date
        public let miles: Int?
        /// Plain name and, in brackets, the name a mechanic knows.
        public let lights: [String]
        public let messages: [String]
        public let saw: [String]
        public let note: String
        public let found: String
        public let repair: String
        public let isFixed: Bool
        public let photo: String?
    }
    public let car: Car
    public let items: [Item]

    public init(car: Car, incidents: [Incident], garage: Garage, library: Library) {
        self.car = car
        let guide = library.guide(car.guide)
        items = incidents.sorted { $0.date > $1.date }.map { i in
            let lights = i.lights.map { l -> String in
                let light = library.light(l.sign, guide: guide)?.light
                var s = light?.name ?? library.name(l.sign, guide: guide)
                if let o = light?.official, o.plain != s.plain { s += " (\(o))" }
                if let n = l.state, let state = light?.states, state.indices.contains(n) { s += ": " + state[n].label.lowercasedFirst }
                return s
            }
            var saw: [String] = []
            for q in library.interview.questions { if let a = i.answers[q.id], let t = q.answers.first(where: { $0.id == a })?.effect?.tell { saw.append(t) } }
            for s in i.symptoms { saw.append((guide.allSymptoms.first { $0.id == s }?.name ?? s) + ".") }
            for l in i.lights {
                let n = garage.times(l.sign, car: car.id)
                if n > 1 { saw.append("\(library.name(l.sign, guide: guide)): recorded \(n) times.") }
            }
            return Item(id: i.id, date: i.date, miles: i.miles, lights: lights, messages: i.messages, saw: saw, note: i.note, found: i.found, repair: i.repair, isFixed: i.fixed != nil, photo: i.photo)
        }
    }

    public func text(date: (Date) -> String, distance: (Int) -> String) -> String {
        var t = ["Report for \(car.fullName)" + (car.version.map { ", \($0)" } ?? "")]
        if let v = car.vin { t.append("VIN: \(v)") }
        if let m = car.miles { t.append("Distance driven: \(distance(m))") }
        for i in items {
            t.append(""); t.append(date(i.date) + (i.miles.map { ", at \(distance($0))" } ?? ""))
            if !i.lights.isEmpty { t.append("Lights:"); t += i.lights.map { "- " + $0 } }
            if !i.messages.isEmpty { t.append("Messages on the screen:"); t += i.messages.map { "- \u{201C}\($0)\u{201D}" } }
            if !i.saw.isEmpty { t.append("What the driver noticed:"); t += i.saw.map { "- " + $0 } }
            if !i.note.isEmpty { t.append("Note: " + i.note) }
            if !i.found.isEmpty { t.append("Found by a mechanic: " + i.found) }
            if !i.repair.isEmpty { t.append("Repair: " + i.repair) }
        }
        t.append(""); t.append("Written by the driver with Dashwise. It lists what was seen, not what is broken.")
        return t.joined(separator: "\n")
    }
}

extension String {
    public var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}
