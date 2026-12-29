import DashwiseKit
import SwiftUI

/// Pick your car, by name or by the number on it.
struct AddCarFlow: View {
    enum Step: Equatable { case pick, other, vin, version(String, String?, String?), ready(UUID), notCovered(UUID) }
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    var isFirst = false
    var startsWithVIN = false
    var done: (() -> Void)? = nil
    @State private var step = Step.pick
    @State private var past: [Step] = []

    var body: some View {
        Group {
            switch step {
            case .pick: PickCarScreen(isFirst: isFirst, go: go) { finish() }
            case .other: OtherCarScreen { add($0) }
            case .vin: VINScreen(add: add) { go(.version($0, $1, $2)) }
            case let .version(guide, vin, hint): VersionScreen(guide: app.library.guide(guide), hint: hint) { version in
                let g = app.library.guide(guide)
                let decoded = vin.flatMap { VIN($0)?.modelYear }
                add(Car(make: g.make ?? "", model: g.model ?? "", year: decoded.flatMap { (g.years ?? []).contains($0) ? $0 : nil } ?? version.year, version: version.name, vin: vin, guide: g.id))
            }
            case let .ready(id): ReadyScreen(id: id) { finish() }
            case let .notCovered(id): NotCoveredScreen(id: id) { finish() }
            }
        }
        .environment(\.goBack, { if let last = past.popLast() { step = last } else { dismiss() } })
        .onAppear {
            if startsWithVIN { step = .vin }
            #if DEBUG
            guard past.isEmpty, step == .pick, let open = Launch.open else { return }
            if open == "other" { step = .other } else if open.hasPrefix("version:") { step = .version(String(open.dropFirst(8)), nil, nil) } else if open == "ready", let id = app.car?.id { step = .ready(id) }
            #endif
        }
    }
    private func go(_ next: Step) { past.append(step); step = next }
    private func add(_ car: Car) {
        app.keeper.change { $0.cars.append(car); $0.current = car.id }
        past = []
        step = car.guide == nil ? .notCovered(car.id) : .ready(car.id)
    }
    private func finish() { app.tab = .home; app.home(); done?(); dismiss() }
}

private struct PickCarScreen: View {
    @Environment(AppModel.self) private var app
    let isFirst: Bool
    let go: (AddCarFlow.Step) -> Void
    let skip: () -> Void
    private let signs = ["oil", "charge", "brake", "airbag", "belt", "park", "engine", "tire", "abs", "slip", "slipOff", "steering"]
    var body: some View {
        Screen(hasBack: !isFirst) {
            Text(isFirst ? "Dashwise" : "")
        } dash: {
            LitDash(signs: signs, title: "What do\nyou drive?", detail: "", hasMore: false).allowsHitTesting(false)
        } page: {
            Para(isFirst ? "See a light on your dash? Pick your car and get the answer from its own owner\u{2019}s manual, in plain words." : "Pick the car, and its answers come from its own owner\u{2019}s manual.").padding(.top, 20).padding(.bottom, 8)
            ForEach(app.library.guides) { g in
                Row(id: "pick-" + g.id) { go(.version(g.id, nil, nil)) } label: {
                    RowLabel("\(g.make ?? "") \(g.model ?? "")", trailing: g.yearsText, isStrong: true)
                }
            }
            Row(id: "pick-other") { go(.other) } label: { RowLabel("Another car", isStrong: true) }
            Button { go(.vin) } label: { HStack(spacing: 11) { Glyph(.camera, size: 24); Text("Scan the number on my car") } }.buttonStyle(.outlined).padding(.top, 20).accessibilityIdentifier("scan-vin")
            if isFirst {
                Button(action: skip) { Text("I need help now, skip this").type(16.5, 620).underline().frame(maxWidth: .infinity, minHeight: 50) }.buttonStyle(Quiet()).padding(.top, 6).accessibilityIdentifier("skip")
            }
        }
    }
}

extension Guide {
    var yearsText: String {
        let y = years ?? []
        guard let a = y.first, let b = y.last else { return "" }
        return a == b ? String(a) : "\(a) to \(b)"
    }
}

/// Front-wheel drive, all-wheel drive, which engine: only asked when the manual has different facts for them.
private struct VersionScreen: View {
    let guide: Guide
    let hint: String?
    let pick: ((year: Int, name: String?)) -> Void
    @State private var year: Int?
    var body: some View {
        let years = guide.years ?? []
        Screen {
            Text("\(guide.make ?? "") \(guide.model ?? "")")
        } dash: { Color.clear.frame(height: 12) } page: {
            if years.count > 1, year == nil {
                Text("Which year is it?").headline().padding(.top, 26).padding(.bottom, 12)
                Rule()
                ForEach(years.reversed(), id: \.self) { y in Row(id: "year-\(y)") { year = y } label: { RowLabel(String(y), isStrong: true) } }
            } else {
                Text("Which one is yours?").headline().padding(.top, 26)
                if let hint { Para("Your car\u{2019}s number says: \(hint).").padding(.top, 8) }
                Rule().padding(.top, 14)
                ForEach(versions, id: \.self) { v in Row(id: "version") { pick((year ?? years.last ?? 0, v)) } label: { RowLabel(v, isStrong: true) } }
                Row(id: "version-unknown") { pick((year ?? years.last ?? 0, nil)) } label: { RowLabel("I don\u{2019}t know", detail: "That\u{2019}s fine. You can add it later.", isStrong: true) }
            }
        }
    }
    /// Seats and trims have no facts of their own.
    private var versions: [String] { (guide.versions ?? []).filter { !$0.contains("seats") } }
}

private struct OtherCarScreen: View {
    @Environment(AppModel.self) private var app
    let add: (Car) -> Void
    @State private var year = ""
    @State private var make = ""
    @State private var model = ""
    @FocusState private var isTyping: Bool
    private static let makes = ["Acura", "Audi", "BMW", "Buick", "Cadillac", "Chevrolet", "Chrysler", "Dodge", "Ford", "Genesis", "GMC", "Honda", "Hyundai", "Infiniti", "Jeep", "Kia", "Lexus", "Lincoln", "Mazda", "Mercedes-Benz", "Mini", "Mitsubishi", "Nissan", "Porsche", "Ram", "Rivian", "Subaru", "Tesla", "Toyota", "Volkswagen", "Volvo"]
    private var yearNumber: Int? { Int(year).flatMap { (1980...Calendar.current.component(.year, from: .now) + 1).contains($0) ? $0 : nil } }
    var body: some View {
        Screen { Text("Another car") } dash: { Color.clear.frame(height: 12) } page: {
            Text("What do you drive?").headline().padding(.top, 26).padding(.bottom, 18)
            VStack(spacing: 12) {
                Field(hint: "Year, like 2017", text: $year, id: "year", keyboard: .numberPad)
                Menu {
                    ForEach(Self.makes, id: \.self) { m in Button(m) { make = m } }
                } label: {
                    HStack { Text(make.isEmpty ? "Make, like Ford" : make).type(17, 520).foregroundStyle(make.isEmpty ? Look.soft : Look.ink); Spacer(); Chevron().rotationEffect(.degrees(90)).foregroundStyle(Look.ink) }
                        .padding(.horizontal, 16).frame(minHeight: 54).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Look.edge, lineWidth: 1.5) }.contentShape(.rect)
                }
                .accessibilityIdentifier("make")
                Field(hint: "Model, like Escape", text: $model, id: "model", caps: .words)
            }
            if !year.isEmpty, year.count >= 4, yearNumber == nil { Para("Check the year.", size: 15).foregroundStyle(Look.soft).padding(.top, 10) }
        } foot: {
            Button("Add this car") {
                guard let y = yearNumber else { return }
                let name = model.trimmingCharacters(in: .whitespaces)
                add(Car(make: make, model: name, year: y, guide: app.library.guide(make: make, model: name, year: y)?.id))
            }
            .buttonStyle(.main).disabled(yearNumber == nil || make.isEmpty || model.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityIdentifier("add-car")
        }
    }
}

/// The 17 characters on the car. Read by camera or typed, looked up only after the driver agrees.
private struct VINScreen: View {
    @Environment(AppModel.self) private var app
    let add: (Car) -> Void
    let choose: (String, String?, String?) -> Void
    @State private var camera = Camera()
    @State private var text = ""
    @State private var isLooking = false
    @State private var problem: String?
    @FocusState private var isTyping: Bool

    private var vin: VIN? { VIN(text) }
    var body: some View {
        Screen { Text("The number on your car") } dash: {
            ZStack {
                switch camera.status {
                case .ready: CameraPreview(session: camera.engine.session)
                case .refused: refused
                default: Look.panel
                }
                if camera.status != .refused {
                    VStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 6).strokeBorder(.white, lineWidth: 2).frame(height: 54).padding(.horizontal, 24)
                            .overlay { if camera.status != .ready { Text("1ABCD23EFGH456789").font(Archivo.fixed(21, 560, 104)).tracking(1).foregroundStyle(Look.edge) } }
                        Text(camera.status == .missing ? "No camera here. Type the number below." : "Fit the number in the frame").font(Archivo.fixed(15.5, 560)).foregroundStyle(.white)
                    }
                }
            }
            .frame(height: 220).clipped()
        } page: {
            Text("Where to find it").headline(27).padding(.top, 22)
            Fact(label: "Windshield", text: "Bottom corner on the driver\u{2019}s side, seen from outside.").padding(.top, 6)
            Fact(label: "Driver\u{2019}s door", text: "On the sticker you see when the door is open.")
            Fact(label: "Papers", text: "On your insurance card, called VIN.")
            Field(hint: "Or type the 17 letters and numbers", text: $text, id: "vin", caps: .characters).padding(.top, 18).focused($isTyping)
            if let problem { Para(problem, size: 15.5).padding(.top, 10).accessibilityIdentifier("vin-problem") }
            else if text.count >= 17, vin == nil { Para("That isn\u{2019}t a full car number yet. It has 17 letters and numbers.", size: 15.5).padding(.top, 10) }
            else if let vin, !vin.isLikelyReal { Para("One character may be wrong. Please compare it with your car.", size: 15.5).padding(.top, 10) }
        } foot: {
            VStack(spacing: 10) {
                Text("Looking it up sends this number, and nothing else, to the US road safety agency.").type(14.5).foregroundStyle(Look.soft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Button(isLooking ? "Looking it up" : "Look it up") { look() }.buttonStyle(.main).disabled(vin == nil || isLooking).accessibilityIdentifier("look-up")
            }
        }
        .task {
            camera.engine.onText = { lines in
                let found = lines.flatMap(VIN.find(in:)).first(where: \.isLikelyReal)
                if let found { Task { @MainActor in if text.isEmpty { text = found.text; UINotificationFeedbackGenerator().notificationOccurred(.success) } } }
            }
            await camera.start()
        }
        .onDisappear { camera.stop() }
        .onAppear { if Launch.isStill { text = "1N4BL4BV4KC000000" } }
    }
    private var refused: some View {
        VStack(spacing: 14) {
            Text("The camera is turned off for Dashwise. You can type the number below.").font(Archivo.fixed(16.5, 560)).multilineTextAlignment(.center)
            Button("Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }.buttonStyle(MainButton(kind: .onDark, height: 46)).frame(width: 190)
        }
        .foregroundStyle(.white).padding(.horizontal, 30)
    }
    private func look() {
        guard let vin else { return }
        isLooking = true; problem = nil; isTyping = false
        Task {
            defer { isLooking = false }
            do {
                let d = try await Lookup.car(vin)
                guard let model = d.model, let year = d.year else { throw Lookup.Problem.notFound }
                let guide = app.library.guide(make: d.make, model: model, year: year)
                // The gas and hybrid versions of a car have different manuals.
                let isOther = guide.map { ($0.fuel == "gas") == (d.fuel == .hybrid || d.fuel == .plugIn || d.fuel == .electric) } ?? true
                let hint = [d.engine, d.drive].compactMap { $0 }.joined(separator: ", ").lowercased()
                if let guide, !isOther { choose(guide.id, vin.text, hint.isEmpty ? nil : hint) }
                else { add(Car(make: d.make, model: model, year: year, version: hint.isEmpty ? nil : hint.prefix(1).uppercased() + hint.dropFirst(), vin: vin.text)) }
            } catch Lookup.Problem.noConnection { problem = "No connection right now. You can pick your car by name instead." }
            catch Lookup.Problem.notFound { problem = "The agency doesn\u{2019}t know this number. Check it, or pick your car by name." }
            catch { problem = "The lookup didn\u{2019}t answer. Try again, or pick your car by name." }
        }
    }
}

/// Your dash comes alive, the way it does when you switch the car on.
struct ReadyScreen: View {
    @Environment(AppModel.self) private var app
    let id: UUID
    let done: () -> Void
    @State private var isLit = false
    var body: some View {
        let car = app.garage.cars.first { $0.id == id }, guide = app.guide(of: id)
        Screen(hasBack: false) { Text(car?.shortName ?? "") } dash: {
            LitDash(signs: Array(app.homeSigns(guide).prefix(18)), title: "Your dash\nis ready", detail: "", hasMore: false, beat: { _ in isLit || Launch.isStill ? .steady : .off })
        } page: {
            Fact(label: "\(guide.lights.count) lights", text: "What each one means and what to do.").padding(.top, 14)
            if !guide.allMessages.isEmpty { Fact(label: "\(guide.allMessages.count) messages", text: "The words your car can show on its screen.") }
            Fact(label: "From", text: guide.manual?.title ?? "")
            Fact(label: "Offline", text: "All of it is on your phone, so it works with no signal.")
            Para("We wrote it in our own words. If something differs, go by the book in your car.", size: 15).foregroundStyle(Look.soft).padding(.top, 14)
        } foot: { Button("Show my dash", action: done).buttonStyle(.main).accessibilityIdentifier("show-dash") }
        .task { try? await Task.sleep(for: .milliseconds(350)); withAnimation(.easeOut(duration: 0.25)) { isLit = true } }
    }
}

/// Honest about a car whose manual we haven't read.
struct NotCoveredScreen: View {
    @Environment(AppModel.self) private var app
    let id: UUID
    var done: (() -> Void)? = nil
    var body: some View {
        let car = app.garage.cars.first { $0.id == id }
        Screen(hasBack: done == nil) { Text(car?.shortName ?? "Your car") } dash: {
            VStack(spacing: 0) {
                Cluster(hasStrip: true).opacity(0.45).padding(.horizontal, 12)
                    .overlay { Text("No manual yet").font(Archivo.fixed(17, 700)).foregroundStyle(.white).offset(y: 6) }
            }
            .padding(.bottom, 18)
        } page: {
            Text("We don\u{2019}t have this car\u{2019}s manual yet").headline().padding(.top, 24)
            Para("You still get help, but it is general: what several carmakers agree on. Your car may do some things differently, so check its own manual too.").padding(.top, 10)
            Fact(label: "Works", text: "Common lights, photos, roadside steps, warning history and the report for your mechanic.").padding(.top, 14)
            Fact(label: "Missing", text: "Your car\u{2019}s own messages, buttons, fluids and service dates.")
            SectionTitle("Cars with their own manual")
            Rule()
            ForEach(app.library.guides) { g in Fact(label: g.yearsText, text: "\(g.make ?? "") \(g.model ?? "")\(g.id.hasPrefix("toyota") || g.id.hasPrefix("honda-cr") ? ", gas engine" : "")") }
        } foot: {
            if let done { Button("Use general help", action: done).buttonStyle(.main).accessibilityIdentifier("use-general") }
            else { Button("Got it") { app.back() }.buttonStyle(.main) }
        }
    }
}

struct EditCarScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var nickname = ""
    @State private var miles = ""
    @State private var vin = ""
    @State private var version: String?
    @State private var isShort = false
    var body: some View {
        let car = app.garage.cars.first { $0.id == id }, versions = (app.guide(of: id).versions ?? []).filter { !$0.contains("seats") }
        Screen { Text(car?.fullName ?? "") } dash: { Color.clear.frame(height: 12) } page: {
            Text("About this car").headline().padding(.top, 26).padding(.bottom, 16)
            label("Name it, if you like"); Field(hint: "Like: Mom\u{2019}s car", text: $nickname, id: "nickname", caps: .words)
            label(app.garage.usesKilometers ? "Kilometers driven" : "Miles driven"); Field(hint: "The long number near your speed", text: $miles, id: "miles", keyboard: .numberPad)
            if versions.count > 1 {
                label("Which one is it?")
                Rule()
                ForEach(versions, id: \.self) { v in
                    Row { version = version == v ? nil : v } label: { HStack { Text(v).type(17, 560).frame(maxWidth: .infinity, alignment: .leading); if version == v { Glyph(.check, size: 20) } }.padding(.vertical, 13) }.accessibilityAddTraits(version == v ? .isSelected : [])
                }
            }
            label("Car number (VIN), if you want it on reports"); Field(hint: "17 letters and numbers", text: $vin, id: "edit-vin", caps: .characters)
            Toggle(isOn: $isShort) { Text("It\u{2019}s a rental or borrowed").type(17, 560) }.tint(Look.ink).padding(.vertical, 18)
            Para("This stays on your phone.", size: 15).foregroundStyle(Look.soft)
        } foot: {
            Button("Save") {
                app.keeper.change(id) { c in
                    c.nickname = nickname.isEmpty ? nil : nickname; c.version = version; c.isShortStay = isShort; c.vin = VIN(vin)?.text
                    let m = app.toMiles(miles)
                    if m != c.miles { c.miles = m; c.milesDate = .now }
                }
                dismiss()
            }
            .buttonStyle(.main).disabled(!vin.isEmpty && VIN(vin) == nil).accessibilityIdentifier("save-car")
        }
        .onAppear { if let car { nickname = car.nickname ?? ""; miles = app.fromMiles(car.miles); vin = car.vin ?? ""; version = car.version; isShort = car.isShortStay } }
    }
    private func label(_ s: String) -> some View { Text(s).type(15, 620).padding(.top, 16).padding(.bottom, 7) }
}
