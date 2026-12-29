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

/// A dashboard light, glowing like the real one.
struct Lamp: View {
    enum Beat { case steady, slow, fast, flashThenSteady, off, dim }
    @Environment(\.accessibilityDimFlashingLights) private var noFlashing
    let art: SignArt?
    let color: LightColor
    let height: CGFloat
    var maxWidth: CGFloat? = nil
    var beat: Beat = .steady
    var glow: CGFloat = 1

    init(_ art: SignArt?, _ color: LightColor, height: CGFloat, maxWidth: CGFloat? = nil, beat: Beat = .steady, glow: CGFloat = 1) {
        self.art = art; self.color = color; self.height = height; self.maxWidth = maxWidth; self.beat = beat; self.glow = glow
    }

    var body: some View {
        if let art {
            let size = fitted(art)
            Group {
                switch beat {
                case .slow, .fast, .flashThenSteady:
                    if noFlashing || Launch.isStill { lit(art) } else {
                        TimelineView(.animation(minimumInterval: 1 / 30)) { t in lit(art).opacity(level(t.date.timeIntervalSinceReferenceDate)) }
                    }
                case .off: ArtShape(art: art).fill(Look.off)
                case .dim: ArtShape(art: art).fill(Color(hex: 0x4A4C53))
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
    private func lit(_ a: SignArt) -> some View {
        ArtShape(art: a).fill(color.color)
            .shadow(color: color.color.opacity(0.7), radius: 1.5 * glow)
            .shadow(color: color.color.opacity(0.55), radius: 9 * glow)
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

/// A light on a white page always sits in its own little piece of dark dash.
struct LampTile: View {
    let art: SignArt?
    let color: LightColor
    var size: CGFloat = 58
    var beat: Lamp.Beat = .steady
    var isBlurred = false
    var body: some View {
        Lamp(art, color, height: size * 0.5, maxWidth: size * 0.72, beat: beat, glow: size / 80)
            .blur(radius: isBlurred ? size * 0.045 : 0)
            .frame(width: size, height: size)
            .background(Look.dash)
            .clipShape(.rect(cornerRadius: size * 0.1))
    }
}
