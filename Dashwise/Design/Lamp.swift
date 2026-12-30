import DashwiseKit
import SwiftUI

struct ArtShape: Shape {
    let art: SignArt
    func path(in rect: CGRect) -> Path {
        let k = min(rect.width / art.width, rect.height / art.height)
        let x = rect.midX - art.width * k / 2, y = rect.midY - art.height * k / 2
        func p(_ a: Double, _ b: Double) -> CGPoint { CGPoint(x: x + a * k, y: y + b * k) }
        var out = Path()
        for s in art.steps {
            switch s {
            case let .move(a, b): out.move(to: p(a, b))
            case let .line(a, b): out.addLine(to: p(a, b))
            case let .quad(a, b, c, d): out.addQuadCurve(to: p(c, d), control: p(a, b))
            case let .cubic(a, b, c, d, e, f): out.addCurve(to: p(e, f), control1: p(a, b), control2: p(c, d))
            case .close: out.closeSubpath()
            }
        }
        return out
    }
}

/// A dashboard light, the way it looks when it is lit.
struct Lamp: View {
    enum Beat { case steady, slow, fast, flashThenSteady, off, dim }
    @Environment(\.accessibilityDimFlashingLights) private var noFlashing
    @Environment(\.accessibilityReduceMotion) private var isCalm
    let art: SignArt?
    let color: LightColor
    let height: CGFloat
    var maxWidth: CGFloat? = nil
    var beat: Beat = .steady

    init(_ art: SignArt?, _ color: LightColor, height: CGFloat, maxWidth: CGFloat? = nil, beat: Beat = .steady) {
        self.art = art; self.color = color; self.height = height; self.maxWidth = maxWidth; self.beat = beat
    }

    var body: some View {
        if let art {
            let size = fitted(art)
            Group {
                switch beat {
                case .slow, .fast, .flashThenSteady:
                    if noFlashing || isCalm || Launch.isStill { lit(art) } else {
                        TimelineView(.animation(minimumInterval: 1 / 30)) { t in lit(art).opacity(level(t.date.timeIntervalSinceReferenceDate)) }
                    }
                case .off: drawing(art, Look.off)
                case .dim: drawing(art, Color(hex: 0x42567C))
                case .steady: lit(art)
                }
            }
            .frame(width: size.width, height: size.height)
            .accessibilityHidden(true)
        }
    }
    private func fitted(_ a: SignArt) -> CGSize {
        var h = height, w = height * a.width / a.height
        if let m = maxWidth, w > m { w = m; h = m * a.height / a.width }
        return CGSize(width: w, height: h)
    }
    private func lit(_ a: SignArt) -> some View { drawing(a, color.color) }
    @ViewBuilder private func drawing(_ a: SignArt, _ c: Color) -> some View {
        if a.isThin, height < 50 { ArtShape(art: a).fill(c).overlay { ArtShape(art: a).stroke(c, lineWidth: 0.9) } } else { ArtShape(art: a).fill(c) }
    }
    /// Slow is about once a second, fast about three times.
    private func level(_ t: Double) -> Double {
        switch beat {
        case .slow: return square(t, 1.1)
        case .fast: return square(t, 0.36)
        case .flashThenSteady: let c = t.truncatingRemainder(dividingBy: 5); return c < 2.4 ? square(c, 0.6) : 1
        default: return 1
        }
    }
    private func square(_ t: Double, _ period: Double) -> Double {
        let p = t.truncatingRemainder(dividingBy: period) / period
        let ramp = 0.12
        if p < ramp { return 0.12 + 0.88 * p / ramp }
        if p < 0.5 { return 1 }
        if p < 0.5 + ramp { return 1 - 0.88 * (p - 0.5) / ramp }
        return 0.12
    }
}

extension Behavior {
    var beat: Lamp.Beat {
        switch self { case .any, .steady, .startup: .steady; case .flashing: .slow; case .flashThenSteady: .flashThenSteady }
    }
}

/// A light on a page always sits in its own little piece of dark dash.
struct LampTile: View {
    let art: SignArt?
    let color: LightColor
    /// The height. A tile is a bit wider than high, like the lights themselves.
    var size: CGFloat = 46
    var beat: Lamp.Beat = .steady
    var body: some View {
        Lamp(art, color, height: size * 0.54, maxWidth: size * 0.95, beat: beat)
            .frame(width: size * 1.35, height: size).background(Look.dash).clipShape(.rect(cornerRadius: min(Look.Corner.tile, size * 0.3)))
            .overlay { RoundedRectangle(cornerRadius: min(Look.Corner.tile, size * 0.3)).strokeBorder(Look.dashEdge, lineWidth: 1) }
    }
}

/// What a light is doing, shown by doing it. When moving things are turned off, "on" and "off" stand side by side.
struct BeatTile: View {
    @Environment(\.accessibilityDimFlashingLights) private var noFlashing
    @Environment(\.accessibilityReduceMotion) private var isCalm
    let art: SignArt?
    let color: LightColor
    let beat: Lamp.Beat
    var size = CGSize(width: 92, height: 56)
    var hasEdge = true
    var body: some View {
        let k = size.height / 56
        Group {
            if beat != .steady, noFlashing || isCalm || Launch.isStill {
                HStack(spacing: 0) {
                    Lamp(art, color, height: 21 * k, maxWidth: 34 * k).frame(maxWidth: .infinity)
                    Look.dashLine.frame(width: 1)
                    Lamp(art, color, height: 21 * k, maxWidth: 34 * k, beat: .dim).frame(maxWidth: .infinity)
                }
            } else { Lamp(art, color, height: 26 * k, maxWidth: 56 * k, beat: beat) }
        }
        .frame(width: size.width, height: size.height).background(Look.dash).clipShape(.rect(cornerRadius: Look.Corner.tile))
        .overlay { if hasEdge { RoundedRectangle(cornerRadius: Look.Corner.tile).strokeBorder(Look.dashEdge, lineWidth: 1) } }
        .accessibilityHidden(true)
    }
}
