import DashwiseKit
import SwiftUI

/// Add your car: the make, then the model. Everyone finds their own make, also when we haven't read that car's manual.
struct AddCarFlow: View {
    enum Step: Equatable { case make, model(String), form(String), year(String), vin, notCovered(UUID) }
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    var startsWithVIN = false
    @State private var step = Step.make
    @State private var past: [Step] = []

    var body: some View {
        Group {
            switch step {
            case .make: MakeScreen(go: go)
            case let .model(make): ModelScreen(make: make, pick: pick) { go(.form(make)) }
            case let .form(make): FormScreen(make: make, add: add)
            case let .year(id): YearScreen(guide: app.library.guide(id)) { add(app.library.guide(id), year: $0) }
            case .vin: VINScreen(add: add)
            case let .notCovered(id): NotCoveredScreen(id: id) { dismiss() }
            }
        }
        .environment(\.goBack, { if let last = past.popLast() { step = last } else { dismiss() } })
        .onAppear {
            if startsWithVIN { step = .vin }
            #if DEBUG
            guard past.isEmpty, step == .make, let open = Launch.open else { return }
            let name = open.split(separator: ":").dropFirst().first.map(String.init) ?? ""
            if open.hasPrefix("make:") { step = .model(name) } else if open.hasPrefix("other:") { step = .form(name) } else if open.hasPrefix("year:") { step = .year(name) }
            #endif
        }
    }
    private func go(_ next: Step) { past.append(step); step = next }
    private func pick(_ g: Guide) { if (g.years ?? []).count > 1 { go(.year(g.id)) } else { add(g, year: g.years?.first ?? 0) } }
    private func add(_ g: Guide, year: Int) { add(Car(make: g.make ?? "", model: g.model ?? "", year: year, guide: g.id)) }
    private func add(_ car: Car) {
        past = []
        app.changeCar { $0.cars.append(car); $0.current = car.id }
        if car.guide == nil { step = .notCovered(car.id) } else { dismiss() }
    }
}

private struct MakeScreen: View {
    @Environment(\.dynamicTypeSize) private var textSize
    let go: (AddCarFlow.Step) -> Void
    @Environment(AppModel.self) private var app
    private static let makes = ["Acura", "Audi", "BMW", "Buick", "Cadillac", "Chevrolet", "Chrysler", "Dodge", "Ford", "Genesis", "GMC", "Honda", "Hyundai", "Infiniti", "Jeep", "Kia", "Lexus", "Lincoln", "Mazda", "Mercedes-Benz", "Mini", "Mitsubishi", "Nissan", "Porsche", "Ram", "Rivian", "Subaru", "Tesla", "Toyota", "Volkswagen", "Volvo"]
    var body: some View {
        Screen("What do you drive?", page: {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: textSize.isAccessibilitySize ? 2 : 3), spacing: 8) {
                ForEach(Self.makes, id: \.self) { m in tile(m, "make-" + m) { go(app.library.guides.contains { $0.make == m } ? .model(m) : .form(m)) } }
                tile("Other", "make-other") { go(.form("")) }
            }
            .padding(.horizontal, 16 - Look.side)
        }, foot: {
            Button { go(.vin) } label: { IconLabel(.camera, "Scan the VIN instead") }.buttonStyle(.tinted).accessibilityIdentifier("scan-vin")
        })
    }
    private func tile(_ name: String, _ id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(name).type(16, 540).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 52).background(Look.card, in: .rect(cornerRadius: Look.Corner.tile)).contentShape(.rect) }
            .buttonStyle(Quiet()).accessibilityIdentifier(id)
    }
}

/// The models of this make whose manual we have read, and one row for all the others.
private struct ModelScreen: View {
    @Environment(AppModel.self) private var app
    let make: String
    let pick: (Guide) -> Void
    let other: () -> Void
    var body: some View {
        Screen("Which \(make) is it?") {
            Card {
                ForEach(app.library.guides.filter { $0.make == make }) { g in
                    Row(id: "pick-" + g.id) { pick(g) } label: { RowLabel("\(g.yearsText) \(g.model ?? "")", detail: "Answers from its own manual") }
                }
                Row(id: "pick-other", action: other) { RowLabel("Another \(make), or another year", detail: "General advice for any car") }
            }
        }
    }
}

private struct YearScreen: View {
    let guide: Guide
    let pick: (Int) -> Void
    var body: some View {
        Screen("Which year is it?") {
            Card { ForEach((guide.years ?? []).reversed(), id: \.self) { y in Row(id: "year-\(y)") { pick(y) } label: { RowLabel(String(y)) } } }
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

private struct FormScreen: View {
    @Environment(AppModel.self) private var app
    /// Empty when it wasn't on the list.
    let make: String
    let add: (Car) -> Void
    @State private var typedMake = ""
    @State private var year = ""
    @State private var model = ""
    private var yearNumber: Int? { Int(year).flatMap { (1980...Calendar.current.component(.year, from: .now) + 1).contains($0) ? $0 : nil } }
    private var name: String { (make.isEmpty ? typedMake : make).trimmingCharacters(in: .whitespaces) }
    var body: some View {
        Screen(make.isEmpty ? "What do you drive?" : "Which \(make) is it?", page: {
            VStack(spacing: 12) {
                if make.isEmpty { Field(hint: "Make, like Suzuki", text: $typedMake, id: "make", caps: .words) }
                Field(hint: make == "Ford" ? "Model, like Escape" : "Model", text: $model, id: "model", caps: .words)
                Field(hint: "Year, like 2017", text: $year, id: "year", keyboard: .numberPad)
            }
            if year.count >= 4, yearNumber == nil { Hint("Check the year.").padding(.top, 10) }
            SectionTitle("What you get")
            Card {
                Tell(icon: "lightbulb", title: "What each light means", detail: "General advice, unless we have read this car\u{2019}s manual")
                Tell(icon: "exclamationmark.shield", title: "Safety recalls for this car")
                Tell(icon: "wrench.and.screwdriver", title: "A place for its service history")
            }
        }, foot: {
            Button("Add this car") {
                guard let y = yearNumber else { return }
                let m = model.trimmingCharacters(in: .whitespaces)
                add(Car(make: name, model: m, year: y, guide: app.library.guide(make: name, model: m, year: y)?.id))
            }
            .buttonStyle(.main).disabled(yearNumber == nil || name.isEmpty || model.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityIdentifier("add-car")
        })
    }
}

/// The VIN, the 17 characters on the car. Read by camera or typed, looked up only after the driver agrees.
private struct VINScreen: View {
    @Environment(AppModel.self) private var app
    let add: (Car) -> Void
    @State private var camera = Camera()
    @State private var text = ""
    @State private var isLooking = false
    @State private var problem: String?
    @FocusState private var isTyping: Bool

    private var vin: VIN? { VIN(text) }
    var body: some View {
        Screen("Scan your VIN", page: {
            Hint("The VIN is your car\u{2019}s own number. It tells us the make, model and year.").padding(.top, -8).padding(.bottom, 14)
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
            else if text.count >= 17, vin == nil { Hint("That isn\u{2019}t a full VIN yet. It has 17 letters and numbers.").padding(.top, 10) }
            else if let vin, !vin.isLikelyReal { Hint("One character may be wrong. Please compare it with your car.").padding(.top, 10) }
            SectionTitle("Where to find it")
            Card {
                Fact(label: "Windshield", text: "Bottom corner on the driver\u{2019}s side, seen from outside")
                Fact(label: "Driver\u{2019}s door", text: "On the sticker you see when the door is open")
                Fact(label: "Papers", text: "On your insurance card or registration")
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
                if let guide, !isOther { add(Car(make: guide.make ?? d.make, model: guide.model ?? model, year: year, version: guide.version(engine: d.engine, drive: d.drive), vin: vin.text, guide: guide.id)) }
                else { add(Car(make: d.make, model: model, year: year, version: hint.isEmpty ? nil : hint.prefix(1).uppercased() + hint.dropFirst(), vin: vin.text)) }
            } catch Lookup.Problem.noConnection { problem = "No connection right now. Go back and pick your car by name instead." }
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
            Para("You still get answers, but they are general: what several carmakers agree on. Your car may do some things differently, so check its own manual too.").padding(.bottom, 18)
            Card {
                Tell(icon: "checkmark", title: "What works", detail: "Common lights, photos, help on the road, recalls, and a page for your mechanic", color: Look.green)
                Tell(icon: "minus", title: "What\u{2019}s missing", detail: "The messages, buttons, fluids and service plan for this car", color: Look.soft)
            }
            SectionTitle("Cars with their own manual")
            Card { ForEach(app.library.guides) { g in Tell(icon: "car", title: "\(g.make ?? "") \(g.model ?? "")", detail: g.id.hasPrefix("toyota") || g.id.hasPrefix("honda-cr") ? "Gas engine" : nil, trailing: g.yearsText) } }
        }, foot: {
            if let done { Button("Continue", action: done).buttonStyle(.main).accessibilityIdentifier("use-general") }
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
        let car = app.garage.cars.first { $0.id == id }, versions = app.guide(of: id).choices
        Screen(car?.fullName ?? "About this car", page: {
            FieldLabel("Nickname (optional)").padding(.top, -14); Field(hint: "Like: Mom\u{2019}s car", text: $nickname, id: "nickname", caps: .words)
            FieldLabel(app.garage.usesKilometers ? "Kilometers driven" : "Miles driven"); Field(hint: "The odometer, near your speed", text: $miles, id: "miles", keyboard: .numberPad)
            if versions.count > 1 {
                FieldLabel("Which one is it?")
                Card {
                    ForEach(versions, id: \.self) { v in
                        let on = version == v
                        Row { version = on ? nil : v } label: { RowLabel(title: v, hasChevron: false) { Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 23)).foregroundStyle(on ? Look.blue : Look.edge) } }.accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            FieldLabel("VIN (optional), for the page for your mechanic"); Field(hint: "17 letters and numbers", text: $vin, id: "edit-vin", caps: .characters)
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
