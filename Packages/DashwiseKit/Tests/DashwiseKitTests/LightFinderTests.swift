import Foundation
import Testing
@testable import DashwiseKit

/// The answers were worked out by scripts/finder/finder.py. Swift has to come to the same ones.
struct LightFinderTests {
    struct Answer: Decodable {
        struct Light: Decodable { let box: [Double]; let color: LightColor; let art: String; let score: Double; let certainty: String }
        let file: String
        let times: Int
        let problem: String?
        let lights: [Light]
    }

    static let fixtures = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "Fixtures")
    static let content = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../Dashwise/Resources/Content").standardized
    static func finder() throws -> LightFinder { try LightFinder(model: Data(contentsOf: content.appending(path: "finder.bin"))) }

    static func picture(_ file: String, times: Int = 1) throws -> Pixels {
        let d = [UInt8](try Data(contentsOf: fixtures.appending(path: file + ".rgb")))
        func number(_ i: Int) -> Int { Int(d[i]) | Int(d[i + 1]) << 8 | Int(d[i + 2]) << 16 }
        let w = number(0), h = number(4)
        var rgba: [UInt8] = []
        rgba.reserveCapacity(w * h * times * times * 4)
        for y in 0..<(h * times) {
            for x in 0..<(w * times) {
                let at = 8 + ((y / times) * w + x / times) * 3
                rgba.append(d[at]); rgba.append(d[at + 1]); rgba.append(d[at + 2]); rgba.append(255)
            }
        }
        return Pixels(width: w * times, height: h * times, rgba: rgba)
    }

    @Test func sameAnswersAsPython() throws {
        let finder = try Self.finder()
        let answers = try JSONDecoder().decode([String: Answer].self, from: Data(contentsOf: Self.fixtures.appending(path: "answers.json")))
        #expect(answers.count >= 4)
        for (name, want) in answers {
            let got = finder.read(try Self.picture(want.file, times: want.times))
            #expect(got.problem.map { "\($0)" } == want.problem, "\(name)")
            #expect(got.lights.map { $0.guesses[0].art } == want.lights.map(\.art), "\(name)")
            for (a, b) in zip(got.lights, want.lights) {
                #expect(a.color == b.color, "\(name) \(b.art)")
                #expect("\(a.certainty)" == b.certainty, "\(name) \(b.art)")
                #expect(abs(a.guesses[0].score - b.score) < 0.03, "\(name) \(b.art): \(a.guesses[0].score) and \(b.score)")
                for (p, q) in zip([a.box.x, a.box.y, a.box.width, a.box.height], b.box) { #expect(abs(p - q) < 0.01, "\(name) \(b.art)") }
            }
        }
    }

    @Test func leavesOutWhatTheCarDoesNotHave() throws {
        let got = try Self.finder().read(try Self.picture("strip"), only: ["tire", "charge"])
        for light in got.lights { #expect(light.guesses.allSatisfy { ["tire", "charge"].contains($0.art) }) }
        #expect(!got.lights.contains { $0.certainty == .clear && $0.guesses[0].art == "charge" })
    }

    @Test func knowsOnlyDrawingsWeHave() throws {
        struct Art: Decodable { let d: String? }
        let art = try JSONDecoder().decode([String: Art].self, from: Data(contentsOf: Self.content.appending(path: "art.json")))
        for light in try Self.finder().read(try Self.picture("made")).lights {
            for guess in light.guesses { #expect(art[guess.art]?.d != nil, "\(guess.art)") }
            #expect(light.guesses.count <= 5)
        }
    }

    @Test func refusesABrokenModel() {
        #expect(throws: (any Error).self) { try LightFinder(model: Data([1, 2, 3])) }
        #expect(throws: (any Error).self) { try LightFinder(model: Data("DWF1\u{4}\u{0}\u{0}\u{0}{}  ".utf8)) }
    }

    @Test func emptyPictures() throws {
        let finder = try Self.finder()
        #expect(finder.read(Pixels(width: 0, height: 0, rgba: [])).problem == .nothingLit)
        #expect(finder.read(Pixels(width: 100, height: 60, rgba: [UInt8](repeating: 0, count: 24000))).problem == .tooDark)
    }

    @Test func isQuickEnough() throws {
        let finder = try Self.finder(), picture = try Self.picture("strip", times: 5)
        let start = Date()
        _ = finder.read(picture)
        let seconds = Date().timeIntervalSince(start)
        print("LightFinder: \(picture.width) x \(picture.height) in \(seconds) s")
        #expect(seconds < 20)
    }
}
