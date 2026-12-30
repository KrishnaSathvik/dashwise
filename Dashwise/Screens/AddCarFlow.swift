import DashwiseKit
import SwiftUI

/// Pick your car, by name or by the number on it. Short, and the first time it can be skipped with one tap.
struct AddCarFlow: View {
    enum Step: Equatable { case pick, other, vin, version(String, String?, String?), notCovered(UUID) }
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
            case let .notCovered(id): NotCoveredScreen(id: id) { finish() }
            }
        }
        .environment(\.goBack, { if let last = past.popLast() { step = last } else { dismiss() } })
        .onAppear {
            if startsWithVIN { step = .vin }
            #if DEBUG
            guard past.isEmpty, step == .pick, let open = Launch.open else { return }
            if open == "other" { step = .other } else if open.hasPrefix("version:") { step = .version(String(open.dropFirst(8)), nil, nil) }
            #endif
        }
    }
    private func go(_ next: Step) { past.append(step); step = next }
    private func add(_ car: Car) {
        app.keeper.change { $0.cars.append(car); $0.current = car.id }
        past = []
        app.carChanged()
        if car.guide == nil { step = .notCovered(car.id) } else { finish() }
    }
    private func finish() { done?(); dismiss() }
}

private struct PickCarScreen: View {
    @Environment(AppModel.self) private var app
    let isFirst: Bool
    let go: (AddCarFlow.Step) -> Void
    let skip: () -> Void
    var body: some View {
        Screen(hasBack: !isFirst, bar: { EmptyView() }, page: {
            if isFirst { Image("CarSedan").resizable().scaledToFit().frame(width: 190).padding(.top, 14).padding(.leading, -6).accessibilityHidden(true) }
            Text("Which car are you in?").headline().padding(.top, isFirst ? 16 : 6).accessibilityAddTraits(.isHeader)
            Para("Dashwise tells you what a light on your dash means. Pick the car, and it answers from that car\u{2019}s own manual.").foregroundStyle(Look.soft).padding(.top, 8).padding(.bottom, 20)
            Card {
                ForEach(app.library.guides) { g in
                    Row(id: "pick-" + g.id) { go(.version(g.id, nil, nil)) } label: { RowLabel("\(g.make ?? "") \(g.model ?? "")", trailing: g.yearsText) }
                }
                Row(id: "pick-other") { go(.other) } label: { RowLabel("Another car") }
            }
            Button { go(.vin) } label: { IconLabel(.camera, "Scan the number on my car") }.buttonStyle(TextButton()).padding(.top, 10).accessibilityIdentifier("scan-vin")
        }, foot: {
            if isFirst { Button("Skip, I have a light on now", action: skip).buttonStyle(.main).accessibilityIdentifier("skip") }
            else { Button("Not now") { dismiss() }.buttonStyle(.quiet) }
        })
    }
    @Environment(\.dismiss) private var dismiss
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
            Hint("\(guide.make ?? "") \(guide.model ?? "")").padding(.top, 6)
            if years.count > 1, year == nil {
                Text("Which year is it?").headline().padding(.top, 2).padding(.bottom, 18).accessibilityAddTraits(.isHeader)
                Card { ForEach(years.reversed(), id: \.self) { y in Row(id: "year-\(y)") { year = y } label: { RowLabel(String(y)) } } }
            } else {
                Text("Which one is yours?").headline().padding(.top, 2).padding(.bottom, 18).accessibilityAddTraits(.isHeader)
                if let hint { Para("Your car\u{2019}s number says: \(hint).").padding(.bottom, 16) }
                Card {
                    ForEach(versions, id: \.self) { v in Row(id: "version") { pick((year ?? years.last ?? 0, v)) } label: { RowLabel(v) } }
                    Row(id: "version-unknown") { pick((year ?? years.last ?? 0, nil)) } label: { RowLabel("I don\u{2019}t know", detail: "That\u{2019}s fine. You can add it later.") }
                }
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
        Screen("What do you drive?", page: {
            VStack(spacing: 12) {
                Field(hint: "Year, like 2017", text: $year, id: "year", keyboard: .numberPad)
                Menu {
                    ForEach(Self.makes, id: \.self) { m in Button(m) { make = m } }
                } label: {
                    HStack { Text(make.isEmpty ? "Make, like Ford" : make).type(17).foregroundStyle(make.isEmpty ? Look.soft : Look.ink); Spacer(); Chevron().rotationEffect(.degrees(90)) }
                        .padding(.horizontal, 16).frame(minHeight: 54).background(Look.card, in: .rect(cornerRadius: Look.Corner.button)).contentShape(.rect)
                }
                .accessibilityIdentifier("make")
                Field(hint: "Model, like Escape", text: $model, id: "model", caps: .words)
            }
            if !year.isEmpty, year.count >= 4, yearNumber == nil { Hint("Check the year.").padding(.top, 10) }
            SectionTitle("What you get")
            Card {
                Tell(icon: "lightbulb", title: "What each light means", detail: "And what to do about it")
                Tell(icon: "camera", title: "Finding lights in a photo")
                Tell(icon: "lifepreserver", title: "Help on the road")
            }
            Hint("If we haven\u{2019}t read your car\u{2019}s manual yet, this is general help for any car. We\u{2019}ll tell you.").padding(.top, 12)
        }, foot: {
            Button("Use this car") {
                guard let y = yearNumber else { return }
                let name = model.trimmingCharacters(in: .whitespaces)
                add(Car(make: make, model: name, year: y, guide: app.library.guide(make: make, model: name, year: y)?.id))
            }
            .buttonStyle(.main).disabled(yearNumber == nil || make.isEmpty || model.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityIdentifier("add-car")
        })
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
        Screen("The number on your car", page: {
            DashPanel { ZStack {
                switch camera.status {
                case .ready: CameraPreview(session: camera.engine.session)
                case .refused: refused
                default: Look.panel
                }
                if camera.status != .refused {
                    VStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 10).strokeBorder(.white, lineWidth: 2).frame(height: 54).padding(.horizontal, 24)
                            .overlay { if camera.status != .ready { Text("1ABCD23EFGH456789").font(Letters.fixed(20, 560)).tracking(1).foregroundStyle(Look.dim) } }
                        Text(camera.status == .missing ? "No camera here. Type the number below." : "Fit the number in the frame").font(Letters.fixed(15.5, 560)).foregroundStyle(.white)
                    }
                }
            }
            .frame(height: 200).clipped() }
            Field(hint: "Or type the 17 letters and numbers", text: $text, id: "vin", caps: .characters).padding(.top, 14).focused($isTyping)
            if let problem { Para(problem).padding(.top, 10).accessibilityIdentifier("vin-problem") }
            else if text.count >= 17, vin == nil { Hint("That isn\u{2019}t a full car number yet. It has 17 letters and numbers.").padding(.top, 10) }
            else if let vin, !vin.isLikelyReal { Hint("One character may be wrong. Please compare it with your car.").padding(.top, 10) }
            SectionTitle("Where to find it")
            Card {
                Fact(label: "Windshield", text: "Bottom corner on the driver\u{2019}s side, seen from outside")
                Fact(label: "Driver\u{2019}s door", text: "On the sticker you see when the door is open")
                Fact(label: "Papers", text: "On your insurance card, called VIN")
            }
        }, foot: {
            VStack(spacing: 10) {
                Text("Looking it up sends this number, and nothing else, to the US road safety agency.").type(15).foregroundStyle(Look.soft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Button(isLooking ? "Looking it up" : "Look it up") { look() }.buttonStyle(.main).disabled(vin == nil || isLooking).accessibilityIdentifier("look-up")
            }
        })
        .task {
            camera.engine.onText = { lines in
                let found = lines.flatMap(VIN.find(in:)).first(where: \.isLikelyReal)
                if let found { Task { @MainActor in if text.isEmpty { text = found.text; UINotificationFeedbackGenerator().notificationOccurred(.success) } } }
            }
            await camera.start()
        }
        .onDisappear { camera.stop() }
        .onAppear { if Launch.isStill, !Launch.isDenied { text = "1N4BL4BVXKC000000" } }
    }
    private var refused: some View {
        VStack(spacing: 14) {
            Text("The camera is turned off for Dashwise. You can type the number below.").font(Letters.fixed(16.5, 560)).multilineTextAlignment(.center)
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

/// Honest about a car whose manual we haven't read.
struct NotCoveredScreen: View {
    @Environment(AppModel.self) private var app
    let id: UUID
    var done: (() -> Void)? = nil
    var body: some View {
        Screen("We don\u{2019}t have this car\u{2019}s manual yet", hasBack: done == nil, bar: { EmptyView() }, page: {
            Para("You still get help, but it is general: what several carmakers agree on. Your car may do some things differently, so check its own manual too.").padding(.bottom, 18)
            Card {
                Tell(icon: "checkmark", title: "What works", detail: "Common lights, photos, roadside steps, saving what you saw and the page for your mechanic", color: Look.green)
                Tell(icon: "minus", title: "What\u{2019}s missing", detail: "Your car\u{2019}s own messages, buttons, fluids and service plan", color: Look.soft)
            }
            SectionTitle("Cars with their own manual")
            Card { ForEach(app.library.guides) { g in Tell(icon: "car", title: "\(g.make ?? "") \(g.model ?? "")", detail: g.id.hasPrefix("toyota") || g.id.hasPrefix("honda-cr") ? "Gas engine" : nil, trailing: g.yearsText) } }
        }, foot: {
            if let done { Button("Use general help", action: done).buttonStyle(.main).accessibilityIdentifier("use-general") }
            else { Button("Got it") { app.back() }.buttonStyle(.main) }
        })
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
        Screen(car?.fullName ?? "About this car", page: {
            FieldLabel("Name it, if you like").padding(.top, -14); Field(hint: "Like: Mom\u{2019}s car", text: $nickname, id: "nickname", caps: .words)
            FieldLabel(app.garage.usesKilometers ? "Kilometers driven" : "Miles driven"); Field(hint: "The long number near your speed", text: $miles, id: "miles", keyboard: .numberPad)
            if versions.count > 1 {
                FieldLabel("Which one is it?")
                Card {
                    ForEach(versions, id: \.self) { v in
                        let on = version == v
                        Row { version = on ? nil : v } label: { RowLabel(title: v, hasChevron: false) { Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 23)).foregroundStyle(on ? Look.blue : Look.edge) } }.accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            FieldLabel("Car number (VIN), if you want it on reports"); Field(hint: "17 letters and numbers", text: $vin, id: "edit-vin", caps: .characters)
            Toggle(isOn: $isShort) { Text("It\u{2019}s a rental or borrowed").type(17) }.tint(Look.blue).padding(.vertical, 18)
            Hint("This stays on your phone.")
        }, foot: {
            Button("Save") {
                app.keeper.change(id) { c in
                    c.nickname = nickname.isEmpty ? nil : nickname; c.version = version; c.isShortStay = isShort; c.vin = VIN(vin)?.text
                    let m = app.toMiles(miles)
                    if m != c.miles { c.miles = m; c.milesDate = .now }
                }
                dismiss()
            }
            .buttonStyle(.main).disabled(!vin.isEmpty && VIN(vin) == nil).accessibilityIdentifier("save-car")
        })
        .onAppear { if let car { nickname = car.nickname ?? ""; miles = app.fromMiles(car.miles); vin = car.vin ?? ""; version = car.version; isShort = car.isShortStay } }
    }
}
