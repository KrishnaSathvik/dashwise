import DashwiseKit
import SwiftUI

struct ServiceScreen: View {
    @Environment(AppModel.self) private var app
    let id: UUID
    @State private var logging: ServiceItem?
    @State private var isAddingOther = false
    var body: some View {
        if let car = app.garage.cars.first(where: { $0.id == id }) {
            let guide = app.library.guide(car.guide), done = app.garage.services(of: id)
            let due = ServiceDue.list(guide.service(version: car.version), done: done, miles: car.miles)
            Screen { Text(car.shortName) } dash: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Service").font(Archivo.fixed(33, 720, 96)).tracking(-0.8)
                    Button { app.cover = .editCar(id) } label: { HStack(spacing: 10) { Text(car.miles.map(app.miles) ?? "Add your miles").font(Archivo.fixed(21, 640, 112)); Text("Update").type(15.5, 600).underline() } }.buttonStyle(Quiet()).accessibilityIdentifier("update-miles")
                }
                .foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Look.side).padding(.top, 2).padding(.bottom, 24)
            } page: {
                if due.isEmpty {
                    Text(guide.isGeneral ? "We don\u{2019}t have this car\u{2019}s service plan" : guide.make == "Toyota" ? "Toyota keeps the plan in a separate book" : "This car tells you when").headline(26).padding(.top, 24)
                    Para(guide.isGeneral ? "Its own manual has the dates. You can still write down what was done." : "Its owner\u{2019}s manual gives no dates, so we don\u{2019}t either. Ask your dealer, and write down here what was done.").padding(.top, 8).padding(.bottom, 14)
                } else {
                    if car.miles == nil { Para("Add your miles to see what is due.").padding(.top, 20) }
                    section("Now", due.filter { $0.standing == .overdue }, car); section("Coming up", due.filter { $0.standing == .soon }, car); section("Later", due.filter { $0.standing == .later }, car); section("The plan", due.filter { $0.standing == .unknown }, car)
                }
                if !done.isEmpty {
                    SectionTitle("Done"); Rule()
                    ForEach(done) { d in RowLabel(d.name, detail: [d.date.shortDay, d.miles.map(app.miles), d.cost.map { $0.formatted(.currency(code: "USD").precision(.fractionLength(0))) }].compactMap { $0 }.joined(separator: ", "), hasChevron: false); Rule() }
                }
                if let s = due.first?.item.source { SourceLine(source: Source(car: car.guide, pages: s.pages, section: s.section, url: s.url), text: "\(guide.make ?? "") owner\u{2019}s manual").padding(.top, 6) }
            } foot: { Button("Write down a service") { isAddingOther = true }.buttonStyle(.main).accessibilityIdentifier("log-service") }
            .task { if Launch.open == "service:write" { logging = due.first?.item } }
            .sheet(item: $logging) { LogService(car: car, item: $0, items: []) }
            .sheet(isPresented: $isAddingOther) { LogService(car: car, item: nil, items: guide.service(version: car.version)) }
        }
    }
    @ViewBuilder private func section(_ title: String, _ list: [ServiceDue], _ car: Car) -> some View {
        if !list.isEmpty {
            SectionTitle(title); Rule()
            ForEach(list.sorted { ($0.dueMiles ?? .max, $0.item.name) < ($1.dueMiles ?? .max, $1.item.name) }) { d in Row(id: "due-" + d.id) { logging = d.item } label: { RowLabel(d.item.shortName, detail: when(d, car), isStrong: title == "Now") } }
        }
    }
    private func when(_ d: ServiceDue, _ car: Car) -> String {
        let verb = d.item.kind == "check" ? "Have it checked" : d.item.kind == "rotate" ? "Move them" : "Replace"
        var parts: [String] = []
        if let m = d.dueMiles { parts.append("at \(app.miles(m))") }
        if let t = d.dueDate { parts.append("by \(t.formatted(.dateTime.month(.abbreviated).year()))") }
        if !parts.isEmpty, d.standing != .unknown { return verb + " " + parts.joined(separator: " or ") + (d.last == nil ? "" : ". Last done \(d.last!.date.formatted(.dateTime.month(.abbreviated).year()))") }
        var every: [String] = []
        if let m = d.item.everyMiles { every.append(app.miles(m)) }
        if let m = d.item.everyMonths { every.append("\(m) months") }
        return every.isEmpty ? (d.item.hard ?? verb) : verb + " every " + every.joined(separator: " or ")
    }
}

private struct LogService: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let car: Car
    let item: ServiceItem?
    let items: [ServiceItem]
    @State private var picked: ServiceItem?
    @State private var name = ""
    @State private var date = Date.now
    @State private var miles = ""
    @State private var cost = ""
    var body: some View {
        let what = item ?? picked
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) { Text(what?.shortName ?? "What was done?").headline(26); Spacer(); Button { dismiss() } label: { Glyph(.close, size: 22).frame(width: 44, height: 34, alignment: .topTrailing) }.accessibilityLabel("Close") }.padding(.top, 22)
                if let h = item?.hard { Para(h.hasSuffix(".") ? h : "If you use the car hard: \(h.lowercasedFirst).", size: 15.5).foregroundStyle(Look.soft).padding(.top, 8) }
                if item == nil {
                    Field(hint: "Like: new wiper blades", text: $name, id: "service-name").padding(.top, 14)
                    if !items.isEmpty { Menu { ForEach(items) { i in Button(i.shortName) { picked = i; name = i.shortName } } } label: { Text("Or pick from the plan").type(16, 620).underline().foregroundStyle(Look.ink).frame(minHeight: 46) } }
                }
                DatePicker(selection: $date, in: ...Date.now, displayedComponents: .date) { Text("Date").type(17, 560) }.tint(Look.ink).padding(.vertical, 12)
                HStack(alignment: .top, spacing: 12) {
                    labelled(app.garage.usesKilometers ? "Kilometers then" : "Miles then") { Field(hint: "Like 46000", text: $miles, id: "service-miles", keyboard: .numberPad) }
                    labelled("Cost, if you like") { Field(hint: "Like 60", text: $cost, id: "service-cost", keyboard: .decimalPad) }
                }
                Button("Save it") {
                    let m = app.toMiles(miles)
                    app.keeper.change { g in
                        g.services.append(ServiceDone(car: car.id, item: what?.id ?? "other", name: what?.shortName ?? name, date: date, miles: m, cost: Double(cost.replacingOccurrences(of: ",", with: "."))))
                        if let m, let i = g.cars.firstIndex(where: { $0.id == car.id }), m > (g.cars[i].miles ?? 0) { g.cars[i].miles = m; g.cars[i].milesDate = .now }
                    }
                    dismiss()
                }
                .buttonStyle(.main).disabled(what == nil && name.trimmingCharacters(in: .whitespaces).isEmpty).padding(.top, 18).accessibilityIdentifier("save-service")
            }
            .padding(.horizontal, Look.side).padding(.bottom, 20)
        }
        .foregroundStyle(Look.ink).presentationDetents([.medium, .large]).presentationBackground(Look.page).environment(\.colorScheme, .light)
        .onAppear { miles = app.fromMiles(car.miles) }
    }
    private func labelled(_ s: String, @ViewBuilder _ field: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 7) { Text(s).type(15, 620); field() }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct RecallsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL
    let id: UUID
    private enum Status: Equatable { case waiting, loading, done([Recall]), offline, unknown, busy }
    @State private var status = Status.waiting
    @State private var opened: String?
    var body: some View {
        if let car = app.garage.cars.first(where: { $0.id == id }) {
            Screen { Text(car.shortName) } dash: {
                Text("Safety recalls").font(Archivo.fixed(33, 720, 96)).tracking(-0.8).foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Look.side).padding(.top, 2).padding(.bottom, 24)
            } page: {
                switch status {
                case .waiting:
                    Text("Did the carmaker find a safety problem?").headline(27).padding(.top, 24)
                    Para("A recall means the carmaker must fix a safety problem for free. We ask the US road safety agency for the list for a \(car.fullName). Only the year, make and model are sent.").padding(.top, 10)
                case .loading:
                    Para("Asking the road safety agency.").padding(.top, 24); ProgressView().tint(Look.ink).padding(.top, 20)
                case let .done(list):
                    if list.isEmpty {
                        Text("No recalls listed").headline(27).padding(.top, 24).accessibilityIdentifier("no-recalls")
                        Para("The agency has none for a \(car.fullName) today. New ones can appear at any time.").padding(.top, 10)
                    } else {
                        Text(list.count == 1 ? "1 recall for this model" : "\(list.count) recalls for this model").headline(27).padding(.top, 24).accessibilityIdentifier("recall-count")
                        Para("Your own car may not be affected, or may be fixed already. Check it with your car number.").padding(.top, 8).padding(.bottom, 12)
                        Rule()
                        ForEach(list) { row($0) }
                        Para("Open one to read it in the agency\u{2019}s own words.", size: 15).foregroundStyle(Look.soft).padding(.top, 12)
                    }
                case .offline: problem("No connection", "Recalls come from a government list on the internet. Try again when you have a signal.")
                case .unknown: problem("The agency doesn\u{2019}t know this name", "Check how your car\u{2019}s model is written, or look it up with your car number.")
                case .busy: problem("The list didn\u{2019}t answer", "Try again in a few minutes.")
                }
            } foot: {
                VStack(spacing: 10) {
                    if case .done = status {} else { Button(status == .waiting ? "Check for recalls" : "Try again") { load(car) }.buttonStyle(.main).disabled(status == .loading).accessibilityIdentifier("check-recalls") }
                    if case .done = status { Button("Check my exact car online") { openURL(Recall.checkPage) }.buttonStyle(.main).accessibilityIdentifier("check-vin") }
                }
            }
            .task { if Launch.isStill { load(car) } }
        }
    }
    private func problem(_ t: String, _ d: String) -> some View { VStack(alignment: .leading, spacing: 10) { Text(t).headline(27).accessibilityIdentifier("recall-problem"); Para(d) }.padding(.top, 24) }
    private func load(_ car: Car) {
        status = .loading
        Task {
            do { status = .done(try await Lookup.recalls(make: car.make, model: car.model, year: car.year)) }
            catch Lookup.Problem.noConnection { status = .offline } catch Lookup.Problem.notFound { status = .unknown } catch { status = .busy }
        }
    }
    private func row(_ r: Recall) -> some View {
        let open = opened == r.id
        return VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(.easeOut(duration: 0.2)) { opened = open ? nil : r.id } } label: {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(r.part).type(18, 640).multilineTextAlignment(.leading)
                        Text([r.date?.shortDay, r.parkIt ? "Don\u{2019}t drive it" : r.parkOutside ? "Park outside" : nil].compactMap { $0 }.joined(separator: ". ")).type(15).foregroundStyle(Look.soft)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Chevron().rotationEffect(.degrees(open ? -90 : 90))
                }
                .foregroundStyle(Look.ink).padding(.vertical, 13).contentShape(.rect)
            }
            .buttonStyle(Quiet()).accessibilityIdentifier("recall")
            if open {
                VStack(alignment: .leading, spacing: 12) {
                    if r.parkIt { Text("The agency says not to drive the car until this is fixed.").type(17, 680) } else if r.parkOutside { Text("The agency says to park outside, away from buildings, until this is fixed.").type(17, 680) }
                    if !r.risk.isEmpty { named("The danger", r.risk) }
                    if !r.remedy.isEmpty { named("The fix", r.remedy) }
                    if !r.summary.isEmpty { named("What is wrong", r.summary) }
                    Text("Recall number \(r.id)").type(14.5).foregroundStyle(Look.soft)
                }
                .padding(.bottom, 16)
            }
            Rule()
        }
    }
    private func named(_ t: String, _ d: String) -> some View { VStack(alignment: .leading, spacing: 3) { Text(t).type(15, 680); Para(d, size: 16) } }
}

struct FactsScreen: View {
    @Environment(AppModel.self) private var app
    let id: UUID
    var body: some View {
        let g = app.guide(of: id)
        Screen { Text(app.garage.cars.first { $0.id == id }?.shortName ?? "") } dash: {
            Text("Tires, fuel and fluids").font(Archivo.fixed(33, 720, 96)).tracking(-0.8).foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Look.side).padding(.top, 2).padding(.bottom, 24)
        } page: {
            ForEach(g.allSpecs) { s in
                VStack(alignment: .leading, spacing: 4) {
                    Text(s.name).type(15, 620).foregroundStyle(Look.soft)
                    Text(s.value).type(20, 660).tracking(-0.2).fixedSize(horizontal: false, vertical: true)
                    if let n = s.note { Para(n, size: 15.5) }
                }
                .padding(.vertical, 14)
                Rule()
            }
            if let s = g.allSpecs.first?.source { SourceLine(source: Source(car: g.id, pages: s.pages, section: s.section, url: s.url)).padding(.top, 6) }
        }
    }
}

/// Reads fault codes through a small reader plugged into the car.
struct ReaderScreen: View {
    @Environment(AppModel.self) private var app
    @State private var plug = Plug()
    var body: some View {
        Screen { Text("Plug-in reader") } dash: { PlugPicture().padding(.top, 8).padding(.bottom, 26) } page: { content } foot: { foot }
            .onDisappear { plug.stop() }
            .task { if Launch.reader != nil || (Launch.isDenied && Launch.open == "reader") { plug.search() } }
    }
    @ViewBuilder private var content: some View {
        switch plug.status {
        case .idle:
            Text("Ask your car what it noticed").headline().padding(.top, 24)
            Para("When the check engine light is on, the car keeps a code that says why. A small Bluetooth reader, sold at car part stores, lets your phone read it.").padding(.top, 10).padding(.bottom, 14)
            Steps(steps: ["Get a reader that says it works with iPhone", "Park, and set the parking brake", "Plug it in under the dash, near your knees", "Switch the car on, then search"])
            Para("Dashwise only reads. It can\u{2019}t change or clear anything in your car.", size: 15.5).foregroundStyle(Look.soft).padding(.top, 14)
        case .searching:
            Text(plug.found.isEmpty ? "Looking for your reader" : "Which one is yours?").headline().padding(.top, 24).padding(.bottom, 12)
            if plug.found.isEmpty { Para("Keep the phone near the reader, with the car switched on."); ProgressView().tint(Look.ink).padding(.top, 22) }
            else { Rule(); ForEach(plug.found) { f in Row { plug.connect(f) } label: { RowLabel(f.name, isStrong: true) } } }
        case let .connecting(name): wait("Connecting to \(name)", "This takes a few seconds.")
        case .reading: wait("Reading your car", "Leave the car switched on.")
        case .done: results
        case .off: say("Bluetooth is off", "Turn it on in Control Center, then search again.")
        case .refused: say("Dashwise can\u{2019}t use Bluetooth", "Turn it on for Dashwise in Settings. It is only used to talk to your reader.")
        case .missing: say("No Bluetooth here", "This device can\u{2019}t talk to a reader.")
        case let .failed(f):
            switch f {
            case .nothingFound: say("We didn\u{2019}t find a reader", "Check that its light is on, the car is switched on, and that it is made for iPhone. Many cheap ones only work with Android.")
            case .notAReader: say("That one didn\u{2019}t answer", "It may be connected to another app, or not be made for iPhone.")
            case .carOff: say("The car didn\u{2019}t answer", "Switch the car on and try again. The engine doesn\u{2019}t have to run.")
            case .garbled: say("We got an answer we can\u{2019}t trust", "So we don\u{2019}t show it. Unplug the reader, plug it in again and retry.")
            case .lost: say("The connection dropped", "Keep the phone close and try again.")
            }
        }
    }
    private func say(_ t: String, _ d: String) -> some View { VStack(alignment: .leading, spacing: 10) { Text(t).headline().accessibilityIdentifier("reader-problem"); Para(d) }.padding(.top, 24) }
    private func wait(_ t: String, _ d: String) -> some View { VStack(alignment: .leading, spacing: 10) { Text(t).headline(); Para(d); ProgressView().tint(Look.ink).padding(.top, 14) }.padding(.top, 24) }

    @ViewBuilder private var results: some View {
        if let f = plug.faults {
            let now = f.stored, maybe = f.pending.filter { !f.stored.contains($0) }, old = f.permanent.filter { !f.stored.contains($0) && !f.pending.contains($0) }
            if now.isEmpty, maybe.isEmpty, old.isEmpty {
                Text(f.unread.isEmpty ? "The car has no codes stored" : "We couldn\u{2019}t read everything").headline().padding(.top, 24).accessibilityIdentifier("reader-title")
                Para(f.unread.isEmpty ? "It covers the engine and what cleans the exhaust. Brakes, airbags and tires keep their own codes, so a light can still be right." : "The car didn\u{2019}t give every list, so there may be codes we can\u{2019}t see.").padding(.top, 10)
            } else {
                Text(now.count + maybe.count + old.count == 1 ? "Your car stored 1 code" : "Your car stored \(now.count + maybe.count + old.count) codes").headline().padding(.top, 24).accessibilityIdentifier("reader-title")
                Para("A code says what the car noticed. It doesn\u{2019}t say which part to replace.").padding(.top, 8).padding(.bottom, 12)
                Rule()
                ForEach(now) { code($0, nil) }; ForEach(maybe) { code($0, "Seen once. Not confirmed yet.") }; ForEach(old) { code($0, "Kept until the car sees it is fixed.") }
                if !f.unread.isEmpty { Para("The car didn\u{2019}t give every list, so there may be more.", size: 15.5).foregroundStyle(Look.soft).padding(.top, 12) }
            }
            if let l = plug.live {
                SectionTitle("Right now"); Rule()
                if let v = l.batteryVolts { Fact(label: "Battery", text: "\(v.formatted(.number.precision(.fractionLength(1)))) volts") }
                if let t = l.coolantFahrenheit, let c = l.coolantCelsius { Fact(label: "Engine heat", text: app.garage.usesKilometers ? "\(c) \u{00B0}C" : "\(t) \u{00B0}F") }
                if let r = l.rpm { Fact(label: "Engine", text: r == 0 ? "Not running" : "\(r.formatted()) turns a minute") }
                if let p = l.fuelPercent { Fact(label: "Fuel", text: "\(p)% full") }
            }
        }
    }
    private func code(_ c: FaultCode, _ extra: String?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) { Text(app.library.codes[c]?.meaning ?? c.area).type(18, 640).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 12); Text(c.code).type(17, 680, width: 112) }
            Text(app.library.codes[c] == nil ? (c.isMakerSpecific ? "Only this carmaker uses this code. A dealer or mechanic can look it up." : "A mechanic can look this code up.") : (extra ?? c.area)).type(15).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 13).overlay(alignment: .bottom) { Rule() }
    }

    @ViewBuilder private var foot: some View {
        switch plug.status {
        case .done:
            if let f = plug.faults, !(f.stored + f.pending + f.permanent).isEmpty {
                Button("Save for the mechanic") {
                    let codes = Array(Set(f.stored + f.pending + f.permanent)).map(\.code).sorted()
                    if let id = app.save(lights: f.checkEngineOn == true ? [LitLight("engine", state: 0)] : [], messages: codes.map { "Code \($0)" }, urgency: .soon) { app.swap(.incident(id)) }
                }.buttonStyle(.main).accessibilityIdentifier("save-codes")
            } else { Button("Done") { app.back() }.buttonStyle(.main) }
        case .refused: Button("Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }.buttonStyle(.main)
        case .searching, .connecting, .reading: Button("Stop") { plug.stop() }.buttonStyle(.outlined)
        default: Button(plug.status == .idle ? "Search for my reader" : "Search again") { plug.search() }.buttonStyle(.main).accessibilityIdentifier("search-reader")
        }
    }
}

/// The plug every car since 1996 has under the dash.
private struct PlugPicture: View {
    var body: some View {
        Canvas { c, s in
            let w: CGFloat = 214, h: CGFloat = 84, x = (s.width - w) / 2, y: CGFloat = 10
            let shell = Path { p in p.move(to: CGPoint(x: x + 10, y: y)); p.addLine(to: CGPoint(x: x + w - 10, y: y)); p.addQuadCurve(to: CGPoint(x: x + w, y: y + 12), control: CGPoint(x: x + w, y: y)); p.addLine(to: CGPoint(x: x + w - 18, y: y + h - 8)); p.addQuadCurve(to: CGPoint(x: x + w - 28, y: y + h), control: CGPoint(x: x + w - 20, y: y + h)); p.addLine(to: CGPoint(x: x + 28, y: y + h)); p.addQuadCurve(to: CGPoint(x: x + 18, y: y + h - 8), control: CGPoint(x: x + 20, y: y + h)); p.addLine(to: CGPoint(x: x, y: y + 12)); p.addQuadCurve(to: CGPoint(x: x + 10, y: y), control: CGPoint(x: x, y: y)) }
            c.fill(shell, with: .color(Color(hex: 0x1B1B1F))); c.stroke(shell, with: .color(Color(hex: 0xB9BBC3)), lineWidth: 2.5)
            for r in 0..<2 { for i in 0..<8 { c.fill(Path(roundedRect: CGRect(x: x + 34 + CGFloat(i) * 19.5, y: y + 20 + CGFloat(r) * 30, width: 9, height: 14), cornerRadius: 1.5), with: .color(Color(hex: 0x8D8F98))) } }
            c.draw(Text("Under the dash, near your knees").font(Archivo.fixed(14.5, 560)).foregroundStyle(Look.dim), at: CGPoint(x: s.width / 2, y: y + h + 22))
        }
        .frame(height: 130).accessibilityHidden(true)
    }
}

struct SettingsScreen: View {
    @Environment(AppModel.self) private var app
    @State private var name = ""
    @State private var number = ""
    @State private var isErasing = false
    var body: some View {
        Screen { Text("Settings") } dash: { Color.clear.frame(height: 12) } page: {
            Text("Who helps you on the road?").type(22, 700).tracking(-0.22).padding(.top, 24)
            Para("Your insurance, auto club or a friend. It shows when you tap \u{201C}Call for help\u{201D}.", size: 15.5).foregroundStyle(Look.soft).padding(.top, 5).padding(.bottom, 12)
            Field(hint: "Name", text: $name, id: "help-name", caps: .words)
            Field(hint: "Phone number", text: $number, id: "help-number", keyboard: .phonePad).padding(.top, 10)
            SectionTitle("Distances").padding(.bottom, 4)
            HStack(spacing: 8) { unit("Miles", false); unit("Kilometers", true) }
            SectionTitle("About Dashwise")
            Rule()
            Row(id: "about") { app.open(.about) } label: { RowLabel("Where the answers come from") }
            Row(id: "offline") { app.open(.offline) } label: { RowLabel("Works without internet") }
            SectionTitle("Your data")
            Para("Your cars, notes and photos stay on this phone. No account, no ads, no tracking.", size: 16).padding(.bottom, 8)
            Button { isErasing = true } label: { Text("Erase everything").type(16.5, 620).underline().frame(minHeight: 50) }.buttonStyle(Quiet()).accessibilityIdentifier("erase")
        }
        .onAppear { name = app.garage.helpName; number = app.garage.helpNumber }
        .onDisappear { store() }
        .onChange(of: number) { store() }
        .confirmationDialog("Erase everything in Dashwise?", isPresented: $isErasing, titleVisibility: .visible) {
            Button("Erase everything", role: .destructive) { name = ""; number = ""; app.photo = nil; app.keeper.eraseAll(); app.home() }
        } message: { Text("All cars, warnings, photos and service notes. This can\u{2019}t be undone.") }
    }
    private func store() { app.keeper.change { $0.helpName = name; $0.helpNumber = number } }
    private func unit(_ t: String, _ km: Bool) -> some View {
        let on = app.garage.usesKilometers == km
        return Button { app.keeper.change { $0.usesKilometers = km } } label: { Text(t).type(16.5, 640).foregroundStyle(on ? .white : Look.ink).frame(maxWidth: .infinity, minHeight: 48).background(on ? Look.ink : .white, in: .rect(cornerRadius: 10)).overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(on ? Look.ink : Look.edge, lineWidth: 1.5) } }
            .buttonStyle(Quiet()).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("unit-" + t)
    }
}

struct AboutScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL
    var body: some View {
        Screen { Text("Where the answers come from") } dash: { Color.clear.frame(height: 12) } page: {
            Text("From the owner\u{2019}s manuals").headline().padding(.top, 24)
            Para("We read each car\u{2019}s official manual and wrote the answers again in plain words. Every answer shows where to find it. How urgent it is comes from what the manual tells you to do, never from the color alone.").padding(.top, 10).padding(.bottom, 12)
            Rule()
            ForEach(app.library.guides) { g in if let b = g.manual { Row { if let u = b.url.flatMap(URL.init(string:)) { openURL(u) } } label: { RowLabel(b.title, detail: b.read.map { "Read on \(SourceScreen.day($0))" }) } } }
            SectionTitle("For other cars")
            Para("We only say what at least two of these manuals, or one and a US government source, agree on. When they differ, you get the more careful advice.")
            SectionTitle("What Dashwise can\u{2019}t do")
            Para("It can\u{2019}t see or hear your car. It can\u{2019}t tell you that a car is safe to drive, or which part is broken. If something feels wrong, stop somewhere safe and get help.")
            SectionTitle("Photos")
            Para("The phone looks for lit symbols and compares them with our drawings. In our test on 12 real photos it noticed about 7 of 10 lights, so please check what it found and add what it missed.")
            SectionTitle("Not connected to any carmaker")
            Para("Car names belong to their owners. The light drawings are our own, based on standard symbols and Material Design Icons (Apache 2.0 license). The typeface is Archivo (Open Font License).", size: 15.5).foregroundStyle(Look.soft)
        }
    }
}
