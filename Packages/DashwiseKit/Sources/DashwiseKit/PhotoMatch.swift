import Foundation

/// A lit spot in a photo, translated from a drawing to a light this car really has.
public struct PhotoMatch: Sendable, Hashable, Identifiable {
    public let id: Int
    public let box: Box
    public let color: LightColor
    /// Best first. The driver always confirms.
    public let signs: [String]
    public let isClear: Bool
    public init(id: Int, box: Box, color: LightColor, signs: [String], isClear: Bool) { self.id = id; self.box = box; self.color = color; self.signs = signs; self.isClear = isClear }
}
extension Box: Hashable { public func hash(into h: inout Hasher) { h.combine(x); h.combine(y); h.combine(width); h.combine(height) } }

extension Library {
    private func drawing(_ sign: String, _ guide: Guide) -> String { let a = artName(sign, guide: guide); return shared[a] ?? a }

    /// The drawings that can appear in this car, to help the photo finder. Nil when we don't know the car.
    public func drawings(for guide: Guide) -> Set<String>? {
        guide.isGeneral ? nil : Set(guide.lights.map { drawing($0.sign, guide) })
    }

    public func matches(_ reading: PhotoReading, guide: Guide) -> [PhotoMatch] {
        let known = guide.isGeneral ? signs.map(\.id) : guide.lights.map(\.sign)
        var byDrawing: [String: [String]] = [:]
        for s in known { byDrawing[drawing(s, guide), default: []].append(s) }
        func color(_ sign: String) -> LightColor? { guide.light(sign)?.color ?? self.sign(sign)?.color }
        var out: [PhotoMatch] = []
        for light in reading.lights {
            var found: [String] = []
            for g in light.guesses {
                let here = (byDrawing[shared[g.art] ?? g.art] ?? []).sorted { a, b in (color(a) == light.color ? 0 : 1) < (color(b) == light.color ? 0 : 1) }
                // Signs that share a drawing differ by color, so the wrong colors go to the back.
                if let best = here.first, !found.contains(best) { found.append(best) }
            }
            let clear = light.certainty == .clear && !found.isEmpty && found.first.flatMap(color).map { $0 == light.color || light.color == .white } ?? false
            out.append(PhotoMatch(id: light.id, box: light.box, color: light.color, signs: Array(found.prefix(4)), isClear: clear))
        }
        return out
    }
}
