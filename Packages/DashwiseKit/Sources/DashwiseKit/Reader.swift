import Foundation

/// One line to the plug-in reader, everything it answers up to the ">" prompt.
/// Return an empty text or throw when nothing comes back in time.
public protocol ReaderLink: Sendable {
    func send(_ text: String) async throws -> String
}

public enum ReaderProblem: Error, Equatable, Sendable {
    /// The reader itself stays silent.
    case noAnswer
    /// The reader works, but the car doesn't answer it. Usually the car is off.
    case carNotOn
    /// The reader or the car doesn't know this question.
    case notSupported
    /// Something came back that can't be trusted.
    case garbled
}

public struct ReaderInfo: Equatable, Sendable {
    /// What the reader calls itself, such as "ELM327 v1.5".
    public let name: String?
    /// True for the format cars use since 2008, false for older ones, nil if the reader won't say.
    public let newerFormat: Bool?
}

public struct FaultReading: Equatable, Sendable {
    public enum Part: Hashable, Sendable { case stored, pending, permanent }
    public let checkEngineOn: Bool?
    public let stored: [FaultCode]
    public let pending: [FaultCode]
    public let permanent: [FaultCode]
    /// Lists the car didn't give. An empty list named here means "unknown", not "no faults".
    public let unread: Set<Part>
}

public struct LiveReading: Equatable, Sendable {
    public var batteryVolts: Double?
    public var coolantCelsius: Int?
    public var rpm: Int?
    public var speedKmh: Int?
    public var fuelPercent: Int?
    public var coolantFahrenheit: Int? { coolantCelsius.map { Int((Double($0) * 9 / 5 + 32).rounded()) } }
    public var speedMph: Int? { speedKmh.map { Int((Double($0) / 1.609344).rounded()) } }

    public init(batteryVolts: Double? = nil, coolantCelsius: Int? = nil, rpm: Int? = nil, speedKmh: Int? = nil, fuelPercent: Int? = nil) {
        self.batteryVolts = batteryVolts
        self.coolantCelsius = coolantCelsius
        self.rpm = rpm
        self.speedKmh = speedKmh
        self.fuelPercent = fuelPercent
    }
}

/// Reads a car through a standard ELM327-style reader.
/// It only ever reads: `Question` lists everything it can send, and nothing there clears a code or changes the car.
public actor CarReader {
    enum Question: String, CaseIterable {
        case reset = "ATZ", echoOff = "ATE0", lineFeedsOff = "ATL0", spacesOff = "ATS0"
        case headersOff = "ATH0", headersOn = "ATH1", anyFormat = "ATSP0", whichFormat = "ATDPN", volts = "ATRV"
        case hello = "0100", status = "0101", coolant = "0105", rpm = "010C", speed = "010D", fuel = "012F", carVolts = "0142"
        case stored = "03", pending = "07", permanent = "0A"
    }

    private let link: any ReaderLink
    private var newerFormat: Bool?
    private var last: Task<Void, Never>?

    public init(link: any ReaderLink) { self.link = link }

    // MARK: What the app asks for

    public func connect() async throws -> ReaderInfo { try await inTurn { try await self.start() } }
    public func faults() async throws -> FaultReading { try await inTurn { try await self.readFaults() } }
    public func live() async throws -> LiveReading { try await inTurn { try await self.readLive() } }

    /// A reader handles one question at a time, so a second request waits for the first one to finish.
    private func inTurn<T: Sendable>(_ work: @escaping @Sendable () async throws -> T) async throws -> T {
        let before = last
        let task = Task { () async throws -> T in
            await before?.value
            try Task.checkCancellation()
            return try await work()
        }
        last = Task { _ = await task.result }
        return try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
    }

    // MARK: The steps

    private func start() async throws -> ReaderInfo {
        newerFormat = nil
        let name = try await setting(.reset).first { $0.uppercased().contains("ELM") }
        guard try await setting(.echoOff).contains(where: { $0.uppercased().hasSuffix("OK") }) else { throw ReaderProblem.notSupported }
        for step in [Question.lineFeedsOff, .spacesOff, .headersOff, .anyFormat] { _ = try await setting(step) }
        if try await ask(.hello).isEmpty { throw ReaderProblem.carNotOn }
        // Newer and older cars pack their codes differently, and a padded answer can look the same in both.
        newerFormat = ReaderText.newerFormat(try await setting(.whichFormat))
        return ReaderInfo(name: name, newerFormat: newerFormat)
    }

    private func readFaults() async throws -> FaultReading {
        let status = try await optional { try await self.ask(.status) }?.filter { $0.count >= 6 } ?? []
        let light = status.isEmpty ? nil : status.contains { $0[2] & 0x80 != 0 }
        let count = status.isEmpty ? nil : status.reduce(0) { $0 + Int($1[2] & 0x7F) }

        var stored = try await codes(.stored)
        // Older cars may say nothing at all when there is nothing to report.
        if stored == nil, count == 0 { stored = [] }
        if stored == [], let count, count > 0 { stored = nil }
        let pending = try await optional(orGarbled: true) { try await self.codes(.pending) } ?? nil
        let permanent = try await optional(orGarbled: true) { try await self.codes(.permanent) } ?? nil
        if light == nil, stored == nil, pending == nil, permanent == nil { throw ReaderProblem.carNotOn }

        var unread: Set<FaultReading.Part> = []
        if stored == nil { unread.insert(.stored) }
        if pending == nil { unread.insert(.pending) }
        if permanent == nil { unread.insert(.permanent) }
        return FaultReading(checkEngineOn: light, stored: stored ?? [], pending: pending ?? [], permanent: permanent ?? [], unread: unread)
    }

    private func readLive() async throws -> LiveReading {
        var now = LiveReading()
        now.batteryVolts = ReaderText.volts(try await setting(.volts))
        do {
            now.coolantCelsius = try await value(.coolant, bytes: 1) { Int($0[0]) - 40 }
            now.rpm = try await value(.rpm, bytes: 2) { (Int($0[0]) * 256 + Int($0[1])) / 4 }
            now.speedKmh = try await value(.speed, bytes: 1) { Int($0[0]) }
            now.fuelPercent = try await value(.fuel, bytes: 1) { Int((Double($0[0]) * 100 / 255).rounded()) }
            if now.batteryVolts == nil {
                now.batteryVolts = try await value(.carVolts, bytes: 2) { Double(Int($0[0]) * 256 + Int($0[1])) / 1000 }
            }
        } catch ReaderProblem.carNotOn where now.batteryVolts != nil {
            return now   // The reader can measure the battery with the car off.
        }
        if now == LiveReading() { throw ReaderProblem.carNotOn }
        return now
    }

    // MARK: Questions and answers

    private func value<T: Sendable>(_ question: Question, bytes: Int, _ read: ([UInt8]) -> T) async throws -> T? {
        let answers = try await optional(orGarbled: true) { try await self.ask(question) } ?? []
        return answers.first { $0.count >= 2 + bytes }.map { read(Array($0.dropFirst(2))) }
    }

    /// nil when the car gave no list.
    private func codes(_ question: Question) async throws -> [FaultCode]? {
        guard let answers = try await optional({ try await self.ask(question) }), !answers.isEmpty else { return nil }
        var found: [FaultCode] = []
        for answer in answers {
            for code in try ReaderText.codes(in: Array(answer.dropFirst()), newerFormat: newerFormat) where !found.contains(code) { found.append(code) }
        }
        return found
    }

    /// Turns "the car doesn't know this question" into nil. Everything else stays an error.
    private func optional<T: Sendable>(orGarbled: Bool = false, _ work: () async throws -> T) async throws -> T? {
        do { return try await work() }
        catch ReaderProblem.notSupported { return nil }
        catch ReaderProblem.garbled where orGarbled { return nil }
    }

    private func setting(_ question: Question) async throws -> [String] {
        let lines = ReaderText.lines(try await link.send(question.rawValue)).filter { $0.uppercased() != question.rawValue }
        if lines.isEmpty { throw ReaderProblem.noAnswer }
        return lines
    }

    /// One message per control unit that answered, each starting with the service byte. Empty when the car has no data.
    private func ask(_ question: Question) async throws -> [[UInt8]] {
        do { return try await askOnce(question) }
        catch ReaderProblem.garbled { return try await askOnce(question) }
    }

    private func askOnce(_ question: Question) async throws -> [[UInt8]] {
        do {
            return try ReaderText.messages(in: try await link.send(question.rawValue), to: question.rawValue)
        } catch is ReaderText.Tangled {
            // Several units sent long answers at once. Ask again with their names on every line.
            _ = try await setting(.headersOn)
            let text: String
            do { text = try await link.send(question.rawValue) } catch {
                _ = try? await setting(.headersOff)
                throw error
            }
            _ = try await setting(.headersOff)
            return try ReaderText.messages(in: text, to: question.rawValue, named: true)
        }
    }
}

/// Makes sense of the reader's text.
enum ReaderText {
    /// Long answers from several units are mixed and their lines can't be told apart.
    struct Tangled: Error {}

    static func lines(_ text: String) -> [String] {
        text.split { $0.isNewline || $0 == ">" || $0 == "\0" }
            .map { $0.trimmingCharacters(in: .whitespaces.union(.controlCharacters)) }
            .filter { !$0.isEmpty }
    }

    /// "A6" or "6": 1 to 5 are the older formats, 6 to 9 and B, C the newer one.
    static func newerFormat(_ lines: [String]) -> Bool? {
        guard let text = lines.first?.uppercased(), text.count == 1 || (text.count == 2 && text.first == "A") else { return nil }
        if "12345".contains(text.last!) { return false }
        return "6789BC".contains(text.last!) ? true : nil
    }

    static func volts(_ lines: [String]) -> Double? {
        guard var text = lines.first?.uppercased() else { return nil }
        if text.hasSuffix("V") { text.removeLast() }
        guard let volts = Double(text.trimmingCharacters(in: .whitespaces)), (5...33).contains(volts) else { return nil }
        return volts
    }

    static func messages(in text: String, to question: String, named: Bool = false) throws -> [[UInt8]] {
        let lines = Self.lines(text).map { $0.uppercased().filter { !$0.isWhitespace } }.filter { $0 != question }
        if lines.isEmpty { throw ReaderProblem.noAnswer }
        var data: [String] = []
        for line in lines {
            if line.contains("UNABLETOCONNECT") || (line.contains("BUSINIT") && line.contains("ERROR")) { throw ReaderProblem.carNotOn }
            if line == "?" { throw ReaderProblem.notSupported }
            var rest = Substring(line)
            for note in ["SEARCHING", "BUSINIT:"] where rest.hasPrefix(note) {
                rest = rest.dropFirst(note.count).drop { $0 == "." }
                if note == "BUSINIT:", rest.hasPrefix("OK") { rest = rest.dropFirst(2) }
            }
            if rest.isEmpty || rest == "NODATA" { continue }
            data.append(String(rest))
        }
        let all = named ? try joinNamed(data) : try join(data)
        return try matching(all, question)
    }

    /// Keeps the answers that belong to the question.
    private static func matching(_ all: [[UInt8]], _ question: String) throws -> [[UInt8]] {
        guard let asked = bytes(question), !asked.isEmpty else { throw ReaderProblem.garbled }
        let start = [asked[0] + 0x40] + asked.dropFirst()
        let good = all.filter { $0.starts(with: start) }
        if !good.isEmpty || all.isEmpty { return good }
        // 7F is "no". Reason 78 only means "wait", and the real answer never came.
        if all.contains(where: { $0.count >= 3 && $0[0] == 0x7F && $0[1] == asked[0] && $0[2] != 0x78 }) { throw ReaderProblem.notSupported }
        throw ReaderProblem.garbled
    }

    private struct Long {
        var size: Int, bytes: [UInt8] = [], parts = 0
        var isDone: Bool { bytes.count >= size }
    }

    /// Plain answers: one per line, or a line with the length followed by "0:", "1:" and so on.
    private static func join(_ lines: [String]) throws -> [[UInt8]] {
        var short: [[UInt8]] = [], long: [Long] = []
        for line in lines {
            if line.count == 3, let size = Int(line, radix: 16), size > 0 {
                long.append(Long(size: size))
            } else if line.dropFirst().first == ":", let part = Int(line.prefix(1), radix: 16), let data = bytes(line.dropFirst(2)) {
                let waiting = long.indices.filter { !long[$0].isDone && long[$0].parts % 16 == part }
                if waiting.count > 1 { throw Tangled() }
                guard let i = waiting.first else { throw ReaderProblem.garbled }
                long[i].bytes += data
                long[i].parts += 1
            } else if let data = bytes(line) {
                short.append(data)
            } else {
                throw ReaderProblem.garbled
            }
        }
        guard long.allSatisfy(\.isDone) else { throw ReaderProblem.garbled }
        return short + long.map { Array($0.bytes.prefix($0.size)) }
    }

    /// Answers where every line starts with the name of the unit that sent it (3 or 8 characters).
    private static func joinNamed(_ lines: [String]) throws -> [[UInt8]] {
        var done: [[UInt8]] = [], open: [String: Long] = [:], order: [String] = []
        for line in lines {
            let size = line.count % 2 == 1 ? 3 : 8
            let name = String(line.prefix(size))
            guard bytes(name.count == 3 ? "0" + name : name) != nil, let data = bytes(line.dropFirst(size)), let first = data.first else { throw ReaderProblem.garbled }
            let low = Int(first & 15)
            switch first >> 4 {
            case 0:
                guard low > 0, data.count > low else { throw ReaderProblem.garbled }
                done.append(Array(data[1...low]))
            case 1:
                guard data.count > 2, open[name] == nil else { throw ReaderProblem.garbled }
                open[name] = Long(size: low * 256 + Int(data[1]), bytes: Array(data[2...]), parts: 1)
                order.append(name)
            case 2:
                guard var message = open[name], message.parts % 16 == low else { throw ReaderProblem.garbled }
                message.bytes += data.dropFirst()
                message.parts += 1
                open[name] = message
            default: throw ReaderProblem.garbled
            }
        }
        for name in order {
            guard let message = open[name], message.isDone else { throw ReaderProblem.garbled }
            done.append(Array(message.bytes.prefix(message.size)))
        }
        return done
    }

    static func bytes(_ text: some StringProtocol) -> [UInt8]? {
        let digits = text.map(\.hexDigitValue)
        guard digits.count % 2 == 0, !digits.contains(nil) else { return nil }
        return stride(from: 0, to: digits.count, by: 2).map { UInt8(digits[$0]! * 16 + digits[$0 + 1]!) }
    }

    /// Newer cars send a count and then the codes. Older cars send three codes per message, padded with zeros.
    static func codes(in data: [UInt8], newerFormat: Bool?) throws -> [FaultCode] {
        func pairs(_ bytes: ArraySlice<UInt8>) -> [FaultCode] {
            let list = Array(bytes)
            return stride(from: 0, to: list.count - 1, by: 2).compactMap { FaultCode(list[$0], list[$0 + 1]) }
        }
        guard let first = data.first else { throw ReaderProblem.garbled }
        let count = Int(first)
        let counted = data.count >= 1 + count * 2
        let newer: Bool
        if let newerFormat {
            newer = newerFormat
        } else if data.count != 6 {
            newer = true
        } else {
            // Six bytes can be either kind. If both readings make sense, don't guess.
            let padding = data.dropFirst(1 + count * 2)
            if count > 0, counted, Set(padding).count <= 1, [0, 0x55, 0xAA, 0xFF].contains(padding.first) { throw ReaderProblem.garbled }
            newer = false
        }
        if newer {
            guard counted else { throw ReaderProblem.garbled }
            return pairs(data[1..<(1 + count * 2)])
        }
        guard data.count % 2 == 0 else { throw ReaderProblem.garbled }
        return pairs(data[...])
    }
}
