import DashwiseKit
import SwiftUI

/// Our own drawing of a dash: engine speed left, road speed right, temperature and fuel inside them, a screen in the middle.
/// Everything is laid out on a board of 1000 by 460.
struct Cluster: View {
    var speed = 0.0
    var rpm = 0.8
    var temp: Double? = 0.42
    var fuel: Double? = 0.62
    var chosen: String? = nil
    var hasStrip = true
    var hasInsets = true
    var fuelMarks = ("E", "F")
    static let ratio: CGFloat = 460.0 / 1000

    var body: some View {
        Canvas(rendersAsynchronously: false) { c, size in
            c.scaleBy(x: size.width / 1000, y: size.width / 1000)
            draw(&c)
        }
        .aspectRatio(1000.0 / 460, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func at(_ cx: Double, _ cy: Double, _ r: Double, _ a: Double) -> CGPoint {
        let t = a * .pi / 180
        return CGPoint(x: cx + r * sin(t), y: cy - r * cos(t))
    }
    private func arc(_ cx: Double, _ cy: Double, _ r: Double, _ a: Double, _ b: Double) -> Path {
        var p = Path()
        let steps = max(8, Int(abs(b - a) / 3))
        for i in 0...steps {
            let q = at(cx, cy, r, a + (b - a) * Double(i) / Double(steps))
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        return p
    }
    private func tick(_ c: GraphicsContext, _ cx: Double, _ cy: Double, _ r1: Double, _ r2: Double, _ a: Double, _ w: Double) {
        var p = Path(); p.move(to: at(cx, cy, r1, a)); p.addLine(to: at(cx, cy, r2, a))
        c.stroke(p, with: .color(.white), lineWidth: w)
    }
    private func needle(_ c: GraphicsContext, _ cx: Double, _ cy: Double, _ length: Double, _ a: Double, _ w: Double, _ hub: Double) {
        let tip = at(cx, cy, length, a)
        var p = Path()
        p.move(to: at(cx, cy, w / 2, a - 90)); p.addLine(to: at(tip.x, tip.y, w / 5, a - 90)); p.addLine(to: at(tip.x, tip.y, w / 5, a + 90)); p.addLine(to: at(cx, cy, w / 2, a + 90)); p.closeSubpath()
        c.fill(p, with: .color(.white))
        let circle = Path(ellipseIn: CGRect(x: cx - hub, y: cy - hub, width: hub * 2, height: hub * 2))
        c.fill(circle, with: .color(Color(hex: 0x1B1B1F))); c.stroke(circle, with: .color(Color(hex: 0x3C3D44)), lineWidth: 1.5)
    }
    private func words(_ c: GraphicsContext, _ s: String, _ p: CGPoint, _ size: CGFloat, _ weight: CGFloat, _ color: Color = .white) {
        c.draw(Text(s).font(Archivo.fixed(size, weight, 116)).foregroundStyle(color), at: p)
    }
    /// The part being explained is bright, the rest steps back but stays readable.
    private func layer(_ c: GraphicsContext, _ part: String, _ body: (inout GraphicsContext) -> Void) {
        var copy = c
        if let chosen, chosen != part { copy.opacity = 0.8 }
        body(&copy)
    }

    private func draw(_ c: inout GraphicsContext) {
        let r = 172.0, from = -122.0, to = 122.0
        let left = (190.0, 262.0), right = (810.0, 262.0)
        layer(c, "screen") { c in
            var p = Path()
            p.move(to: CGPoint(x: 300, y: 92)); p.addLine(to: CGPoint(x: 700, y: 92)); p.addLine(to: CGPoint(x: 742, y: 134))
            p.addQuadCurve(to: CGPoint(x: 742, y: 388), control: CGPoint(x: 580, y: 262)); p.addLine(to: CGPoint(x: 722, y: 412)); p.addLine(to: CGPoint(x: 278, y: 412)); p.addLine(to: CGPoint(x: 258, y: 388))
            p.addQuadCurve(to: CGPoint(x: 258, y: 134), control: CGPoint(x: 420, y: 262)); p.closeSubpath()
            c.fill(p, with: .color(Color(hex: 0x101014))); c.stroke(p, with: .color(Color(hex: 0x44464D)), lineWidth: 2)
        }
        if hasStrip {
            layer(c, "strip") { c in
                var p = Path()
                p.addLines([CGPoint(x: 286, y: 18), CGPoint(x: 714, y: 18), CGPoint(x: 748, y: 62), CGPoint(x: 738, y: 78), CGPoint(x: 262, y: 78), CGPoint(x: 252, y: 62)]); p.closeSubpath()
                c.fill(p, with: .color(Color(hex: 0x111114))); c.stroke(p, with: .color(Color(hex: 0x44464D)), lineWidth: 2)
            }
        }
        for (center, part) in [(left, "rpm"), (right, "speed")] {
            layer(c, part) { c in
                let (cx, cy) = center
                let big = Path(ellipseIn: CGRect(x: cx - r - 9, y: cy - r - 9, width: 2 * r + 18, height: 2 * r + 18))
                c.fill(big, with: .radialGradient(Gradient(colors: [Color(hex: 0x1F1F24), Color(hex: 0x09090B)]), center: CGPoint(x: cx, y: cy - 28), startRadius: 0, endRadius: 210))
                c.stroke(big, with: .linearGradient(Gradient(colors: [Color(hex: 0xE9EAEE), Color(hex: 0x6B6D75), Color(hex: 0xB9BBC3)]), startPoint: CGPoint(x: cx, y: cy - r), endPoint: CGPoint(x: cx, y: cy + r)), lineWidth: 5)
                let count = part == "rpm" ? 32 : 36
                for i in 0...count {
                    let a = from + (to - from) * Double(i) / Double(count)
                    tick(c, cx, cy, r - 3, i % 4 == 0 ? r - 25 : r - 14, a, i % 4 == 0 ? 5 : 2.4)
                }
                if part == "rpm" {
                    for i in 0...8 { words(c, "\(i)", at(cx, cy, r - 45, from + (to - from) * Double(i) / 8), 25, 640) }
                    c.stroke(arc(cx, cy, r + 1, from + (to - from) * 25.2 / 32, to), with: .color(Look.zone), lineWidth: 7)
                    words(c, "\u{00D7}1000", CGPoint(x: cx, y: cy - 82), 13, 560, Color(hex: 0x9B9DA6))
                    needle(c, cx, cy, r - 14, from + (to - from) * rpm / 8, 11, 23)
                } else {
                    for i in 0...9 { words(c, "\(i * 20)", at(cx, cy, i > 4 ? r - 58 : r - 50, from + (to - from) * Double(i) / 9), 24, 640) }
                    words(c, "MPH", CGPoint(x: cx, y: cy - 82), 13, 560, Color(hex: 0x9B9DA6))
                    needle(c, cx, cy, r - 14, from + (to - from) * speed / 180, 11, 23)
                }
            }
        }
        if hasInsets {
            if let temp { inset(c, 190, 350, temp, "C", "H", "temp", hotSide: true) }
            if let fuel { inset(c, 810, 350, fuel, fuelMarks.0, fuelMarks.1, "fuel", hotSide: false) }
        }
    }

    private func inset(_ c: GraphicsContext, _ cx: Double, _ cy: Double, _ v: Double, _ l: String, _ h: String, _ part: String, hotSide: Bool) {
        layer(c, part) { c in
            c.stroke(arc(cx, cy, 58, 232, 128), with: .color(.white), lineWidth: 3.5)
            for i in 0...4 { tick(c, cx, cy, 60, i % 2 == 1 ? 51 : 45, 232 - 26 * Double(i), i % 2 == 1 ? 2.5 : 4) }
            c.stroke(hotSide ? arc(cx, cy, 58, 146, 128) : arc(cx, cy, 58, 232, 218), with: .color(Look.zone), lineWidth: 7)
            words(c, l, CGPoint(x: cx - 62, y: cy + 8), 18, 700); words(c, h, CGPoint(x: cx + 62, y: cy + 8), 18, 700)
            needle(c, cx, cy, 50, 232 - 104 * v, 7, 13)
        }
    }
}

/// The dash of a car that only has a touchscreen.
struct TouchDash: View {
    var chosen: String? = nil
    static let ratio: CGFloat = 460.0 / 1000
    var body: some View {
        Canvas { c, size in
            c.scaleBy(x: size.width / 1000, y: size.width / 1000)
            let frame = Path(roundedRect: CGRect(x: 70, y: 20, width: 860, height: 420), cornerRadius: 34)
            c.fill(frame, with: .color(Color(hex: 0x111114))); c.stroke(frame, with: .linearGradient(Gradient(colors: [Color(hex: 0xE9EAEE), Color(hex: 0x6B6D75), Color(hex: 0xB9BBC3)]), startPoint: CGPoint(x: 0, y: 20), endPoint: CGPoint(x: 0, y: 440)), lineWidth: 5)
            func shade(_ part: String) -> Double { chosen == nil || chosen == part ? 1 : 0.8 }
            c.stroke(Path { $0.move(to: CGPoint(x: 400, y: 24)); $0.addLine(to: CGPoint(x: 400, y: 436)) }, with: .color(Color(hex: 0x33343A)), lineWidth: 2)
            c.draw(Text("65").font(Archivo.fixed(92, 640, 110)).foregroundStyle(.white.opacity(shade("speed"))), at: CGPoint(x: 172, y: 172))
            c.draw(Text("MPH").font(Archivo.fixed(18, 600, 115)).foregroundStyle(Color(hex: 0x9B9DA6)), at: CGPoint(x: 172, y: 232))
            c.stroke(Path { $0.move(to: CGPoint(x: 104, y: 288)); $0.addLine(to: CGPoint(x: 366, y: 288)) }, with: .color(.white.opacity(0.25 * shade("power"))), lineWidth: 7)
            c.stroke(Path { $0.move(to: CGPoint(x: 235, y: 288)); $0.addLine(to: CGPoint(x: 318, y: 288)) }, with: .color(.white.opacity(shade("power"))), lineWidth: 7)
            let cell = Path(roundedRect: CGRect(x: 258, y: 150, width: 70, height: 32), cornerRadius: 6)
            c.stroke(cell, with: .color(.white.opacity(shade("battery"))), lineWidth: 3)
            c.fill(Path(CGRect(x: 263, y: 155, width: 42, height: 22)), with: .color(.white.opacity(shade("battery"))))
            c.fill(Path(CGRect(x: 330, y: 159, width: 5, height: 14)), with: .color(.white.opacity(shade("battery"))))
            c.draw(Text("212 mi").font(Archivo.fixed(22, 640, 108)).foregroundStyle(.white.opacity(shade("battery"))), at: CGPoint(x: 296, y: 205))
            for i in 0..<4 { // an empty map
                c.stroke(Path { $0.move(to: CGPoint(x: 404, y: 90 + 96 * Double(i))); $0.addCurve(to: CGPoint(x: 926, y: 60 + 100 * Double(i)), control1: CGPoint(x: 560, y: 40 + 130 * Double(i)), control2: CGPoint(x: 720, y: 150 + 70 * Double(i))) }, with: .color(Color(hex: 0x24252A)), lineWidth: 9)
            }
        }
        .aspectRatio(1000.0 / 460, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
