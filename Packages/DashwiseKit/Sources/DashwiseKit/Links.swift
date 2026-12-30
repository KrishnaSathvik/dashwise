import Foundation

/// How several lights that are on together belong together.
public struct Link: Codable, Hashable, Sendable, Identifiable {
    public struct Also: Codable, Hashable, Sendable { public let sign: String; public let text: String }
    public let id: String
    public let signs: [String]
    public let needs: Int
    public let must: [String]?
    public let title: String
    public let why: String
    public let works: String?
    public let lost: String?
    public let urgency: Urgency
    public let act: String?
    public let steps: [String]
    public let part: String
    public let partName: String?
    /// "manual" when a manual says so, "likely" when it is our own best guess.
    public let certainty: String
    public let cars: [String]
    public let also: [Also]?
    public let sources: [Source]
    public var isGuess: Bool { certainty != "manual" }

    public func fits(_ lit: Set<String>, guide: String) -> Bool {
        (cars.contains("*") || cars.contains(guide)) && signs.filter(lit.contains).count >= needs && (must ?? []).allSatisfy(lit.contains)
    }
}

/// What to say when more than one light is on.
public struct Together: Sendable {
    public let link: Link?
    /// Every light with the most urgent thing it can mean when it stays on, most urgent first.
    public let lights: [(sign: String, urgency: Urgency, action: String)]
    /// Never less urgent than any single light.
    public let urgency: Urgency
    /// Lights the link doesn't explain.
    public let unexplained: [String]
    /// The light that must be handled first when it is more urgent than what the link says.
    public let first: String?
}

extension Library {
    public func together(_ lit: [LitLight], guide: Guide) -> Together {
        let set = Set(lit.map(\.sign))
        let link = links.first { $0.fits(set, guide: guide.id) }
        let list = lit.map { l in (sign: l.sign, urgency: urgency(of: l, guide: guide, together: set), action: action(of: l, guide: guide, together: set)) }
            .enumerated().sorted { ($0.element.urgency, $0.offset) < ($1.element.urgency, $1.offset) }.map(\.element)
        let worst = min(list.map(\.urgency).min() ?? .unsure, link?.urgency ?? .info)
        let first = list.first.flatMap { f in link.map { f.urgency < $0.urgency } ?? true ? f.sign : nil }
        return Together(link: link, lights: list, urgency: worst, unexplained: lit.map(\.sign).filter { s in !(link?.signs.contains(s) ?? false) }, first: first)
    }

    /// The urgency of one light, using how it acts when that is known and the careful answer when it isn't.
    public func urgency(of lit: LitLight, guide: Guide, together: Set<String> = []) -> Urgency { likely(lit, guide: guide, together: together)?.urgency ?? .unsure }
    /// What to do about it, in the same words as the title of its own answer.
    public func action(of lit: LitLight, guide: Guide, together: Set<String> = []) -> String { likely(lit, guide: guide, together: together)?.action ?? "Look it up in your manual" }
    /// The meaning that counts while the driver has only said that the light is on, or the one they picked.
    public func likely(_ lit: LitLight, guide: Guide, together: Set<String> = []) -> LightCase? {
        guard let light = light(lit.sign, guide: guide)?.light else { return nil }
        if let i = lit.state, light.states.indices.contains(i) { return light.states[i] }
        let fitting = light.states.filter { s in
            let with = s.with ?? []
            return s.when != .startup && (with.isEmpty || with.allSatisfy(together.contains))
        }
        // Someone who only says that a light is on sees it on, not flashing. What flashing means is said beside it: `whenFlashing`.
        let steady = fitting.filter { $0.when != .flashing && $0.when != .flashThenSteady }
        // Cases like "you switched it off yourself" don't apply when nothing is known, so the careful one counts.
        return (steady.isEmpty ? (fitting.isEmpty ? light.states : fitting) : steady).min { $0.urgency < $1.urgency }
    }

    /// How urgent the light is when it flashes, if that is worse than when it stays on.
    public func whenFlashing(_ sign: String, guide: Guide) -> Urgency? {
        guard let light = light(sign, guide: guide)?.light, let u = light.states.filter({ $0.when == .flashing }).map(\.urgency).min() else { return nil }
        return u < urgency(of: LitLight(sign), guide: guide) ? u : nil
    }
}

extension Link {
    /// The title of the answer, as for a single light.
    public var action: String { LinkAdvice(urgency: urgency, act: act, steps: steps).action }
    private struct LinkAdvice: Advised { let urgency: Urgency; let act: String?; let steps: [String]? }
}

/// A light the driver says is on, and which of its meanings they picked.
public struct LitLight: Codable, Hashable, Sendable {
    public var sign: String
    public var state: Int?
    public init(_ sign: String, state: Int? = nil) { self.sign = sign; self.state = state }
}
