import Foundation
import Testing
@testable import DashwiseKit

private func reading(_ answers: [String: String]) async throws -> (SimulatedLink, CarReader) {
    let basics = ["ATZ": "ELM327 v2.1\r\r", "ATE0": "OK\r", "ATL0": "OK\r", "ATS0": "OK\r", "ATH0": "OK\r", "ATH1": "OK\r", "ATSP0": "OK\r", "ATDPN": "A6\r", "0100": "4100BE3FA813\r"]
    let link = SimulatedLink(answers: basics.merging(answers) { $1 })
    let reader = CarReader(link: link)
    _ = try await reader.connect()
    return (link, reader)
}

private func names(_ codes: [FaultCode]) -> [String] { codes.map(\.code) }

// MARK: Whole visits with the made-up reader

@Test func healthyCar() async throws {
    let link = SimulatedLink(.healthy), reader = CarReader(link: link)
    #expect(try await reader.connect() == ReaderInfo(name: "ELM327 v1.5", newerFormat: true))
    #expect(await link.sent == ["ATZ", "ATE0", "ATL0", "ATS0", "ATH0", "ATSP0", "0100", "ATDPN"])
    #expect(try await reader.faults() == FaultReading(checkEngineOn: false, stored: [], pending: [], permanent: [], unread: []))
    let live = try await reader.live()
    #expect(live == LiveReading(batteryVolts: 14.2, coolantCelsius: 83, rpm: 725, speedKmh: 0, fuelPercent: 60))
    #expect(live.coolantFahrenheit == 181)
    #expect(live.speedMph == 0)
}

@Test func storedAndPending() async throws {
    let reader = CarReader(link: SimulatedLink(.faults))
    _ = try await reader.connect()
    let faults = try await reader.faults()
    #expect(faults.checkEngineOn == true)
    #expect(names(faults.stored) == ["P0420"])
    #expect(names(faults.pending) == ["P0171"])
    #expect(faults.permanent.isEmpty && faults.unread.isEmpty)
}

@Test func severalUnitsMixed() async throws {
    let link = SimulatedLink(.severalUnits), reader = CarReader(link: link)
    _ = try await reader.connect()
    let faults = try await reader.faults()
    #expect(names(faults.stored) == ["P0171", "P0300", "P0301", "P0303", "P0700", "P0741", "P0100"])
    #expect(names(faults.pending) == ["P0741"])
    #expect(names(faults.permanent) == ["P0171"])
    #expect(await link.sent.contains("ATH1"))
    #expect(await link.sent.last == "0A")
}

@Test func olderCar() async throws {
    let reader = CarReader(link: SimulatedLink(.olderCar))
    #expect(try await reader.connect().newerFormat == false)
    let faults = try await reader.faults()
    #expect(names(faults.stored) == ["P0300", "P0171", "P0420", "P0442"])
    #expect(faults.pending.isEmpty)
    #expect(faults.unread == [.permanent])
}

@Test func carOff() async throws {
    let reader = CarReader(link: SimulatedLink(.carOff))
    await #expect(throws: ReaderProblem.carNotOn) { try await reader.connect() }
    await #expect(throws: ReaderProblem.carNotOn) { try await reader.faults() }
    #expect(try await reader.live() == LiveReading(batteryVolts: 12.4))
}

@Test func silentReader() async throws {
    let reader = CarReader(link: SimulatedLink(.silent))
    await #expect(throws: ReaderProblem.noAnswer) { try await reader.connect() }
    await #expect(throws: ReaderProblem.noAnswer) { try await reader.faults() }
    await #expect(throws: ReaderProblem.noAnswer) { try await reader.live() }
}

@Test func garbledAnswersAreNeverUsed() async throws {
    let link = SimulatedLink(.garbled), reader = CarReader(link: link)
    _ = try await reader.connect()
    await #expect(throws: ReaderProblem.garbled) { try await reader.faults() }
    #expect(await link.sent.filter { $0 == "0101" }.count == 2)
    let live = try await reader.live()
    #expect(live.coolantCelsius == nil && live.rpm == nil)
    #expect(live.speedKmh == 0)
}

@Test func onlyReads() async throws {
    let allowed = Set(CarReader.Question.allCases.map(\.rawValue))
    #expect(allowed.allSatisfy { $0.hasPrefix("AT") || $0.hasPrefix("01") || ["03", "07", "0A"].contains($0) })
    for scene in SimulatedLink.Scene.allCases {
        let link = SimulatedLink(scene), reader = CarReader(link: link)
        _ = try? await reader.connect()
        _ = try? await reader.faults()
        _ = try? await reader.live()
        #expect(await link.sent.allSatisfy(allowed.contains))
    }
}

@Test func oneQuestionAtATime() async throws {
    actor SlowLink: ReaderLink {
        let inner = SimulatedLink(.faults)
        var busy = false, overlaps = 0
        func send(_ text: String) async throws -> String {
            if busy { overlaps += 1 }
            busy = true
            try await Task.sleep(for: .milliseconds(2))
            let answer = try await inner.send(text)
            busy = false
            return answer
        }
    }
    let link = SlowLink(), reader = CarReader(link: link)
    async let info = reader.connect()
    async let faults = reader.faults()
    async let live = reader.live()
    _ = try await (info, faults, live)
    #expect(await link.overlaps == 0)
}

@Test func notAReader() async throws {
    let reader = CarReader(link: SimulatedLink(answers: ["ATZ": "HELLO\r", "ATE0": "ERR\r"]))
    await #expect(throws: ReaderProblem.notSupported) { try await reader.connect() }
}

// MARK: Awkward answers

@Test func countSaysMoreThanTheList() async throws {
    let (_, reader) = try await reading(["0101": "410181076500\r", "03": "4300\r", "07": "NO DATA\r", "0A": "7F0A11\r"])
    let faults = try await reader.faults()
    #expect(faults.checkEngineOn == true && faults.stored.isEmpty)
    #expect(faults.unread == [.stored, .pending, .permanent])
}

@Test func quietOlderCarWithNoFaults() async throws {
    let (_, reader) = try await reading(["ATDPN": "3\r", "0101": "410100076500\r", "03": "NO DATA\r", "07": "NO DATA\r"])
    let faults = try await reader.faults()
    #expect(faults.checkEngineOn == false)
    #expect(faults.unread == [.pending, .permanent])
}

@Test func nothingButNoData() async throws {
    let (_, reader) = try await reading(["0101": "NO DATA\r", "03": "NO DATA\r", "07": "NO DATA\r", "0A": "NO DATA\r"])
    await #expect(throws: ReaderProblem.carNotOn) { try await reader.faults() }
}

@Test func voltageFromTheCarWhenTheReaderCantMeasure() async throws {
    let (_, reader) = try await reading(["ATRV": "?\r", "0142": "41423750\r", "010D": "410D64\r"])
    let live = try await reader.live()
    #expect(live.batteryVolts == 14.16)
    #expect(live.speedKmh == 100 && live.speedMph == 62)
    #expect(live.rpm == nil && live.coolantCelsius == nil && live.fuelPercent == nil)
}

@Test(arguments: [
    ("0101\r41 01 81 07 65 00\r\r>", [[0x41, 0x01, 0x81, 0x07, 0x65, 0x00]]),        // echo and spaces
    ("SEARCHING...410181076500\r", [[0x41, 0x01, 0x81, 0x07, 0x65, 0x00]]),            // glued to the notice
    ("BUS INIT: OK\r410181076500\r", [[0x41, 0x01, 0x81, 0x07, 0x65, 0x00]]),
    ("7F0178\r410181076500\r", [[0x41, 0x01, 0x81, 0x07, 0x65, 0x00]]),                // "wait" first
    ("NO DATA\r", []),
] as [(String, [[UInt8]])])
func readsAnswers(text: String, expected: [[UInt8]]) throws {
    #expect(try ReaderText.messages(in: text, to: "0101") == expected)
}

@Test(arguments: [
    ("UNABLE TO CONNECT\r", ReaderProblem.carNotOn), ("BUS INIT: ...ERROR\r", .carNotOn), ("?\r", .notSupported),
    ("7F0112\r", .notSupported), ("7F0178\r", .garbled), ("STOPPED\r", .garbled), ("CAN ERROR\r", .garbled), ("BUFFER FULL\r", .garbled),
    ("410181076500<RX ERROR\r", .garbled), ("41018107650\r", .garbled), ("4300\r", .garbled), ("\r\r>", .noAnswer),
])
func refusesAnswers(text: String, problem: ReaderProblem) {
    #expect(throws: problem) { try ReaderText.messages(in: text, to: "0101") }
}

@Test func longAnswers() throws {
    let one = try ReaderText.messages(in: "00A\r0: 43 04 01 33 04 20\r1: 03 00 01 71 00 00 00\r", to: "03")
    #expect(one == [[0x43, 4, 1, 0x33, 4, 0x20, 3, 0, 1, 0x71]])
    let inOrder = try ReaderText.messages(in: "008\r0:430301330420\r1:0300AAAAAAAAAA\r008\r0:430307000741\r1:0100AAAAAAAAAA\r4300\r", to: "03")
    #expect(inOrder.count == 3)
    #expect(throws: ReaderProblem.garbled) { try ReaderText.messages(in: "00A\r0:430401330420\r", to: "03") }                      // a line is missing
    #expect(throws: ReaderProblem.garbled) { try ReaderText.messages(in: "00A\r0:430401330420\r2:03000171000000\r", to: "03") }  // wrong order
    #expect(throws: ReaderText.Tangled.self) { try ReaderText.messages(in: "00A\r00A\r0:430401330420\r0:430401330420\r", to: "03") }
}

@Test func longerThanSixteenLines() throws {
    let size = 2 + 60 * 2   // 60 codes
    let body: [UInt8] = [0x43, 60] + Array([[UInt8]](repeating: [0x01, 0x71], count: 60).joined())
    var text = String(format: "%03X\r0:", size), rest = body[...]
    text += rest.prefix(6).map { String(format: "%02X", $0) }.joined() + "\r"
    rest = rest.dropFirst(6)
    var part = 1
    while !rest.isEmpty {
        text += String(part % 16, radix: 16, uppercase: true) + ":" + rest.prefix(7).map { String(format: "%02X", $0) }.joined() + "\r"
        rest = rest.dropFirst(7)
        part += 1
    }
    #expect(try ReaderText.messages(in: text, to: "03") == [body])
}

@Test func namedAnswersWithLongNames() throws {
    let text = "18DAF110100A430401710300\r18DAF1102103010303AAAAAA\r18DAF118024300AAAAAAAAAA\r"
    let all = try ReaderText.messages(in: text, to: "03", named: true)
    #expect(Set(all) == [[0x43, 4, 1, 0x71, 3, 0, 3, 1, 3, 3], [0x43, 0]])
    #expect(throws: ReaderProblem.garbled) { try ReaderText.messages(in: "7E8100A430401710300\r", to: "03", named: true) }
}

@Test func codeLists() throws {
    #expect(names(try ReaderText.codes(in: [1, 0x04, 0x20, 0, 0, 0], newerFormat: true)) == ["P0420"])
    #expect(names(try ReaderText.codes(in: [1, 0x04, 0x20, 0, 0, 0], newerFormat: false)) == ["P0104", "P2000"])
    // The same bytes with an unknown format could be either, so nothing is claimed.
    #expect(throws: ReaderProblem.garbled) { try ReaderText.codes(in: [1, 0x04, 0x20, 0, 0, 0], newerFormat: nil) }
    #expect(names(try ReaderText.codes(in: [1, 0x33, 0, 0, 0, 0], newerFormat: false)) == ["P0133"])
    #expect(names(try ReaderText.codes(in: [2, 0x04, 0x20, 0x01, 0x71], newerFormat: nil)) == ["P0420", "P0171"])
    #expect(try ReaderText.codes(in: [0, 0, 0, 0, 0, 0], newerFormat: nil).isEmpty)
    #expect(throws: ReaderProblem.garbled) { try ReaderText.codes(in: [3, 0x04, 0x20], newerFormat: true) }
}

@Test func readerSettings() {
    #expect(ReaderText.newerFormat(["A6"]) == true)
    #expect(ReaderText.newerFormat(["5"]) == false)
    #expect(ReaderText.newerFormat(["A0"]) == nil)
    #expect(ReaderText.newerFormat(["?"]) == nil)
    #expect(ReaderText.volts(["12.6V"]) == 12.6)
    #expect(ReaderText.volts(["12.6"]) == 12.6)
    #expect(ReaderText.volts(["0.0V"]) == nil)
    #expect(ReaderText.volts(["?"]) == nil)
}

// MARK: Codes

@Test func codesFromBytes() {
    #expect(FaultCode(0x04, 0x20)?.code == "P0420")
    #expect(FaultCode(0x40, 0x35)?.code == "C0035")
    #expect(FaultCode(0x92, 0x34)?.code == "B1234")
    #expect(FaultCode(0xC1, 0x00)?.code == "U0100")
    #expect(FaultCode(0x2A, 0xBC)?.code == "P2ABC")
    #expect(FaultCode(0, 0) == nil)
    #expect(FaultCode(" p0420 ")?.code == "P0420")
    for bad in ["", "P042", "X0420", "P4420", "P04G0", "P0000", "P04200"] { #expect(FaultCode(bad) == nil) }
}

@Test func whatACodeSaysByItself() throws {
    func code(_ text: String) throws -> FaultCode { try #require(FaultCode(text)) }
    #expect(try ["P0420", "P2ABC", "P3400", "U0100", "U3017", "C0035"].allSatisfy { try !code($0).isMakerSpecific })
    #expect(try ["P1300", "P3012", "U1008", "B1234", "C1201"].allSatisfy { try code($0).isMakerSpecific })
    #expect(try code("C0035").area == "Brakes, steering or suspension")
    #expect(try code("U0100").area.contains("computers"))
    #expect(try code("P0420").related == "engine")
    #expect(try code("P0524").related == "oil")
    #expect(try code("C0035").related == "abs")
    #expect(try code("P1300").related == nil)
    #expect(try code("U0100").related == nil)
}

@Test func theCodeList() throws {
    let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../..").standardized
    let data = try Data(contentsOf: root.appending(path: "Dashwise/Resources/Content/codes.json"))
    let book = try CodeBook(data: data)
    let raw = try #require(try JSONSerialization.jsonObject(with: data) as? [String: [[String: String]]])
    #expect(raw["codes"]?.count == book.all.count, "a code is listed twice")
    #expect(book.all.count >= 40)
    let jargon = ["sensor circuit", "bank", "catalyst", "catalytic", "evap", "misfire", "lean", "rich", "module", "ecm", "pcm", "o2", "oxygen", "throttle", "camshaft", "crankshaft"]
    for entry in book.all {
        #expect(entry.meaning.split(separator: " ").count <= 12, "\(entry.code.code) is too long")
        #expect(!jargon.contains { " \(entry.meaning.plain) ".contains(" \($0) ") }, "\(entry.code.code) has jargon")
        #expect(!entry.meaning.contains { "\u{2014};!".contains($0) })
        #expect(entry.source.host() == "static.nhtsa.gov")
        #expect(!entry.official.isEmpty && !entry.code.isMakerSpecific)
    }
    #expect(book[try #require(FaultCode("P0457"))]?.meaning.contains("fuel cap") == true)
    #expect(book[try #require(FaultCode("P1300"))] == nil)
}
