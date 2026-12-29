import Foundation

/// A made-up reader with scripted answers, for tests and the app's test mode. It never talks to a car.
public actor SimulatedLink: ReaderLink {
    public enum Scene: String, CaseIterable, Sendable {
        case healthy, faults, severalUnits, olderCar, carOff, silent, garbled
    }

    /// Everything that was sent, in order.
    public private(set) var sent: [String] = []
    private let answers: [String: String]
    private var named = false

    /// Answers by question. A question starting with "ATH1 " is used while unit names are switched on.
    public init(answers: [String: String]) { self.answers = answers }

    public init(_ scene: Scene) {
        guard scene != .silent else { self.init(answers: [:]); return }
        self.init(answers: Self.basics.merging(Self.script(scene)) { $1 })
    }

    public func send(_ text: String) async throws -> String {
        sent.append(text)
        if text == "ATH1" { named = true }
        if text == "ATH0" || text == "ATZ" { named = false }
        if answers.isEmpty { return "" }
        return (named ? answers["ATH1 " + text] : nil) ?? answers[text] ?? "?\r\r"
    }

    private static let basics = [
        "ATZ": "ATZ\r\r\rELM327 v1.5\r\r", "ATE0": "ATE0\rOK\r\r", "ATL0": "OK\r\r", "ATS0": "OK\r\r",
        "ATH0": "OK\r\r", "ATH1": "OK\r\r", "ATSP0": "OK\r\r", "ATDPN": "A6\r\r", "ATRV": "14.2V\r\r",
        "0100": "SEARCHING...\r4100BE3FA813\r\r", "0101": "410100076500\r\r",
        "0105": "41057B\r\r", "010C": "410C0B54\r\r", "010D": "410D00\r\r", "012F": "412F99\r\r", "0142": "41423750\r\r",
        "03": "4300\r\r", "07": "4700\r\r", "0A": "4A00\r\r",
    ]

    private static func script(_ scene: Scene) -> [String: String] {
        switch scene {
        case .healthy, .silent: [:]
        case .faults: ["0101": "410181076500\r\r", "03": "43010420\r\r", "07": "47010171\r\r"]
        case .severalUnits: [
            "0100": "4100BE3FA813\r410098180001\r\r",
            "0101": "410184076500\r410103040000\r\r",
            // Two units answer at once, so the lines are mixed.
            "03": "00A\r0:430401710300\r008\r0:430307000741\r1:03010303AAAAAA\r1:0100AAAAAAAAAA\r\r",
            "ATH1 03": "7E8100A430401710300\r7E91008430307000741\r7E82103010303AAAAAA\r7E9210100AAAAAAAAAA\r\r",
            "07": "4700\r47010741\r\r",
            "0A": "4A010171\r4A00\r\r",
        ]
        case .olderCar: [
            "ATDPN": "A3\r\r", "0100": "BUS INIT: ...OK\r4100BE3EB811\r\r", "0101": "410184076500\r\r",
            "03": "43030001710420\r43044200000000\r\r", "07": "47000000000000\r\r", "0A": "NO DATA\r\r",
        ]
        case .carOff:
            ["ATRV": "12.4V\r\r"].merging(["0100", "0101", "0105", "010C", "010D", "012F", "0142", "03", "07", "0A"].map { ($0, "SEARCHING...\rUNABLE TO CONNECT\r\r") }) { $1 }
        case .garbled: ["0101": "4101<DATA ERROR\r\r", "03": "43#1 0\u{1}42\r\r", "0105": "4105\r\r", "010C": "41 0C 1\r\r"]
        }
    }
}
