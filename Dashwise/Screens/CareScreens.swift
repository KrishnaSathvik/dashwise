import DashwiseKit
import SwiftUI

/// The manual's plan and what the driver wrote down. It never says what the car needs.
struct ServiceScreen: View {
    @Environment(AppModel.self) private var app
    let id: UUID
    @State private var logging: ServiceItem?
    @State private var isAddingOther = false
    var body: some View {
        if let car = app.garage.cars.first(where: { $0.id == id }) {
            let guide = app.library.guide(car.guide), done = app.garage.services(of: id)
            let plan = ServiceDue.list(guide.service(version: car.version), done: done, miles: car.miles).sorted { ($0.nextMiles ?? .max, $0.item.name) < ($1.nextMiles ?? .max, $1.item.name) }
            Screen("Service", page: {
                if plan.isEmpty {
                    Text(guide.isGeneral ? "We don\u{2019}t have this car\u{2019}s plan" : guide.make == "Toyota" ? "Toyota keeps the plan in a separate book" : "This car tells you when").type(20, 650).fixedSize(horizontal: false, vertical: true)
                    Para(guide.isGeneral ? "Its own manual has it. You can still keep a list of what was done." : "Its owner\u{2019}s manual gives no dates, so we don\u{2019}t either. Ask your dealer, and keep a list here of what was done.").padding(.top, 6)
                } else {
                    Hint("What the manual plans for a \(car.shortName). We can\u{2019}t see what your car needs.").padding(.top, -8).padding(.bottom, 14)
                    EngineCard(car: car, guide: guide)
                    Card { Row(id: "update-miles") { app.cover = .editCar(id) } label: { RowLabel("Your miles", detail: car.miles == nil ? "Add them to see what comes next in the plan" : "You typed these in", trailing: car.miles.map(app.miles)) } }
                    SectionTitle("The plan in the manual")
                    Hint("Tap one when it\u{2019}s done, to add it to your history.").padding(.top, -6).padding(.bottom, 10)
                    Card { ForEach(plan) { d in Row(id: "due-" + d.id) { logging = d.item } label: { RowLabel(d.item.shortName, detail: words(d)) } } }
                }
                if !done.isEmpty {
                    SectionTitle("Service history")
                    Card { ForEach(done) { d in RowLabel(d.name, detail: [d.date.shortDay, d.miles.map(app.miles), d.cost.map { $0.formatted(.currency(code: "USD").precision(.fractionLength(0))) }].compactMap { $0 }.joined(separator: ", "), hasChevron: false).overlay(alignment: .bottom) { Rule() } } }
                }
                if let s = plan.first?.item.source { SourceLine(source: Source(car: car.guide, pages: s.pages, section: s.section, url: s.url)).padding(.top, 8) }
            }, foot: { Button("Add a service") { isAddingOther = true }.buttonStyle(.main).accessibilityIdentifier("log-service") })
            .task { if Launch.open == "service:write" { logging = plan.first?.item } }
            .sheet(item: $logging) { LogService(car: car, item: $0, items: []) }
            .sheet(isPresented: $isAddingOther) { LogService(car: car, item: nil, items: guide.service(version: car.version)) }
        }
    }
    /// "Every 5,000 miles or 6 months. Next in the plan: 50,000 miles"
    private func words(_ d: ServiceDue) -> String {
        var every: [String] = []
        if let m = d.item.everyMiles { every.append(app.miles(m)) }
        if let m = d.item.everyMonths { every.append("\(m) months") }
        var out = every.isEmpty ? (d.item.hard ?? "See the manual") : (d.item.kind == "check" ? "Checked every " : "Every ") + every.joined(separator: " or ")
        var next: [String] = []
        if let m = d.nextMiles { next.append(app.miles(m)) }
        if let t = d.nextDate { next.append(t.formatted(.dateTime.month(.abbreviated).year())) }
        if !next.isEmpty { out += "\nNext in the plan: " + next.joined(separator: " or ") }
        return out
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
                HStack(alignment: .top) { Text(what?.shortName ?? "What was done?").headline(26); Spacer(); Button { dismiss() } label: { Glyph(.close, size: 18, color: Look.soft).frame(width: 44, height: 34, alignment: .topTrailing) }.accessibilityLabel("Close") }.padding(.top, 24)
                if let h = item?.hard { Hint(h.hasSuffix(".") ? h : "If you often tow, or drive in heat, dust or stop-and-go traffic: \(h.lowercasedFirst).").padding(.top, 6) }
                if item == nil {
                    Field(hint: "Like: new wiper blades", text: $name, id: "service-name").padding(.top, 14)
                    if !items.isEmpty { Menu { ForEach(items) { i in Button(i.shortName) { picked = i; name = i.shortName } } } label: { Text("Or pick from the plan").type(17, 500).foregroundStyle(Look.link).frame(minHeight: 46) } }
                }
                DatePicker(selection: $date, in: ...Date.now, displayedComponents: .date) { Text("Date").type(17) }.tint(Look.blue).padding(.vertical, 12)
                HStack(alignment: .top, spacing: 12) {
                    labelled(app.garage.usesKilometers ? "Kilometers" : "Miles") { Field(hint: "Like 46000", text: $miles, id: "service-miles", keyboard: .numberPad) }
                    labelled("Cost (optional)") { Field(hint: "Like 60", text: $cost, id: "service-cost", keyboard: .decimalPad) }
                }
                Button("Save", action: save)
                    .buttonStyle(.main).disabled(what == nil && name.trimmingCharacters(in: .whitespaces).isEmpty).padding(.top, 20).accessibilityIdentifier("save-service")
            }
            .padding(.horizontal, Look.side).padding(.bottom, 20)
        }
        .foregroundStyle(Look.ink).presentationDetents([.medium, .large]).presentationBackground(Look.page)
        .onAppear { miles = app.fromMiles(car.miles) }
    }
    private func save() {
        let m = app.toMiles(miles), what = item ?? picked
        app.keeper.change { g in
            g.services.append(ServiceDone(car: car.id, item: what?.id ?? "other", name: what?.shortName ?? name, date: date, miles: m, cost: Double(cost.replacingOccurrences(of: ",", with: "."))))
            if let m, let i = g.cars.firstIndex(where: { $0.id == car.id }), m > (g.cars[i].miles ?? 0) { g.cars[i].miles = m; g.cars[i].milesDate = .now }
        }
        dismiss()
    }
    private func labelled(_ s: String, @ViewBuilder _ field: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 7) { Text(s).type(15).foregroundStyle(Look.soft); field() }.frame(maxWidth: .infinity, alignment: .leading)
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
            Screen("Safety recalls", page: {
                switch status {
                case .waiting:
                    Blank(icon: "exclamationmark.shield", title: "Did the carmaker find a safety problem?", text: "A recall means the carmaker must fix it for free. We ask the US road safety agency for the list for a \(car.fullName).")
                    Card {
                        Tell(icon: "lock", title: "Only the year, make and model are sent")
                        Tell(icon: "car", title: "Your own car may not be on the list", detail: "You can check that next, with your VIN")
                    }
                    .padding(.top, 20)
                case .loading:
                    Para("Asking the road safety agency."); ProgressView().padding(.top, 20)
                case let .done(list):
                    if list.isEmpty {
                        Blank(icon: "doc.text.magnifyingglass", title: "No recalls listed", text: "The agency has none for a \(car.fullName) today. New ones can appear at any time.", id: "no-recalls")
                    } else {
                        Text(list.count == 1 ? "1 recall for this model" : "\(list.count) recalls for this model").type(20, 650).accessibilityIdentifier("recall-count")
                        Para("Your own car may not be one of them, or the repair may be done already. Check it with your VIN.").padding(.top, 6).padding(.bottom, 16)
                        Card { ForEach(list.filter { $0.parkIt || $0.parkOutside } + list.filter { !$0.parkIt && !$0.parkOutside }) { row($0) } }
                        Hint("Open one to read it in the agency\u{2019}s own words.").padding(.top, 12)
                    }
                case .offline: problem("wifi.slash", "No connection", "Recalls come from a government list on the internet. Try again when you have a signal.")
                case .unknown: problem("questionmark.circle", "The agency doesn\u{2019}t know this name", "Check how your car\u{2019}s model is written, or look it up with your VIN.")
                case .busy: problem("clock", "The list didn\u{2019}t answer", "Try again in a few minutes.")
                }
            }, foot: {
                if case .done = status { Button("Check my exact car online") { openURL(Recall.checkPage) }.buttonStyle(.main).accessibilityIdentifier("check-vin") }
                else { Button(status == .waiting ? "Check for recalls" : "Try again") { load(car) }.buttonStyle(.main).disabled(status == .loading).accessibilityIdentifier("check-recalls") }
            })
            .task { if Launch.isStill { load(car) } }
        }
    }
    @ViewBuilder private func problem(_ icon: String, _ t: String, _ d: String) -> some View {
        Blank(icon: icon, title: t, text: d, id: "recall-problem")
        SectionTitle("Until then")
        Card {
            Row(id: "recall-offline") { app.open(.offline) } label: { RowLabel(title: "What works without internet") { RowIcon("iphone") } }
            Row(id: "recall-service") { app.open(.service(id)) } label: { RowLabel(title: "See the service plan") { RowIcon("wrench.and.screwdriver") } }
        }
    }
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
                        Text(r.part).type(17, 600).multilineTextAlignment(.leading)
                        Text([r.date?.shortDay, r.parkIt ? "Don\u{2019}t drive it" : r.parkOutside ? "Park outside" : nil].compactMap { $0 }.joined(separator: ". ")).type(15).foregroundStyle(r.parkIt || r.parkOutside ? Look.stop : Look.soft)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Chevron().rotationEffect(.degrees(open ? -90 : 90))
                }
                .foregroundStyle(Look.ink).padding(.vertical, 13).contentShape(.rect)
            }
            .buttonStyle(Quiet()).accessibilityIdentifier("recall")
            if open {
                VStack(alignment: .leading, spacing: 12) {
                    if r.parkIt { Text("The agency says not to drive the car until this is fixed.").type(17, 600) } else if r.parkOutside { Text("The agency says to park outside, away from buildings, until this is fixed.").type(17, 600) }
                    if !r.risk.isEmpty { named("The danger", r.risk) }
                    if !r.remedy.isEmpty { named("The fix", r.remedy) }
                    if !r.summary.isEmpty { named("What is wrong", r.summary) }
                    Text("Recall number \(r.id)").type(15).foregroundStyle(Look.soft)
                }
                .padding(.bottom, 16)
            }
            Rule()
        }
    }
    private func named(_ t: String, _ d: String) -> some View { VStack(alignment: .leading, spacing: 3) { Text(t).type(15, 600); Para(d) } }
}

struct FactsScreen: View {
    @Environment(AppModel.self) private var app
    let id: UUID
    var body: some View {
        let g = app.guide(of: id)
        Screen(g.isElectric ? "Tires and fluids" : "Tires, fuel and fluids") {
            Hint("The numbers in the manual. They aren\u{2019}t readings from your car.").padding(.top, -8).padding(.bottom, 16)
            Card {
                ForEach(g.allSpecs) { s in
                    HStack(alignment: .top, spacing: 14) {
                        RowIcon(s.icon)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(s.name).type(15).foregroundStyle(Look.soft)
                            Text(s.value).type(17, 600).fixedSize(horizontal: false, vertical: true)
                            if let n = s.note { Hint(n) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 13).overlay(alignment: .bottom) { Rule() }
                    .accessibilityElement(children: .combine)
                }
            }
            if let s = g.allSpecs.first?.source { SourceLine(source: Source(car: g.id, pages: s.pages, section: s.section, url: s.url)).padding(.top, 8) }
        }
    }
}

extension Spec {
    var icon: String {
        ["fuel-type": "fuelpump", "tank": "fuelpump", "tire-pressure": "tirepressure", "tire-size": "tirepressure", "spare-pressure": "tirepressure", "wheel-nuts": "wrench.adjustable", "coolant": "thermometer.medium",
         "washer": "windshield.front.and.wiper", "wiper-size": "windshield.front.and.wiper", "key-battery": "key", "tow": "truck.box", "load": "scalemass", "battery": "minus.plus.batteryblock", "big-battery": "bolt.car"][id] ?? "drop"
    }
}

/// Reads fault codes through a small reader plugged into the car.
struct ReaderScreen: View {
    @Environment(AppModel.self) private var app
    @State private var plug = Plug()
    var body: some View {
        Screen("Plug-in code reader", page: { content }, foot: { foot })
            .onDisappear { plug.stop() }
            .task { if Launch.reader != nil || (Launch.isDenied && Launch.open == "reader") { plug.search() } }
    }
    @ViewBuilder private var content: some View {
        switch plug.status {
        case .idle:
            DashPanel { PlugPicture().padding(.top, 14).padding(.bottom, 8) }
            Para("When the check engine light is on, the car stores a code that says why. A small Bluetooth reader (OBD2), sold at auto parts stores, lets your phone read it.").padding(.top, 18).padding(.bottom, 8)
            Steps(steps: ["Get a reader that says it works with iPhone", "Park, and set the parking brake", "Plug it in under the dash, near your knees", "Switch the car on, then search"])
            Hint("Dashwise only reads. It can\u{2019}t change or clear anything in your car.").padding(.top, 12)
        case .searching:
            Text(plug.found.isEmpty ? "Looking for your reader" : "Which one is yours?").type(20, 650).padding(.bottom, 10)
            if plug.found.isEmpty { Para("Keep the phone near the reader, with the car switched on."); ProgressView().padding(.top, 22) }
            else { Card { ForEach(plug.found) { f in Row { plug.connect(f) } label: { RowLabel(f.name) } } } }
        case let .connecting(name): wait("Connecting to \(name)", "This takes a few seconds.")
        case .reading: wait("Reading your car", "Leave the car switched on.")
        case .done: results
        case .off: say("antenna.radiowaves.left.and.right.slash", "Bluetooth is off", "Turn it on in Control Center, then search again.")
        case .refused: say("lock", "Dashwise can\u{2019}t use Bluetooth", "Turn it on for Dashwise in Settings. It is only used to talk to your reader.")
        case .missing: say("antenna.radiowaves.left.and.right.slash", "No Bluetooth here", "This device can\u{2019}t talk to a reader.")
        case let .failed(f):
            switch f {
            case .nothingFound: say("magnifyingglass", "We didn\u{2019}t find a reader", "Check that its light is on, the car is switched on, and that it is made for iPhone. Many cheap ones only work with Android.")
            case .notAReader: say("questionmark.circle", "That one didn\u{2019}t answer", "It may be connected to another app, or not be made for iPhone.")
            case .carOff: say("power", "The car didn\u{2019}t answer", "Switch the car on and try again. The engine doesn\u{2019}t have to run.")
            case .garbled: say("exclamationmark.triangle", "We got an answer we can\u{2019}t trust", "So we don\u{2019}t show it. Unplug the reader, plug it in again and retry.")
            case .lost: say("antenna.radiowaves.left.and.right.slash", "The connection dropped", "Keep the phone close and try again.")
            }
        }
    }
    @ViewBuilder private func say(_ icon: String, _ t: String, _ d: String) -> some View {
        Blank(icon: icon, title: t, text: d, id: "reader-problem")
        SectionTitle("Check these")
        Steps(steps: ["The reader is pushed all the way in", "The car is switched on", "Your phone is close to the reader"])
    }
    private func wait(_ t: String, _ d: String) -> some View { VStack(alignment: .leading, spacing: 0) { Blank(icon: "cable.connector", title: t, text: d); ProgressView().padding(.top, 22) } }

    @ViewBuilder private var results: some View {
        if let f = plug.faults {
            let now = f.stored, maybe = f.pending.filter { !f.stored.contains($0) }, old = f.permanent.filter { !f.stored.contains($0) && !f.pending.contains($0) }
            if now.isEmpty, maybe.isEmpty, old.isEmpty {
                Text(f.unread.isEmpty ? "The reader found no codes" : "We couldn\u{2019}t read everything").type(20, 650).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("reader-title")
                Para(f.unread.isEmpty ? "It covers the engine and the emissions system. Brakes, airbags and tires keep their own codes, so a light can still be right." : "The car didn\u{2019}t give every list, so there may be codes we can\u{2019}t see.").padding(.top, 10)
            } else {
                Text(now.count + maybe.count + old.count == 1 ? "The reader found 1 code" : "The reader found \(now.count + maybe.count + old.count) codes").type(20, 650).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("reader-title")
                Para("A code says what the car noticed. It doesn\u{2019}t say which part to replace.").padding(.top, 8).padding(.bottom, 12)
                Card { ForEach(now) { code($0, nil) }; ForEach(maybe) { code($0, "Seen once. Not confirmed yet.") }; ForEach(old) { code($0, "Kept until the car clears it by itself.") } }
                if !f.unread.isEmpty { Hint("The car didn\u{2019}t give every list, so there may be more.").padding(.top, 12) }
            }
            if let l = plug.live {
                SectionTitle("What the reader shows right now")
                Card {
                if let v = l.batteryVolts { Fact(label: "Battery", text: "\(v.formatted(.number.precision(.fractionLength(1)))) volts") }
                if let t = l.coolantFahrenheit, let c = l.coolantCelsius { Fact(label: "Engine temperature", text: app.garage.usesKilometers ? "\(c) \u{00B0}C" : "\(t) \u{00B0}F") }
                if let r = l.rpm { Fact(label: "Engine speed", text: r == 0 ? "Not running" : "\(r.formatted()) rpm") }
                if let p = l.fuelPercent { Fact(label: "Fuel", text: "\(p)% full") }
                }
            }
        }
    }
    private func code(_ c: FaultCode, _ extra: String?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) { Text(app.library.codes[c]?.meaning ?? c.area).type(17, 600).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 12); Text(c.code).type(17, 600).foregroundStyle(Look.soft) }
            Text(app.library.codes[c] == nil ? (c.isMakerSpecific ? "Only this carmaker uses this code. A dealer or mechanic can look it up." : "A mechanic can look this code up.") : (extra ?? c.area)).type(15).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true)
            if let shop = app.library.codes[c]?.official { Text("A shop calls it: \(shop)").type(13).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(.vertical, 13).overlay(alignment: .bottom) { Rule() }
    }

    @ViewBuilder private var foot: some View {
        switch plug.status {
        case .done:
            if let f = plug.faults, !(f.stored + f.pending + f.permanent).isEmpty {
                Button("Save for the mechanic") {
                    let codes = Array(Set(f.stored + f.pending + f.permanent)).map(\.code).sorted()
                    let id = app.save(lights: f.checkEngineOn == true ? [LitLight("engine", state: 0)] : [], messages: codes.map { "Code \($0)" }, urgency: .soon)
                    app.swap(.saved(id, isNew: true))
                }.buttonStyle(.main).accessibilityIdentifier("save-codes")
            } else { Button("Done") { app.back() }.buttonStyle(.main) }
        case .refused: Button("Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }.buttonStyle(.main)
        case .searching, .connecting, .reading: Button("Stop") { plug.stop() }.buttonStyle(.tinted)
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
            c.fill(shell, with: .color(Color(hex: 0x16243E))); c.stroke(shell, with: .color(Color(hex: 0x5D7298)), lineWidth: 2.5)
            for r in 0..<2 { for i in 0..<8 { c.fill(Path(roundedRect: CGRect(x: x + 34 + CGFloat(i) * 19.5, y: y + 20 + CGFloat(r) * 30, width: 9, height: 14), cornerRadius: 1.5), with: .color(Color(hex: 0x8FA3C4))) } }
            c.draw(Text("Under the dash, near your knees").font(Letters.fixed(14, 540)).foregroundStyle(Look.dim), at: CGPoint(x: s.width / 2, y: y + h + 22))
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
        Screen("Settings") {
            SectionTitle("Your roadside help number").padding(.top, -16)
            Hint("Your insurance, auto club or a friend. You\u{2019}ll see it when you tap \u{201C}Call for help\u{201D}.").padding(.top, -4).padding(.bottom, 12)
            Field(hint: "Name", text: $name, id: "help-name", caps: .words)
            Field(hint: "Phone number", text: $number, id: "help-number", keyboard: .phonePad).padding(.top, 10)
            SectionTitle("Distances")
            HStack(spacing: 8) { unit("Miles", false); unit("Kilometers", true) }
            SectionTitle("About Dashwise")
            Card {
                Row(id: "about") { app.open(.about) } label: { RowLabel(title: "Where the answers come from") { RowIcon("book") } }
                Row(id: "offline") { app.open(.offline) } label: { RowLabel(title: "Works without internet") { RowIcon("wifi.slash") } }
            }
            SectionTitle("Your data")
            Para("Your cars, notes and photos stay on this phone. No account, no ads, no tracking.")
            Button("Erase everything") { isErasing = true }.buttonStyle(TextButton(color: Look.stop)).padding(.top, 4).accessibilityIdentifier("erase")
        }
        .onAppear { name = app.garage.helpName; number = app.garage.helpNumber }
        .onDisappear { store() }
        .onChange(of: number) { store() }
        .confirmationDialog("Erase everything in Dashwise?", isPresented: $isErasing, titleVisibility: .visible) {
            Button("Erase everything", role: .destructive) { name = ""; number = ""; app.photo = nil; app.keeper.eraseAll(); app.paths = [:] }
        } message: { Text("All cars, saved lights, photos and service history. This can\u{2019}t be undone.") }
    }
    private func store() { app.keeper.change { $0.helpName = name; $0.helpNumber = number } }
    private func unit(_ t: String, _ km: Bool) -> some View { Choice(title: t, isOn: app.garage.usesKilometers == km, id: "unit-" + t) { app.keeper.change { $0.usesKilometers = km } } }
}

struct AboutScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL
    var body: some View {
        Screen("Where the answers come from") {
            Para("We read each car\u{2019}s official manual and wrote the answers again in plain words. Every answer shows where to find it. How urgent it is comes from what the manual tells you to do, never from the color alone.").padding(.bottom, 16)
            Card { ForEach(app.library.guides) { g in if let b = g.manual { Row { if let u = b.url.flatMap(URL.init(string:)) { openURL(u) } } label: { RowLabel(b.title, detail: b.read.map { "Read on \(SourceScreen.day($0))" }) } } } }
            SectionTitle("For other cars")
            Para("We only say what at least two of these manuals, or one and a US government source, agree on. When they differ, you get the more careful advice.")
            SectionTitle("What Dashwise can\u{2019}t do")
            Para("It can\u{2019}t see or hear your car. It can\u{2019}t tell you that a car is safe to drive, or which part is broken. If something feels wrong, stop somewhere safe and get help.")
            SectionTitle("Photos")
            Para("The phone looks for lit symbols and compares them with our drawings. In our test on 12 real photos it noticed about 7 of 10 lights, so please check what it found and add what it missed.")
            SectionTitle("Not connected to any carmaker")
            Hint("Car names belong to their owners. The car picture is our own and is not an exact copy of any model. The light drawings are our own too, based on standard symbols and Material Design Icons (Apache 2.0 license).")
        }
    }
}
