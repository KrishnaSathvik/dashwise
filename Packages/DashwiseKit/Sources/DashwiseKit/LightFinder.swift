import Foundation

// Finds lit symbols in a photo of a dash and ranks which drawing each one is.
// Same steps, same order as scripts/finder/finder.py, which made and measured the numbers in finder.bin.

/// A picture as rows of red, green, blue, alpha bytes, top row first.
public struct Pixels: Sendable {
    public let width: Int, height: Int
    public let rgba: [UInt8]
    public init(width: Int, height: Int, rgba: [UInt8]) { self.width = width; self.height = height; self.rgba = rgba }
}

/// A place in the picture. All values run from 0 to 1, starting at the top left.
public struct Box: Sendable, Equatable {
    public let x: Double, y: Double, width: Double, height: Double
    public init(x: Double, y: Double, width: Double, height: Double) { self.x = x; self.y = y; self.width = width; self.height = height }
}

public enum LightColor: String, Codable, Sendable, CaseIterable { case red, yellow, green, blue, white }

public struct Guess: Sendable, Equatable {
    /// Key of a drawing in art.json.
    public let art: String
    public let score: Double
    public init(art: String, score: Double) { self.art = art; self.score = score }
}

public enum Certainty: Sendable { case clear, unsure, unreadable }

public struct FoundLight: Sendable, Identifiable {
    public let id: Int
    public let box: Box
    public let color: LightColor
    /// Best first, at most 5.
    public let guesses: [Guess]
    public let certainty: Certainty
    public init(id: Int, box: Box, color: LightColor, guesses: [Guess], certainty: Certainty) {
        self.id = id; self.box = box; self.color = color; self.guesses = guesses; self.certainty = certainty
    }
}

public enum PhotoProblem: Sendable { case tooDark, tooBlurry, tooBright, nothingLit }

public struct PhotoReading: Sendable {
    public let lights: [FoundLight]
    public let problem: PhotoProblem?
    public init(lights: [FoundLight], problem: PhotoProblem?) { self.lights = lights; self.problem = problem }
}

public struct LightFinder: Sendable {
    public enum BadModel: Error { case unreadable }

    private let head: Head
    private let layers: [Layer]

    /// `model` is the content of finder.bin.
    public init(model: Data) throws {
        let bytes = [UInt8](model)
        guard bytes.count > 8, Array(bytes[0..<4]) == Array("DWF1".utf8) else { throw BadModel.unreadable }
        let size = Int(LightFinder.word(bytes, 4))
        guard bytes.count > 8 + size else { throw BadModel.unreadable }
        head = try JSONDecoder().decode(Head.self, from: Data(bytes[8..<(8 + size)]))
        guard head.side == LightFinder.side else { throw BadModel.unreadable }
        var at = 8 + size
        var all: [Layer] = []
        for shape in head.layers {
            let count = shape.out * shape.in * shape.k * shape.k
            guard bytes.count >= at + 8 * shape.out + count else { throw BadModel.unreadable }
            let scale = (0..<shape.out).map { Float(bitPattern: LightFinder.word(bytes, at + 4 * $0)) }
            at += 4 * shape.out
            let bias = (0..<shape.out).map { Float(bitPattern: LightFinder.word(bytes, at + 4 * $0)) }
            at += 4 * shape.out
            let each = count / shape.out
            var weights = [Float](repeating: 0, count: count)
            for i in 0..<count { weights[i] = Float(Int8(bitPattern: bytes[at + i])) * scale[i / each] }
            at += count
            all.append(Layer(shape: shape, weights: weights, bias: bias))
        }
        guard at == bytes.count else { throw BadModel.unreadable }
        layers = all
    }

    /// `only`: the drawings that exist on this car. Pass nil when the car is unknown.
    public func read(_ p: Pixels, only: Set<String>? = nil) -> PhotoReading {
        guard p.width > 8, p.height > 8, p.rgba.count >= p.width * p.height * 4 else { return PhotoReading(lights: [], problem: .nothingLit) }
        let view = View(p)
        let cuts = LightFinder.candidates(view)
        let big = Double(max(view.width, view.height))

        struct Hit { let score: Double, rank: Double; let cut: Cut; let color: LightColor; let guesses: [Guess] }
        var hits: [Hit] = []
        for cut in cuts {
            let odds = classify(LightFinder.crop(view, cut))
            let color = cut.color
            var rest = Double(odds[head.arts.count])
            var guesses: [Guess] = []
            var sum = 0.0
            for (i, art) in head.arts.enumerated() {
                let value = Double(odds[i]) * (head.usual[art]?.contains(color.rawValue) == true ? 1 : head.unusual)
                if let only, !only.contains(art) { rest += value * head.outside } else { guesses.append(Guess(art: art, score: value)); sum += value }
            }
            let total = sum + rest
            guard total > 0, !guesses.isEmpty else { continue }
            let best = guesses.map { Guess(art: $0.art, score: $0.score / total) }
                .sorted { $0.score != $1.score ? $0.score > $1.score : $0.art < $1.art }.prefix(5)
            let score = best[0].score
            let rank = score + 0.10 * min(Double(cut.longest) / big / 0.05, 1)
            hits.append(Hit(score: score, rank: rank, cut: cut, color: color, guesses: best.filter { $0.score >= 0.02 }))
        }
        hits.sort { a, b in a.rank != b.rank ? a.rank > b.rank : a.cut.x0 != b.cut.x0 ? a.cut.x0 < b.cut.x0 : a.cut.y0 < b.cut.y0 }

        var lights: [FoundLight] = []
        var taken: [Cut] = []
        for hit in hits where hit.score >= head.faint && !hit.guesses.isEmpty {
            if taken.contains(where: { hit.cut.covers($0) }) { continue }
            let second = hit.guesses.count > 1 ? hit.guesses[1].score : 0
            // White pictures beside a gauge are not warnings, so they are never called clear.
            let drawn = hit.color == .white && head.usual[hit.guesses[0].art]?.contains("white") != true
            let certainty: Certainty = !drawn && hit.score >= head.clear && hit.score - second >= head.gap && hit.cut.longest >= head.small ? .clear
                : hit.score >= head.unsure ? .unsure : .unreadable
            let w = Double(view.width), h = Double(view.height)
            let box = Box(x: Double(hit.cut.x0) / w, y: Double(hit.cut.y0) / h,
                          width: Double(hit.cut.x1 - hit.cut.x0) / w, height: Double(hit.cut.y1 - hit.cut.y0) / h)
            lights.append(FoundLight(id: lights.count, box: box, color: hit.color, guesses: hit.guesses, certainty: certainty))
            taken.append(hit.cut)
            if lights.count == 24 { break }
        }
        return PhotoReading(lights: lights, problem: problem(view, lights))
    }

    private func problem(_ v: View, _ lights: [FoundLight]) -> PhotoProblem? {
        if lights.contains(where: { $0.certainty != .unreadable }) { return nil }
        var peak: [Float] = []
        var washed = 0
        for y in stride(from: 0, to: v.height, by: 3) {
            for x in stride(from: 0, to: v.width, by: 3) {
                peak.append(v.top[y * v.width + x])
                if v.light[y * v.width + x] > 240 { washed += 1 }
            }
        }
        peak.sort()
        if Double(peak[Int(0.998 * Double(peak.count - 1))]) < head.dark { return .tooDark }
        if Double(washed) / Double(peak.count) > head.white { return .tooBright }
        if LightFinder.sharpness(v) < head.blurry { return .tooBlurry }
        return lights.isEmpty ? .nothingLit : nil
    }

    // MARK: Model

    private struct Head: Decodable, Sendable {
        struct Shape: Decodable, Sendable { let `in`: Int, out: Int, k: Int, stride: Int; let relu: Bool }
        let side: Int
        let arts: [String]
        let usual: [String: [String]]
        let layers: [Shape]
        let temperature: Float
        let unusual, outside, faint, unsure, clear, gap, dark, white, blurry: Double
        let small: Int
    }

    private struct Layer: Sendable { let shape: Head.Shape; let weights: [Float]; let bias: [Float] }

    private static let side = 48

    private static func word(_ b: [UInt8], _ i: Int) -> UInt32 {
        UInt32(b[i]) | UInt32(b[i + 1]) << 8 | UInt32(b[i + 2]) << 16 | UInt32(b[i + 3]) << 24
    }

    /// Chances for every drawing, then for "not a light".
    private func classify(_ picture: [Float]) -> [Float] {
        var x = picture, size = LightFinder.side
        for layer in layers {
            if layer.shape.k == 3 { (x, size) = LightFinder.convolve(x, size, layer) } else { x = LightFinder.dense(x, layer) }
        }
        let top = x.max() ?? 0
        x = x.map { exp(($0 - top) / head.temperature) }
        let sum = x.reduce(0, +)
        return x.map { $0 / sum }
    }

    @inline(__always) private static func eight(_ p: UnsafeBufferPointer<Float>, _ i: Int) -> SIMD8<Float> {
        SIMD8<Float>(p[i], p[i + 1], p[i + 2], p[i + 3], p[i + 4], p[i + 5], p[i + 6], p[i + 7])
    }

    private static func dense(_ input: [Float], _ l: Layer) -> [Float] {
        let n = l.shape.in
        var out = l.bias
        input.withUnsafeBufferPointer { (x: UnsafeBufferPointer<Float>) -> Void in
            l.weights.withUnsafeBufferPointer { (w: UnsafeBufferPointer<Float>) -> Void in
                for o in 0..<l.shape.out {
                    var a = SIMD8<Float>(repeating: 0)
                    var i = 0
                    let row = o * n
                    while i + 8 <= n {
                        a += eight(x, i) * eight(w, row + i)
                        i += 8
                    }
                    var sum = a.sum()
                    while i < n { sum += x[i] * w[row + i]; i += 1 }
                    out[o] += sum
                    if l.shape.relu, out[o] < 0 { out[o] = 0 }
                }
            }
        }
        return out
    }

    /// 3 x 3 filters with a border of zeros.
    private static func convolve(_ input: [Float], _ n: Int, _ l: Layer) -> ([Float], Int) {
        let step = l.shape.stride, m = (n + step - 1) / step, pad = n + 2
        var wide = [Float](repeating: 0, count: l.shape.in * pad * pad)
        for c in 0..<l.shape.in {
            for y in 0..<n {
                let from = (c * n + y) * n, to = (c * pad + y + 1) * pad + 1
                for x in 0..<n { wide[to + x] = input[from + x] }
            }
        }
        var out = [Float](repeating: 0, count: l.shape.out * m * m)
        let ins = l.shape.in, outs = l.shape.out, size = m * m
        out.withUnsafeMutableBufferPointer { outBuffer in
            wide.withUnsafeBufferPointer { wideBuffer in
                l.weights.withUnsafeBufferPointer { weights in
                    guard let to = outBuffer.baseAddress, let from = wideBuffer.baseAddress, let w = weights.baseAddress else { return }
                    for o in 0..<outs {
                        let plane = to + o * size
                        for i in 0..<size { plane[i] = l.bias[o] }
                        for c in 0..<ins {
                            for k in 0..<3 {
                                let f = w + ((o * ins + c) * 3 + k) * 3
                                let w0 = f[0], w1 = f[1], w2 = f[2]
                                for y in 0..<m {
                                    let row = from + (c * pad + y * step + k) * pad, line = plane + y * m
                                    var x = 0
                                    if step == 1 {
                                        while x &+ 4 <= m {
                                            let a = UnsafeRawPointer(row + x).loadUnaligned(as: SIMD4<Float>.self)
                                            let b = UnsafeRawPointer(row + x + 1).loadUnaligned(as: SIMD4<Float>.self)
                                            let d = UnsafeRawPointer(row + x + 2).loadUnaligned(as: SIMD4<Float>.self)
                                            let sum = UnsafeRawPointer(line + x).loadUnaligned(as: SIMD4<Float>.self) + a * w0 + b * w1 + d * w2
                                            UnsafeMutableRawPointer(line + x).storeBytes(of: sum, as: SIMD4<Float>.self)
                                            x &+= 4
                                        }
                                    }
                                    while x < m {
                                        let r = row + x &* step
                                        line[x] += w0 * r[0] + w1 * r[1] + w2 * r[2]
                                        x &+= 1
                                    }
                                }
                            }
                        }
                        if l.shape.relu { for i in 0..<size where plane[i] < 0 { plane[i] = 0 } }
                    }
                }
            }
        }
        return (out, m)
    }

    // MARK: Looking for lit pieces

    /// The photo, made smaller when it is large, as brightness and color strength.
    struct View {
        let width: Int, height: Int
        var red: [Float], green: [Float], blue: [Float]
        /// Brightness, strongest channel, and strongest minus weakest channel.
        var light: [Float], top: [Float], chroma: [Float]

        init(_ p: Pixels) {
            let scale = Double(max(p.width, p.height)) / 1920
            let w = scale <= 1 ? p.width : Int(Double(p.width) / scale), h = scale <= 1 ? p.height : Int(Double(p.height) / scale)
            width = w; height = h
            red = .init(repeating: 0, count: w * h); green = red; blue = red; light = red; top = red; chroma = red
            let across = View.shares(p.width, w), down = View.shares(p.height, h)
            var line = [Float](repeating: 0, count: w * 3)
            p.rgba.withUnsafeBufferPointer { px in
                for y in 0..<h {
                    var i = 0
                    while i < w * 3 { line[i] = 0; i += 1 }
                    for (sy, wy) in down[y] {
                        let row = sy * p.width * 4
                        for x in 0..<w {
                            var r: Float = 0, g: Float = 0, b: Float = 0
                            for (sx, wx) in across[x] {
                                let at = row + sx * 4
                                r += Float(px[at]) * wx; g += Float(px[at + 1]) * wx; b += Float(px[at + 2]) * wx
                            }
                            line[x * 3] += r * wy; line[x * 3 + 1] += g * wy; line[x * 3 + 2] += b * wy
                        }
                    }
                    for x in 0..<w {
                        let r = line[x * 3], g = line[x * 3 + 1], b = line[x * 3 + 2], at = y * w + x
                        let hi = max(r, g, b), lo = min(r, g, b)
                        red[at] = r; green[at] = g; blue[at] = b
                        top[at] = hi; chroma[at] = hi - lo; light[at] = 0.5 * hi + (r + g + b) / 6
                    }
                }
            }
        }

        /// Which old pixels make each new one, and how much each counts.
        private static func shares(_ from: Int, _ to: Int) -> [[(Int, Float)]] {
            let s = Double(from) / Double(to)
            return (0..<to).map { i in
                let a = Double(i) * s, b = min(a + s, Double(from))
                var out: [(Int, Float)] = []
                var k = Int(a)
                while Double(k) < b - 1e-6, k < from {
                    let part = min(b, Double(k + 1)) - max(a, Double(k))
                    if part > 1e-6 { out.append((k, Float(part / (b - a)))) }
                    k += 1
                }
                return out
            }
        }
    }

    /// A rectangle around bright pieces that may be one symbol, with their average color.
    struct Cut {
        var x0: Int, y0: Int, x1: Int, y1: Int, area: Int
        var r: Double, g: Double, b: Double
        var longest: Int { max(x1 - x0, y1 - y0) }
        var shortest: Int { min(x1 - x0, y1 - y0) }
        var color: LightColor { LightFinder.color(r, g, b) }

        func overlap(_ o: Cut) -> Double {
            let w = min(x1, o.x1) - max(x0, o.x0), h = min(y1, o.y1) - max(y0, o.y0)
            return w > 0 && h > 0 ? Double(w * h) : 0
        }
        var size: Double { Double((x1 - x0) * (y1 - y0)) }
        func sameAs(_ o: Cut) -> Bool { let i = overlap(o); return i > 0 && i / (size + o.size - i) > 0.82 }
        func covers(_ o: Cut) -> Bool { overlap(o) > 0.35 * min(size, o.size) }
    }

    static func color(_ r: Double, _ g: Double, _ b: Double) -> LightColor {
        let hi = max(r, g, b), d = hi - min(r, g, b)
        if hi <= 0 || d / hi < 0.28 { return .white }
        var h = hi == r ? (g - b) / d : hi == g ? (b - r) / d + 2 : (r - g) / d + 4
        if h < 0 { h += 6 }
        h *= 60
        return h < 17 || h >= 290 ? .red : h < 72 ? .yellow : h < 172 ? .green : .blue
    }

    static func candidates(_ v: View, limit: Int = 120) -> [Cut] {
        let w = v.width, h = v.height, big = Double(max(w, h))
        // Running totals, so the average around any pixel is quick to get.
        var total = [Double](repeating: 0, count: (w + 1) * (h + 1))
        for y in 0..<h {
            var line = 0.0
            for x in 0..<w { line += Double(v.light[y * w + x]); total[(y + 1) * (w + 1) + x + 1] = total[y * (w + 1) + x + 1] + line }
        }
        var out: [Cut] = []
        var on = [Bool](repeating: false, count: w * h)
        for level in 0..<5 {
            if level < 2 {
                let r = level == 0 ? 12 : 30, times = level == 0 ? 1.30 : 1.45, plus = level == 0 ? 14.0 : 18.0
                for y in 0..<h {
                    let y0 = max(y - r, 0), y1 = min(y + r + 1, h)
                    for x in 0..<w {
                        let x0 = max(x - r, 0), x1 = min(x + r + 1, w)
                        let sum = total[y1 * (w + 1) + x1] - total[y0 * (w + 1) + x1] - total[y1 * (w + 1) + x0] + total[y0 * (w + 1) + x0]
                        on[y * w + x] = Double(v.light[y * w + x]) > sum / Double((y1 - y0) * (x1 - x0)) * times + plus
                    }
                }
            } else {
                let least: Float = level == 2 ? 95 : level == 3 ? 150 : 200
                for i in 0..<(w * h) { on[i] = v.light[i] > least }
            }
            var pieces = parts(v, on)
            if pieces.count > 900 {
                pieces = pieces.enumerated().sorted { $0.element.area != $1.element.area ? $0.element.area > $1.element.area : $0.offset < $1.offset }.prefix(900).map(\.element)
            }
            for gap in [0.03, 0.09, 0.18, 0.34] {
                for cut in group(pieces, gap) where usable(cut, big) && !out.contains(where: { cut.sameAs($0) }) { out.append(cut) }
            }
        }
        func weight(_ c: Cut) -> Double { Double(c.area).squareRoot() * (max(c.r, c.g, c.b) - min(c.r, c.g, c.b) + 40) }
        return Array(out.enumerated().sorted {
            let a = weight($0.element), b = weight($1.element)
            return a != b ? a > b : $0.offset < $1.offset
        }.prefix(limit).map(\.element))
    }

    private static func usable(_ c: Cut, _ big: Double) -> Bool {
        let long = c.longest, short = c.shortest
        if long < 11 || Double(long) > 0.50 * big || short < 5 { return false }
        if Double(long) / Double(short) > 5.2 { return false }
        let fill = Double(c.area) / c.size
        return fill > 0.10 && fill < 0.93
    }

    /// Connected bright pieces that have a color.
    private static func parts(_ v: View, _ on: [Bool]) -> [Cut] {
        let w = v.width, h = v.height, big = Double(max(w, h))
        var label = [Int32](repeating: -1, count: w * h)
        var parent: [Int32] = []
        func root(_ a: Int32) -> Int32 {
            var i = a
            while parent[Int(i)] != i { parent[Int(i)] = parent[Int(parent[Int(i)])]; i = parent[Int(i)] }
            return i
        }
        for y in 0..<h {
            for x in 0..<w where on[y * w + x] {
                let at = y * w + x
                var mine: Int32 = -1
                for side in 0..<4 {
                    var other: Int32 = -1
                    if side == 0 { if x > 0 { other = label[at - 1] } } else if y > 0 {
                        if side == 1 { if x > 0 { other = label[at - w - 1] } } else if side == 2 { other = label[at - w] } else if x + 1 < w { other = label[at - w + 1] }
                    }
                    if other < 0 { continue }
                    let r = root(other)
                    if mine < 0 { mine = r } else if mine != r { let a = min(mine, r), b = max(mine, r); parent[Int(b)] = a; mine = a }
                }
                if mine < 0 { mine = Int32(parent.count); parent.append(mine) }
                label[at] = mine
            }
        }
        struct Sum { var x0 = Int.max, y0 = Int.max, x1 = 0, y1 = 0, area = 0; var weight = 0.0, r = 0.0, g = 0.0, b = 0.0, chroma = 0.0, top = 0.0 }
        var slot = [Int32](repeating: -1, count: parent.count)
        var sums: [Sum] = []
        for y in 0..<h {
            for x in 0..<w {
                let at = y * w + x
                if label[at] < 0 { continue }
                let r = Int(root(label[at]))
                if slot[r] < 0 { slot[r] = Int32(sums.count); sums.append(Sum()) }
                let i = Int(slot[r]), k = Double(v.chroma[at]) + 1
                sums[i].x0 = min(sums[i].x0, x); sums[i].x1 = max(sums[i].x1, x + 1)
                sums[i].y0 = min(sums[i].y0, y); sums[i].y1 = max(sums[i].y1, y + 1)
                sums[i].area += 1; sums[i].weight += k
                sums[i].r += Double(v.red[at]) * k; sums[i].g += Double(v.green[at]) * k; sums[i].b += Double(v.blue[at]) * k
                sums[i].chroma += Double(v.chroma[at]); sums[i].top += Double(v.top[at])
            }
        }
        return sums.compactMap { s in
            if s.area < 3 || Double(max(s.x1 - s.x0, s.y1 - s.y0)) > 0.50 * big { return nil }
            let top = s.top / Double(s.area), chroma = s.chroma / Double(s.area)
            if top < 70 || chroma < 0.20 * top || chroma < 22 { return nil }
            return Cut(x0: s.x0, y0: s.y0, x1: s.x1, y1: s.y1, area: s.area, r: s.r / s.weight, g: s.g / s.weight, b: s.b / s.weight)
        }
    }

    /// Joins pieces of the same color that sit close together, such as a car and the word OFF below it.
    private static func group(_ ps: [Cut], _ gap: Double) -> [Cut] {
        var parent = Array(ps.indices)
        func root(_ a: Int) -> Int {
            var i = a
            while parent[i] != i { parent[i] = parent[parent[i]]; i = parent[i] }
            return i
        }
        let colors = ps.map(\.color)
        let order = ps.indices.sorted { (ps[$0].x0, ps[$0].y0, $0) < (ps[$1].x0, ps[$1].y0, $1) }
        let widest = Double(ps.map(\.longest).max() ?? 0)
        for a in order.indices {
            let i = order[a]
            var b = a + 1
            while b < order.count {
                let j = order[b]
                b += 1
                if Double(ps[j].x0 - ps[i].x1) > gap * widest { break }
                if colors[i] != colors[j] { continue }
                let dx = max(ps[j].x0 - ps[i].x1, ps[i].x0 - ps[j].x1, 0), dy = max(ps[j].y0 - ps[i].y1, ps[i].y0 - ps[j].y1, 0)
                if Double(max(dx, dy)) <= max(gap * Double(max(ps[i].longest, ps[j].longest)), 1) { parent[root(i)] = root(j) }
            }
        }
        var slot: [Int: Int] = [:]
        var out: [Cut] = []
        for i in ps.indices {
            let r = root(i), p = ps[i], k = Double(p.area)
            if let s = slot[r] {
                out[s].x0 = min(out[s].x0, p.x0); out[s].y0 = min(out[s].y0, p.y0)
                out[s].x1 = max(out[s].x1, p.x1); out[s].y1 = max(out[s].y1, p.y1)
                out[s].area += p.area; out[s].r += p.r * k; out[s].g += p.g * k; out[s].b += p.b * k
            } else {
                slot[r] = out.count
                out.append(Cut(x0: p.x0, y0: p.y0, x1: p.x1, y1: p.y1, area: p.area, r: p.r * k, g: p.g * k, b: p.b * k))
            }
        }
        for s in out.indices { let k = Double(out[s].area); out[s].r /= k; out[s].g /= k; out[s].b /= k }
        return out
    }

    /// A square cut around the candidate, 48 x 48, stretched so the darkest is 0 and the brightest is 1.
    static func crop(_ v: View, _ c: Cut) -> [Float] {
        let n = side, s = Double(c.longest) * 1.22, step = s / Double(n), k = max(1, Int((step - 0.25).rounded(.up)))
        let cx = Double(c.x0 + c.x1) / 2, cy = Double(c.y0 + c.y1) / 2
        func places(_ middle: Double, _ limit: Int) -> [(Int, Float)] {
            (0..<(n * k)).map { i in
                let p = min(max(middle - s / 2 + (Double(i) + 0.5) / Double(k) * step - 0.5, 0), Double(limit) - 1.001)
                return (Int(p), Float(p - Double(Int(p))))
            }
        }
        let xs = places(cx, v.width), ys = places(cy, v.height)
        var out = [Float](repeating: 0, count: n * n)
        for (j, (y, fy)) in ys.enumerated() {
            let a = y * v.width, b = a + v.width, to = j / k * n
            for (i, (x, fx)) in xs.enumerated() {
                let up = v.light[a + x] * (1 - fx) + v.light[a + x + 1] * fx, down = v.light[b + x] * (1 - fx) + v.light[b + x + 1] * fx
                out[to + i / k] += up * (1 - fy) + down * fy
            }
        }
        let share = 1 / Float(k * k)
        for i in out.indices { out[i] *= share }
        let sorted = out.sorted()
        let lo = sorted[Int(0.10 * Double(n * n))], hi = sorted[Int(0.98 * Double(n * n))], range = max(hi - lo, 8)
        return out.map { min(max(($0 - lo) / range, 0), 1) }
    }

    /// How steep the steepest edges are, compared with how much light and dark there is. Near 0 when blurred.
    static func sharpness(_ v: View) -> Double {
        var edges: [Float] = [], values: [Float] = []
        for y in stride(from: 0, to: v.height, by: 2) {
            for x in stride(from: 0, to: v.width - 2, by: 2) { edges.append(abs(v.light[y * v.width + x + 2] - v.light[y * v.width + x]) / 2) }
            for x in stride(from: 0, to: v.width, by: 2) { values.append(v.light[y * v.width + x]) }
        }
        edges.sort(); values.sort()
        func at(_ list: [Float], _ share: Double) -> Double { Double(list[Int(share * Double(list.count - 1))]) }
        return at(edges, 0.9985) / max(at(values, 0.9985) - at(values, 0.5), 12)
    }
}
