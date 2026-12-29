@preconcurrency import CoreBluetooth
import DashwiseKit
import SwiftUI

/// Finds a plug-in reader over Bluetooth and reads the car's fault codes. It only asks questions, it never changes anything.
@MainActor @Observable final class Plug: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    enum Status: Equatable { case idle, off, refused, missing, searching, connecting(String), reading, done, failed(Failure) }
    enum Failure: Equatable { case nothingFound, notAReader, carOff, garbled, lost }
    struct Found: Identifiable, Hashable { let id: UUID; let name: String }

    private(set) var status = Status.idle
    private(set) var found: [Found] = []
    private(set) var faults: FaultReading?
    private(set) var live: LiveReading?

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var peripherals: [UUID: CBPeripheral] = [:]
    @ObservationIgnored private var peripheral: CBPeripheral?
    @ObservationIgnored private var write: CBCharacteristic?
    @ObservationIgnored private var notify: CBCharacteristic?
    @ObservationIgnored private var link: PlugLink?
    @ObservationIgnored private var timer: Task<Void, Never>?
    /// Services that readers made for iPhone use.
    private static let services = ["FFF0", "FFE0", "18F0", "E7810A71-73AE-499D-8C15-FAA9AEF0C3F2"].map { CBUUID(string: $0) }

    func search() {
        faults = nil; live = nil; found = []; peripherals = [:]
        if Launch.isDenied { status = .refused; return }
        #if DEBUG
        if let scene = Launch.reader { status = .reading; Task { await read(SimulatedLink(SimulatedLink.Scene(rawValue: scene) ?? .healthy)) }; return }
        #endif
        status = .searching
        if let central { begin(central.state) } else { central = CBCentralManager(delegate: self, queue: .main) }
        timer?.cancel()
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard let self, !Task.isCancelled, self.status == .searching else { return }
            self.central?.stopScan()
            if self.found.isEmpty { self.status = .failed(.nothingFound) }
        }
    }
    func stop() {
        timer?.cancel(); central?.stopScan()
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        peripheral = nil; link?.end(); link = nil
        if status != .done { status = .idle }
    }
    func connect(_ f: Found) {
        guard let p = peripherals[f.id] else { return }
        central?.stopScan(); timer?.cancel()
        status = .connecting(f.name)
        peripheral = p; p.delegate = self
        central?.connect(p)
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(12))
            guard let self, !Task.isCancelled, case .connecting = self.status else { return }
            self.central?.cancelPeripheralConnection(p); self.status = .failed(.notAReader)
        }
    }

    private func read(_ link: any ReaderLink) async {
        status = .reading
        let reader = CarReader(link: link)
        do {
            _ = try await reader.connect()
            faults = try await reader.faults()
            live = try? await reader.live()
            status = .done
        } catch let p as ReaderProblem {
            switch p { case .carNotOn: status = .failed(.carOff); case .noAnswer: status = .failed(.carOff); case .garbled, .notSupported: status = .failed(.garbled) }
        } catch { status = .failed(.lost) }
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        peripheral = nil
    }

    private func begin(_ s: CBManagerState) {
        guard status == .searching else { return }
        switch s {
        case .poweredOn: central?.scanForPeripherals(withServices: nil)
        case .poweredOff: status = .off
        case .unauthorized: status = .refused
        case .unsupported: status = .missing
        default: break
        }
    }

    // The manager was made with the main queue, so these all arrive on the main actor.
    nonisolated func centralManagerDidUpdateState(_ c: CBCentralManager) { let s = c.state; MainActor.assumeIsolated { begin(s) } }
    nonisolated func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral, advertisementData: [String: Any], rssi: NSNumber) {
        let name = p.name ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let offers = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        MainActor.assumeIsolated {
            guard status == .searching, peripherals[p.identifier] == nil, let name, !name.isEmpty else { return }
            let n = name.uppercased()
            // Only show what looks like a reader, not every headphone nearby.
            guard ["OBD", "ELM", "VEEPEAK", "VGATE", "VLINK", "CARISTA", "LELINK", "KIWI", "UNICARSCAN", "BLUEDRIVER", "IOS-V"].contains(where: n.contains) || !Set(offers).isDisjoint(with: Self.services) else { return }
            peripherals[p.identifier] = p
            found.append(Found(id: p.identifier, name: name))
        }
    }
    nonisolated func centralManager(_ c: CBCentralManager, didConnect p: CBPeripheral) { p.discoverServices(nil) }
    nonisolated func centralManager(_ c: CBCentralManager, didFailToConnect p: CBPeripheral, error: (any Error)?) { MainActor.assumeIsolated { status = .failed(.lost) } }
    nonisolated func centralManager(_ c: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: (any Error)?) {
        MainActor.assumeIsolated { link?.end(); link = nil; write = nil; notify = nil; if status == .reading { status = .failed(.lost) } }
    }
    nonisolated func peripheral(_ p: CBPeripheral, didDiscoverServices error: (any Error)?) { for s in p.services ?? [] { p.discoverCharacteristics(nil, for: s) } }
    nonisolated func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: (any Error)?) {
        MainActor.assumeIsolated {
            guard link == nil else { return }
            let all = s.characteristics ?? []
            guard let n = all.first(where: { $0.properties.contains(.notify) || $0.properties.contains(.indicate) }),
                  let w = all.first(where: { $0.properties.contains(.writeWithoutResponse) || $0.properties.contains(.write) }) else { return }
            guard Self.services.contains(s.uuid) || (p.services ?? []).allSatisfy({ !Self.services.contains($0.uuid) }) else { return }
            write = w; notify = n
            p.setNotifyValue(true, for: n)
        }
    }
    nonisolated func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor c: CBCharacteristic, error: (any Error)?) {
        MainActor.assumeIsolated {
            guard link == nil, c == notify, let write, error == nil else { return }
            timer?.cancel()
            let l = PlugLink(p, write)
            link = l
            Task { await read(l) }
        }
    }
    nonisolated func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: (any Error)?) {
        guard let data = c.value else { return }
        MainActor.assumeIsolated { link?.receive(data) }
    }
}

/// Sends one question at a time and collects the answer up to the ">" that ends it.
@MainActor final class PlugLink: ReaderLink {
    private let peripheral: CBPeripheral
    private let characteristic: CBCharacteristic
    private var text = ""
    private var waiting: CheckedContinuation<String, any Error>?
    private var turn = 0

    init(_ p: CBPeripheral, _ c: CBCharacteristic) { peripheral = p; characteristic = c }

    nonisolated func send(_ line: String) async throws -> String { try await ask(line) }

    private func ask(_ line: String) async throws -> String {
        text = ""; turn += 1
        let mine = turn
        let kind: CBCharacteristicWriteType = characteristic.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
        let bytes = Data((line + "\r").utf8), size = max(1, peripheral.maximumWriteValueLength(for: kind))
        return try await withCheckedThrowingContinuation { c in
            waiting = c
            for start in stride(from: 0, to: bytes.count, by: size) { peripheral.writeValue(bytes[start..<min(start + size, bytes.count)], for: characteristic, type: kind) }
            Task { try? await Task.sleep(for: .seconds(12)); if self.turn == mine, let w = self.waiting { self.waiting = nil; w.resume(throwing: ReaderProblem.noAnswer) } }
        }
    }
    func receive(_ data: Data) {
        text += String(decoding: data, as: UTF8.self)
        if text.contains(">"), let w = waiting { waiting = nil; w.resume(returning: text) }
    }
    func end() { if let w = waiting { waiting = nil; w.resume(throwing: ReaderProblem.noAnswer) } }
}
