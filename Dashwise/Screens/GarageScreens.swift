import DashwiseKit
import PhotosUI
import SwiftUI

extension Date {
    var shortDay: String { formatted(.dateTime.month(.abbreviated).day().year()) }
    var dayTime: String { formatted(.dateTime.month(.wide).day().hour().minute()) }
}

struct GarageScreen: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let g = app.garage
        Screen(hasBack: false) {
            HStack { Text("Garage"); Spacer(); Button("Settings") { app.open(.settings) }.buttonStyle(Quiet()).frame(minHeight: 44).accessibilityIdentifier("settings") }
        } dash: {
            VStack(spacing: 12) { ForEach(g.cars) { c in Button { app.open(.car(c.id)) } label: { MiniDash(car: c) }.buttonStyle(Quiet()).accessibilityIdentifier("car-" + c.model) } }.padding(.horizontal, 16).padding(.top, 4).padding(.bottom, g.cars.isEmpty ? 0 : 24)
        } page: {
            if g.cars.isEmpty {
                Text("No car here yet").headline().padding(.top, 26)
                Para("Add yours and Dashwise answers from its own manual, remembers its warnings and makes a page for your mechanic. No account needed.").padding(.top, 10).padding(.bottom, 18)
                Button("Add my car") { app.cover = .addCar }.buttonStyle(.main).accessibilityIdentifier("add-first")
            } else {
                Row(id: "add-another") { app.cover = .addCar } label: { RowLabel(title: "Add a car", detail: "Also a rental, or one you want to buy.") { Glyph(.plus, size: 22) } }.padding(.top, 8)
                Row(id: "offline") { app.open(.offline) } label: { RowLabel("Works without internet") }
                Row(id: "about") { app.open(.about) } label: { RowLabel("Where the answers come from") }
            }
        }
    }
}

/// A car as a small dash. Lights that are still unsolved keep glowing.
struct MiniDash: View {
    @Environment(AppModel.self) private var app
    let car: Car
    var body: some View {
        let open = app.garage.incidents(of: car.id).filter { $0.fixed == nil }
        let signs = open.flatMap { $0.lights.map(\.sign) }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        let guide = app.library.guide(car.guide)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(car.shortName).font(Archivo.fixed(22, 700, 96)).tracking(-0.4).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                if car.isShortStay { Text("Rental").font(Archivo.fixed(14, 600)).foregroundStyle(Look.dim) }
                else if let m = car.miles { Text(app.miles(m)).font(Archivo.fixed(15, 600, 108)).foregroundStyle(Look.dim) }
            }
            HStack(spacing: 20) {
                if signs.isEmpty {
                    ForEach(Array(app.homeSigns(guide).prefix(3)), id: \.self) { Lamp(app.library.art[app.library.artName($0, guide: guide)], .white, height: 28, maxWidth: 38, beat: .off) }
                    Spacer(minLength: 0)
                    Text("No open warnings").font(Archivo.fixed(14.5, 560)).fixedSize().foregroundStyle(Look.dim)
                } else {
                    ForEach(signs.prefix(5), id: \.self) { Lamp(app.library.art[app.library.artName($0, guide: guide)], guide.light($0)?.color ?? app.color($0), height: 32, maxWidth: 42) }
                    Spacer(minLength: 0)
                    Text(open.count == 1 ? "1 open warning" : "\(open.count) open warnings").font(Archivo.fixed(14.5, 600))
                }
            }
            .frame(height: 38)
        }
        .foregroundStyle(.white).padding(16).background(LinearGradient(colors: [Color(hex: 0x1B1B1F), Color(hex: 0x101013)], startPoint: .top, endPoint: .bottom), in: .rect(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(LinearGradient(colors: [Color(hex: 0x8D8F98), Color(hex: 0x3C3D44)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5) }
        .contentShape(.rect).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }
}

struct CarScreen: View {
    @Environment(AppModel.self) private var app
    let id: UUID
    @State private var isRemoving = false
    var body: some View {
        if let car = app.garage.cars.first(where: { $0.id == id }) {
            let guide = app.library.guide(car.guide), isCurrent = app.car?.id == id
            let due = ServiceDue.list(guide.service(version: car.version), done: app.garage.services(of: id), miles: car.miles).filter { $0.standing == .overdue || $0.standing == .soon }.count
            Screen {
                HStack { Spacer(); Button("Edit") { app.cover = .editCar(id) }.buttonStyle(Quiet()).frame(minHeight: 44).accessibilityIdentifier("edit-car") }
            } dash: {
                VStack(alignment: .leading, spacing: 8) {
                    Text(car.nickname ?? car.fullName).font(Archivo.fixed(33, 720, 96)).tracking(-0.8).fixedSize(horizontal: false, vertical: true)
                    if car.nickname != nil { Text(car.fullName).type(17, 560).foregroundStyle(Look.dim) }
                    if let v = car.version { Text(v).type(16).foregroundStyle(Look.dim) }
                    HStack(spacing: 10) {
                        Text(car.miles.map(app.miles) ?? "Add your miles").font(Archivo.fixed(21, 640, 112))
                        Button("Update") { app.cover = .editCar(id) }.buttonStyle(Quiet()).type(15.5, 600).underline()
                    }
                    .padding(.top, 8)
                }
                .foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Look.side).padding(.bottom, 26)
            } page: {
                if !isCurrent { Button("Use this car now") { app.keeper.change { $0.current = id } }.buttonStyle(.main).padding(.top, 18).accessibilityIdentifier("use-car") }
                Color.clear.frame(height: 8)
                Row(id: "history") { app.open(.history(id)) } label: { RowLabel("Warning history", trailing: count(app.garage.incidents(of: id).filter { $0.fixed == nil }.count, "open")) }
                Row(id: "report") { app.open(.report(id)) } label: { RowLabel("Page for the mechanic") }
                Row(id: "service") { app.open(.service(id)) } label: { RowLabel("Service", trailing: count(due, "coming up")) }
                Row(id: "recalls") { app.open(.recalls(id)) } label: { RowLabel("Safety recalls") }
                if !guide.allSpecs.isEmpty { Row(id: "facts") { app.open(.facts(id)) } label: { RowLabel("Tires, fuel and fluids") } }
                if isCurrent, !guide.hoodSpots(version: car.version).isEmpty { Row(id: "hood") { app.open(.hood) } label: { RowLabel(guide.isElectric ? "Under the front hood" : "Under the hood") } }
                if !guide.isElectric { Row(id: "reader") { app.open(.reader) } label: { RowLabel("Read the car\u{2019}s own codes", detail: "With a plug-in reader") } }
                if car.guide == nil { Row { app.open(.notCovered(id)) } label: { RowLabel("What works for this car") } }
                Button { isRemoving = true } label: { Text("Remove this car").type(16, 600).underline().frame(maxWidth: .infinity, minHeight: 54) }.buttonStyle(Quiet()).padding(.top, 10).accessibilityIdentifier("remove-car")
            }
            .confirmationDialog("Remove \(car.shortName)?", isPresented: $isRemoving, titleVisibility: .visible) {
                Button("Remove the car and its history", role: .destructive) { app.home(); app.keeper.remove(car: id) }
            } message: { Text("Its warnings, photos and service notes go too. This can\u{2019}t be undone.") }
        } else { Color.clear.onAppear { app.home() } }
    }
    private func count(_ n: Int, _ word: String) -> String? { n == 0 ? nil : "\(n) \(word)" }
}

struct HistoryScreen: View {
    @Environment(AppModel.self) private var app
    let id: UUID
    var body: some View {
        let all = app.garage.incidents(of: id), open = all.filter { $0.fixed == nil }, fixed = all.filter { $0.fixed != nil }
        Screen { Text(app.garage.cars.first { $0.id == id }?.shortName ?? "") } dash: {
            Text("Warning history").font(Archivo.fixed(33, 720, 96)).tracking(-0.8).foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Look.side).padding(.top, 2).padding(.bottom, 24)
        } page: {
            if all.isEmpty {
                Text("Nothing saved yet").headline(27).padding(.top, 24)
                Para("When a light comes on, look it up and tap \u{201C}Save it to my car\u{2019}s history\u{201D}. You\u{2019}ll see here when it happened, how often, and what fixed it.").padding(.top, 8).padding(.bottom, 18)
                Button("Look up a light") { app.tab = .home; app.home() }.buttonStyle(.main)
            } else {
                if let r = repeated(all) { Text(r).type(18, 640).fixedSize(horizontal: false, vertical: true).padding(.top, 22) }
                if !open.isEmpty { SectionTitle("Still open"); Rule(); ForEach(open) { row($0) } }
                if !fixed.isEmpty { SectionTitle("Fixed"); Rule(); ForEach(fixed) { row($0) } }
            }
        } foot: {
            if !all.isEmpty { Button("Make a page for the mechanic") { app.open(.report(id)) }.buttonStyle(.main).accessibilityIdentifier("make-report") }
        }
    }
    private func repeated(_ all: [Incident]) -> String? {
        var n: [String: Int] = [:]
        for i in all { for s in Set(i.lights.map(\.sign)) { n[s, default: 0] += 1 } }
        guard let top = n.filter({ $0.value > 1 }).max(by: { ($0.value, $1.key) < ($1.value, $0.key) }) else { return nil }
        return "The \(app.name(top.key).lowercasedFirst) light has come on \(top.value) times. Tell your mechanic."
    }
    private func row(_ i: Incident) -> some View {
        Row(id: "incident") { app.open(.incident(i.id)) } label: {
            RowLabel(title: IncidentScreen.title(i, app), detail: [i.date.shortDay, i.miles.map(app.miles)].compactMap { $0 }.joined(separator: ", ")) {
                if let l = i.lights.first { LampTile(art: app.art(l.sign), color: app.color(l.sign), size: 54, beat: i.fixed == nil ? .steady : .dim) }
                else { Glyph(i.messages.isEmpty ? .speaker : .photo, size: 24, color: .white).frame(width: 54, height: 54).background(Look.dash, in: .rect(cornerRadius: 6)) }
            }
        }
    }
}

struct IncidentScreen: View {
    @Environment(AppModel.self) private var app
    let id: UUID
    @State private var note = ""
    @State private var miles = ""
    @State private var found = ""
    @State private var repair = ""
    @State private var cost = ""
    @State private var isFixing = false
    @State private var isRemoving = false
    @State private var item: PhotosPickerItem?

    static func title(_ i: Incident, _ app: AppModel) -> String {
        if let m = i.messages.first, i.lights.isEmpty { return "\u{201C}\(m)\u{201D}" }
        if i.lights.isEmpty { return i.symptoms.first.flatMap { s in app.guide.allSymptoms.first { $0.id == s }?.name } ?? "Something felt wrong" }
        let names = i.lights.map { app.name($0.sign) }
        return names.count == 1 ? names[0] : names.count == 2 ? names.joined(separator: " and ") : "\(names[0]) and \(names.count - 1) more"
    }
    var body: some View {
        if let i = app.garage.incidents.first(where: { $0.id == id }) {
            Screen { Text(i.date.dayTime) } dash: {
                if let p = app.keeper.image(i.photo) { Image(uiImage: p).resizable().scaledToFill().frame(height: 210).frame(maxWidth: .infinity).clipped() }
                else if !i.lights.isEmpty { HStack(spacing: 24) { ForEach(i.lights.prefix(4), id: \.self) { Lamp(app.art($0.sign), app.color($0.sign), height: 58, maxWidth: 76, beat: i.fixed == nil ? .steady : .dim, glow: 1.4) } }.padding(.top, 20).padding(.bottom, 38) }
                else { Color.clear.frame(height: 14) }
            } page: {
                Text(Self.title(i, app)).headline().padding(.top, 24)
                Text(i.fixed.map { "Fixed on \($0.shortDay)" } ?? i.urgency.words).type(18, 640).padding(.top, 6).padding(.bottom, 14).accessibilityIdentifier("incident-state")
                Rule()
                ForEach(i.lights, id: \.self) { l in
                    Row { app.open(l.state.map { .answer(l.sign, $0) } ?? app.page(for: l.sign)) } label: { RowLabel(title: app.name(l.sign), detail: l.state.flatMap { n in app.library.light(l.sign, guide: app.guide)?.light.states[safe: n]?.label }) { LampTile(art: app.art(l.sign), color: app.color(l.sign), size: 46) } }
                }
                ForEach(tells(i), id: \.self) { t in Text(t).type(16.5).fixedSize(horizontal: false, vertical: true).padding(.vertical, 9); Rule() }
                if let n = times(i) { Text(n).type(16.5, 620).padding(.vertical, 9); Rule() }
                label("Your note"); Field(hint: "What happened, in your words", text: $note, id: "note", isMultiline: true)
                label(app.garage.usesKilometers ? "Kilometers at the time" : "Miles at the time"); Field(hint: "Like 46200", text: $miles, id: "incident-miles", keyboard: .numberPad)
                PhotosPicker(selection: $item, matching: .images) { HStack(spacing: 10) { Glyph(.photo, size: 22); Text(i.photo == nil ? "Add a photo" : "Change the photo").type(17, 620) }.foregroundStyle(Look.ink).frame(minHeight: 54).contentShape(.rect) }.padding(.top, 8)
                if i.fixed != nil || isFixing {
                    label("What the mechanic found"); Field(hint: "Like: worn brake pads", text: $found, id: "found", isMultiline: true)
                    label("What was done"); Field(hint: "Like: new pads in front", text: $repair, id: "repair", isMultiline: true)
                    label("What it cost"); Field(hint: "Like 180", text: $cost, id: "cost", keyboard: .decimalPad)
                }
                HStack(spacing: 26) {
                    if i.fixed != nil { Button("It came back") { store(); app.keeper.change(incident: id) { $0.fixed = nil }; isFixing = false } }
                    Button("Delete this") { isRemoving = true }.accessibilityIdentifier("delete-incident")
                }
                .buttonStyle(Quiet()).type(16, 600).underline().frame(minHeight: 54).padding(.top, 8)
            } foot: {
                HStack(spacing: 10) {
                    if i.fixed == nil { Button(isFixing ? "Mark as fixed" : "It\u{2019}s fixed") { if isFixing { store(); app.keeper.change(incident: id) { $0.fixed = .now } } else { withAnimation { isFixing = true } } }.buttonStyle(.main).accessibilityIdentifier(isFixing ? "mark-fixed" : "fixed") }
                    Button("Page for the mechanic") { store(); app.open(.report(id)) }.buttonStyle(.outlined).accessibilityIdentifier("incident-report")
                }
            }
            .onAppear { note = i.note; miles = app.fromMiles(i.miles); found = i.found; repair = i.repair; cost = i.cost.map { $0.formatted(.number.grouping(.never)) } ?? "" }
            .onDisappear { store() }
            .onChange(of: item) { _, new in Task { if let d = try? await new?.loadTransferable(type: Data.self), let p = UIImage(data: d) { let old = i.photo, name = app.keeper.store(p); app.keeper.change(incident: id) { $0.photo = name }; app.keeper.removePhoto(old) } } }
            .confirmationDialog("Delete this warning?", isPresented: $isRemoving, titleVisibility: .visible) { Button("Delete it", role: .destructive) { app.back(); app.keeper.remove(incident: id) } } message: { Text("Its note and photo go too. This can\u{2019}t be undone.") }
        }
    }
    private func label(_ s: String) -> some View { Text(s).type(15, 620).padding(.top, 18).padding(.bottom, 7) }
    private func store() {
        guard app.garage.incidents.contains(where: { $0.id == id }) else { return }
        app.keeper.change(incident: id) { $0.note = note; $0.miles = app.toMiles(miles); $0.found = found; $0.repair = repair; $0.cost = Double(cost.replacingOccurrences(of: ",", with: ".")) }
    }
    private func tells(_ i: Incident) -> [String] { app.library.interview.questions.compactMap { q in i.answers[q.id].flatMap { a in q.answers.first { $0.id == a }?.effect?.tell } } }
    private func times(_ i: Incident) -> String? {
        guard let top = i.lights.map({ ($0.sign, app.garage.times($0.sign, car: i.car)) }).max(by: { $0.1 < $1.1 }), top.1 > 1 else { return nil }
        return "The \(app.name(top.0).lowercasedFirst) light: \(top.1) times so far."
    }
}
extension Array { subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil } }

/// The page for the mechanic, as it will be printed.
struct ReportScreen: View {
    @Environment(AppModel.self) private var app
    /// A car, or one warning of a car.
    let id: UUID
    @State private var chosen: Set<UUID>?
    @State private var file: URL?
    var body: some View {
        let one = app.garage.incidents.first { $0.id == id }, carID = one?.car ?? id
        let all = app.garage.incidents(of: carID), picked = chosen ?? Set(one.map { [$0.id] } ?? all.filter { $0.fixed == nil }.map(\.id))
        if let car = app.garage.cars.first(where: { $0.id == carID }) {
            let report = Report(car: car, incidents: all.filter { picked.contains($0.id) }, garage: app.garage, library: app.library)
            Screen { Text("Page for the mechanic") } dash: {
                ReportPaper(report: report, image: { app.keeper.image($0) }, miles: app.miles).frame(width: 612).fixedSize(horizontal: false, vertical: true)
                    .scaleEffect(0.52, anchor: .top).frame(width: 612 * 0.52, height: 400, alignment: .top).clipped()
                    .overlay(alignment: .bottom) { LinearGradient(colors: [.clear, Look.dash], startPoint: .top, endPoint: .bottom).frame(height: 70) }
                    .padding(.top, 10).padding(.bottom, 8).accessibilityHidden(true)
            } page: {
                Text("What should be on it?").type(22, 700).tracking(-0.22).padding(.top, 20).padding(.bottom, 8)
                Rule()
                ForEach(all) { i in
                    Row(id: "include") { var p = picked; if p.contains(i.id) { p.remove(i.id) } else { p.insert(i.id) }; chosen = p; file = nil } label: {
                        HStack(spacing: 14) {
                            RoundedRectangle(cornerRadius: 5).fill(picked.contains(i.id) ? Look.ink : .white).strokeBorder(Look.ink, lineWidth: 1.75).frame(width: 25, height: 25).overlay { if picked.contains(i.id) { Glyph(.check, size: 16, color: .white) } }
                            RowLabel(IncidentScreen.title(i, app), detail: i.date.shortDay + (i.fixed == nil ? "" : ", fixed"), hasChevron: false)
                        }
                    }
                    .accessibilityAddTraits(picked.contains(i.id) ? .isSelected : [])
                }
                if all.isEmpty { Para("No warnings saved yet. The page will only have your car\u{2019}s details.").padding(.vertical, 14) }
                Para("It says what you saw. It doesn\u{2019}t say what is broken, because only a mechanic can.", size: 15.5).foregroundStyle(Look.soft).padding(.top, 14)
            } foot: {
                if let file { ShareLink(item: file) { Text("Send or print it") }.buttonStyle(.main).accessibilityIdentifier("share-report") }
                else { Button("Send or print it") {}.buttonStyle(.main).disabled(true) }
            }
            .task(id: picked) { file = make(report) }
        }
    }
    /// Letter size pages. One warning never runs over two pages unless it is taller than a page.
    private func make(_ r: Report) -> URL? {
        let url = URL.temporaryDirectory.appending(path: "\(r.car.year) \(r.car.model) report.pdf".replacingOccurrences(of: "/", with: "-"))
        func renderer(_ items: [Report.Item], _ first: Bool, _ last: Bool) -> ImageRenderer<some View> {
            ImageRenderer(content: ReportPaper(report: r, items: items, isFirst: first, isLast: last, image: { app.keeper.image($0) }, miles: app.miles).environment(\.colorScheme, .light))
        }
        func height(_ items: [Report.Item], _ first: Bool, _ last: Bool) -> CGFloat { var h: CGFloat = 0; renderer(items, first, last).render { size, _ in h = size.height }; return h }
        var pages: [[Report.Item]] = [[]]
        for i in r.items {
            if !pages[pages.count - 1].isEmpty, height(pages[pages.count - 1] + [i], pages.count == 1, i.id == r.items.last?.id) > 792 { pages.append([]) }
            pages[pages.count - 1].append(i)
        }
        var box = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let c = CGContext(url as CFURL, mediaBox: &box, nil) else { return nil }
        for (n, items) in pages.enumerated() {
            renderer(items, n == 0, n == pages.count - 1).render { size, draw in
                c.beginPDFPage(nil)
                if size.height > 792 { let k = 792 / size.height; c.translateBy(x: (612 - 612 * k) / 2, y: 0); c.scaleBy(x: k, y: k) } else { c.translateBy(x: 0, y: 792 - size.height) }
                draw(c)
                c.endPDFPage()
            }
        }
        c.closePDF()
        return url
    }
}

struct ReportPaper: View {
    let report: Report
    var items: [Report.Item]? = nil
    var isFirst = true
    var isLast = true
    let image: (String?) -> UIImage?
    let miles: (Int) -> String
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isFirst {
            Text(report.car.fullName).font(Archivo.fixed(30, 720, 96)).tracking(-0.7)
            Text(([report.car.version, report.car.miles.map(miles), report.car.vin.map { "VIN \($0)" }].compactMap { $0 }).joined(separator: "   ")).font(Archivo.fixed(12.5, 480)).padding(.top, 5)
            Text("Written by the driver on \(Date.now.shortDay). It lists what was seen, not what is broken.").font(Archivo.fixed(12.5, 480)).foregroundStyle(Look.soft).padding(.top, 3).padding(.bottom, 14)
            }
            ForEach(items ?? report.items) { i in
                Look.ink.frame(height: 2)
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(i.date.shortDay).font(Archivo.fixed(14, 680)); if let m = i.miles { Text(miles(m)).font(Archivo.fixed(12.5, 480)) }
                        if i.isFixed { Text("Fixed").font(Archivo.fixed(12.5, 640)) }
                    }
                    .frame(width: 108, alignment: .leading)
                    VStack(alignment: .leading, spacing: 9) {
                        part("Lights on the dash", i.lights); part("Message on the screen", i.messages); part("What the driver noticed", i.saw)
                        if !i.note.isEmpty { part("In the driver\u{2019}s words", [i.note]) }
                        if !i.found.isEmpty { part("Found by a mechanic", [i.found]) }
                        if !i.repair.isEmpty { part("Repair", [i.repair]) }
                        if let p = image(i.photo) { Image(uiImage: p).resizable().scaledToFit().frame(maxWidth: 260, maxHeight: 170, alignment: .leading) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 13)
            }
            if isLast {
            Look.line.frame(height: 1)
            Text("Mechanic\u{2019}s notes").font(Archivo.fixed(14, 680)).padding(.top, 13)
            ForEach(0..<4, id: \.self) { _ in Look.line.frame(height: 1).padding(.top, 27) }
            Text("Made with Dashwise").font(Archivo.fixed(11, 520)).foregroundStyle(Look.soft).padding(.top, 20)
            }
        }
        .foregroundStyle(Look.ink).padding(40).frame(width: 612, alignment: .topLeading).background(.white)
    }
    @ViewBuilder private func part(_ title: String, _ lines: [String]) -> some View {
        if !lines.isEmpty { VStack(alignment: .leading, spacing: 2) { Text(title).font(Archivo.fixed(12, 640)).foregroundStyle(Look.soft); ForEach(lines, id: \.self) { Text($0).font(Archivo.fixed(14, 520)).fixedSize(horizontal: false, vertical: true) } } }
    }
}

struct OfflineScreen: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Screen { EmptyView() } dash: {
            VStack(alignment: .leading, spacing: 8) {
                Text("Works without internet").font(Archivo.fixed(33, 720, 96)).tracking(-0.8).fixedSize(horizontal: false, vertical: true)
                Text(app.isOnline ? "You\u{2019}re connected now." : "You have no connection now.").type(16.5).foregroundStyle(Look.dim)
            }
            .foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Look.side).padding(.top, 2).padding(.bottom, 26)
        } page: {
            Text("Already on your phone").type(22, 700).tracking(-0.22).padding(.top, 24).padding(.bottom, 8)
            Rule()
            ForEach(app.library.guides) { g in Row { } label: { HStack { RowLabel("\(g.make ?? "") \(g.model ?? "")", detail: g.yearsText, hasChevron: false); Glyph(.check, size: 20) } }.allowsHitTesting(false) }
            Fact(label: "Any car", text: "General help and roadside steps."); Fact(label: "Photos", text: "Read on the phone, never sent."); Fact(label: "Yours", text: "Your cars, warnings, photos and service notes.")
            SectionTitle("Needs a connection")
            Rule()
            Fact(label: "Car number", text: "Finding your car by its number."); Fact(label: "Recalls", text: "Checking the government\u{2019}s list."); Fact(label: "Manuals", text: "Opening the full book online.")
        }
    }
}
