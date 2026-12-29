import Foundation

/// The short questions before "What to do next".
public struct Interview: Codable, Sendable {
    public struct Effect: Codable, Hashable, Sendable {
        public let urgency: Urgency?
        public let why: String?
        public let hint: String?
        public let tell: String?
        public let signs: [String]?
        public let cars: [String]?
        public let sources: [Source]?
        func fits(_ lit: Set<String>, guide: String) -> Bool {
            (signs.map { !lit.isDisjoint(with: $0) } ?? true) && (cars.map { $0.contains(guide) || $0.contains("*") } ?? true)
        }
    }
    public struct Answer: Codable, Hashable, Sendable, Identifiable { public let id: String; public let text: String; public let effect: Effect? }
    public struct Question: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let ask: String
        public let `for`: [String]
        public let answers: [Answer]
    }
    public let most: Int
    public let questions: [Question]

    /// The questions that make sense for these lights. How a light acts is only asked when the driver hasn't picked it yet.
    public func questions(for lit: [LitLight]) -> [Question] {
        let set = Set(lit.map(\.sign))
        let known = lit.allSatisfy { $0.state != nil }
        return Array(questions.filter { q in
            if q.id == "acts", known || lit.count > 1 { return false }
            if q.id == "others", lit.count > 1 { return false }
            return q.for.contains("*") || !set.isDisjoint(with: q.for)
        }.prefix(most))
    }

    public struct Outcome: Sendable, Hashable {
        public struct Reason: Sendable, Hashable { public let text: String; public let sources: [Source] }
        public let urgency: Urgency
        /// Why it is more urgent than the light alone.
        public let reasons: [Reason]
        /// Harmless things a manual names, worth checking.
        public let hints: [Reason]
        /// Lines for the mechanic, in the driver's name.
        public let tells: [String]
    }

    public func outcome(_ answers: [String: String], lit: [LitLight], start: Urgency, guide: Guide) -> Outcome {
        let set = Set(lit.map(\.sign))
        var urgency = start, reasons: [Outcome.Reason] = [], hints: [Outcome.Reason] = [], tells: [String] = []
        for q in questions {
            guard let id = answers[q.id], let effect = q.answers.first(where: { $0.id == id })?.effect else { continue }
            if let t = effect.tell { tells.append(t) }
            guard effect.fits(set, guide: guide.id) else { continue }
            if let u = effect.urgency, let why = effect.why {
                reasons.append(.init(text: why, sources: effect.sources ?? []))
                urgency = min(urgency, u)
            }
            if let h = effect.hint { hints.append(.init(text: h, sources: effect.sources ?? [])) }
        }
        return Outcome(urgency: urgency, reasons: reasons, hints: hints, tells: tells)
    }
}
