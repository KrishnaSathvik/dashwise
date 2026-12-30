import DashwiseKit
import Network
import SwiftUI
import UIKit

enum AppTab: String, CaseIterable { case home, car, saved, help
    var title: String { self == .car ? "My car" : rawValue.capitalized }
    var icon: String { switch self { case .home: "house"; case .car: "car"; case .saved: "bookmark"; case .help: "lifepreserver" } }
}

/// Every page that can be opened from another one.
enum Page: Hashable {
    /// "Is it this one?" and then what it means. A nil state is "not sure".
    case check(String), flashing(String), answer(String, Int?), allLights, describe(String), messages, message(Int), symptoms, symptom(String)
    case results(UUID), pick(UUID, Int)
    case together([LitLight]), questions([LitLight]), next([LitLight], [String: String])
    case roadside, emergency(String)
    case learn, dash, startup, systems, system(String), buttons, button(String), hood, ask(String), gauge(String)
    case saved(UUID, isNew: Bool), report(UUID?)
    case service(UUID), recalls(UUID), reader, facts(UUID), offline
    case source(Source), notCovered(UUID), settings, about
}

enum Cover: Identifiable, Hashable { case addCar, camera, pickLights([String]), editCar(UUID), vin
    var id: String { "\(self)" }
}

/// One photo of a dash while it is being worked on.
struct PhotoSession: Identifiable {
    let id = UUID()
    let image: UIImage
    var matches: [PhotoMatch]
    /// What the driver confirmed or changed. A nil inside means "none of these".
    var chosen: [Int: String?] = [:]
    var added: [String] = []
    var messages: [Int]
    var problem: PhotoProblem?

    func sign(_ m: PhotoMatch) -> String? { if let c = chosen[m.id] { return c }; return m.isClear ? m.signs.first : nil }
    func isDone(_ m: PhotoMatch) -> Bool { chosen[m.id] != nil || m.isClear }
    var lit: [LitLight] {
        var out: [LitLight] = []
        for s in matches.compactMap(sign) + added where !out.contains(where: { $0.sign == s }) { out.append(LitLight(s)) }
        return out
    }
}

@MainActor @Observable final class AppModel {
    let library: Library
    let describer: Describer
    let keeper = Keeper()
    let voice = Speaker()

    var tab = AppTab.home
    var paths: [AppTab: [Page]] = [:]
    var cover: Cover?
    var photo: PhotoSession?
    private(set) var isOnline = true
    @ObservationIgnored private var askers: [String: Asker] = [:]
    @ObservationIgnored private let monitor = NWPathMonitor()

    init() {
        // All of this ships inside the app, so it can only be missing if the app itself is broken.
        library = try! Library(folder: Bundle.main.resourceURL!)
        describer = Describer(library.signs)
        if Launch.isOffline { isOnline = false; return }
        monitor.pathUpdateHandler = { [weak self] path in
            let ok = path.status != .unsatisfied
            Task { @MainActor in if self?.isOnline != ok { self?.isOnline = ok } }
        }
        monitor.start(queue: .global(qos: .utility))
    }

    var garage: Garage { keeper.garage }
    var car: Car? { garage.car }
    var guide: Guide { library.guide(garage.car?.guide) }
    func guide(of id: UUID) -> Guide { library.guide(garage.cars.first { $0.id == id }?.guide) }
    var asker: Asker {
        if let a = askers[guide.id] { return a }
        let a = Asker(guide, signs: library.signs)
        askers[guide.id] = a
        return a
    }

    func open(_ page: Page) { paths[tab, default: []].append(page) }
    func back() { if !(paths[tab] ?? []).isEmpty { paths[tab]!.removeLast() } }
    func home() { paths[tab] = [] }
    /// Puts one page in place of the last one, so that Back skips steps that are done.
    func swap(_ page: Page) { if !(paths[tab] ?? []).isEmpty { paths[tab]!.removeLast() }; open(page) }

    func art(_ sign: String) -> SignArt? { library.art[library.artName(sign, guide: guide)] }
    func color(_ sign: String) -> LightColor { library.light(sign, guide: guide)?.light.color ?? library.sign(sign)?.color ?? .white }
    func name(_ sign: String) -> String { library.name(sign, guide: guide) }
    /// "From the 2019 Altima manual"
    func from(_ s: Source) -> String {
        let g = s.car.flatMap { id in library.guides.first { $0.id == id } } ?? guide
        if g.isGeneral { return s.car.flatMap { library.general.sources?[$0]?.title }.map { "From: \($0)" } ?? "From several owner\u{2019}s manuals" }
        let name = car?.guide == g.id ? car.map { "\($0.year) \($0.model)" } : nil
        return "From the \(name ?? "\(g.make ?? "") \(g.model ?? "")") manual"
    }
    /// ". Stop now if it flashes." for lights that mean something worse then.
    func flashNote(_ sign: String) -> String { library.whenFlashing(sign, guide: guide) == .stop ? ". Stop now if it flashes." : "" }
    /// Where a light named on another page leads: straight to the answer when it can only mean one thing.
    func page(for sign: String) -> Page {
        guard let light = library.light(sign, guide: guide)?.light else { return .answer(sign, nil) }
        return light.states.count > 1 ? .check(sign) : .answer(sign, 0)
    }
    /// Adds or changes the car, or picks another one. It has other answers, so pages about the last one close.
    /// Finding a light goes on where it was, and an answer about a light becomes this car's own.
    func changeCar(_ edit: (inout Garage) -> Void) {
        let old = guide, isFirst = garage.cars.isEmpty
        keeper.change(edit)
        // What was saved before there was a car belongs to the first one.
        if isFirst, let car {
            keeper.change { g in
                for i in g.incidents.indices where g.incidents[i].car == nil {
                    g.incidents[i].car = car.id
                    g.incidents[i].lights = g.incidents[i].lights.map { l in LitLight(l.sign, state: l.state.flatMap { same(l.sign, $0, old) }) }
                }
            }
        }
        photo = nil
        for (tab, pages) in paths {
            var kept: [Page] = []
            for p in pages {
                switch p {
                case .check, .allLights, .describe: kept.append(p); continue
                case let .flashing(sign): if library.whenFlashing(sign, guide: guide) == .stop { kept.append(p) }; continue
                case .results: continue
                case .together: kept.append(p)
                case let .answer(sign, state):
                    if state == nil { kept.append(p) } else if let i = same(sign, state ?? 0, old) { kept.append(.answer(sign, i)) }
                default: break
                }
                break
            }
            paths[tab] = kept
        }
    }

    /// The same thing a light did, as this car's guide counts it. Nil when this car has no such answer.
    private func same(_ sign: String, _ state: Int, _ old: Guide) -> Int? {
        guard let states = library.light(sign, guide: guide)?.light.states, let when = library.light(sign, guide: old)?.light.states[safe: state]?.when else { return nil }
        if states.count == 1 { return 0 }
        return states.firstIndex { $0.when == when } ?? (when == .any ? states.firstIndex { $0.when == .steady } : when == .steady ? states.firstIndex { $0.when == .any } : nil)
    }

    func miles(_ n: Int) -> String {
        let v = garage.usesKilometers ? Int((Double(n) * 1.609344).rounded()) : n
        return "\(v.formatted()) \(garage.usesKilometers ? "km" : v == 1 ? "mile" : "miles")"
    }
    /// What someone typed, in the unit they use, as miles.
    func toMiles(_ typed: String) -> Int? {
        guard let n = Int(typed.filter(\.isNumber)), n < 2_000_000 else { return nil }
        return garage.usesKilometers ? Int((Double(n) / 1.609344).rounded()) : n
    }
    func fromMiles(_ n: Int?) -> String { n.map { String(garage.usesKilometers ? Int((Double($0) * 1.609344).rounded()) : $0) } ?? "" }

    @discardableResult func save(lights: [LitLight] = [], messages: [String] = [], symptoms: [String] = [], answers: [String: String] = [:], urgency: Urgency) -> UUID {
        var incident = Incident(car: car?.id, miles: car?.miles, lights: lights, messages: messages, symptoms: symptoms, answers: answers, urgency: urgency)
        if let photo, !lights.isEmpty, Set(photo.lit.map(\.sign)).isSuperset(of: lights.map(\.sign)) { incident.photo = keeper.store(photo.image) }
        keeper.change { $0.incidents.append(incident) }
        return incident.id
    }
}

/// Reads and writes what the driver keeps. One file and a folder of photos on this phone.
@MainActor @Observable final class Keeper {
    private(set) var garage: Garage
    @ObservationIgnored private let file: URL
    @ObservationIgnored private let photos: URL

    init() {
        let folder = URL.applicationSupportDirectory
        file = folder.appending(path: "garage.json")
        photos = folder.appending(path: "photos")
        if Launch.resets { try? FileManager.default.removeItem(at: file); try? FileManager.default.removeItem(at: photos) }
        try? FileManager.default.createDirectory(at: photos, withIntermediateDirectories: true)
        garage = (try? JSONDecoder().decode(Garage.self, from: Data(contentsOf: file))) ?? Garage()
        #if DEBUG
        if Launch.isExample { garage = Example.garage(car: Launch.car) }
        #endif
    }

    func change(_ edit: (inout Garage) -> Void) {
        // A copy, because the closure may look at the garage while it changes it.
        var g = garage
        edit(&g)
        garage = g
        try? JSONEncoder().encode(garage).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
    func change(_ id: UUID, _ edit: (inout Car) -> Void) { change { g in if let i = g.cars.firstIndex(where: { $0.id == id }) { edit(&g.cars[i]) } } }
    func change(incident id: UUID, _ edit: (inout Incident) -> Void) { change { g in if let i = g.incidents.firstIndex(where: { $0.id == id }) { edit(&g.incidents[i]) } } }

    func store(_ image: UIImage) -> String? {
        let name = UUID().uuidString + ".jpg"
        guard let data = image.jpegData(compressionQuality: 0.8), (try? data.write(to: photos.appending(path: name), options: .completeFileProtectionUntilFirstUserAuthentication)) != nil else { return nil }
        return name
    }
    func image(_ name: String?) -> UIImage? { name.flatMap { UIImage(contentsOfFile: photos.appending(path: $0).path) } }
    func removePhoto(_ name: String?) { if let name { try? FileManager.default.removeItem(at: photos.appending(path: name)) } }
    func remove(incident id: UUID) {
        removePhoto(garage.incidents.first { $0.id == id }?.photo)
        change { $0.incidents.removeAll { $0.id == id } }
    }
    func remove(car id: UUID) {
        var gone: [String] = []
        change { gone = $0.remove(id) }
        gone.forEach(removePhoto)
    }
    func eraseAll() {
        change { $0 = Garage() }
        try? FileManager.default.removeItem(at: photos)
        try? FileManager.default.createDirectory(at: photos, withIntermediateDirectories: true)
    }
}
