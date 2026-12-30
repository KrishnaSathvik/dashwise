import DashwiseKit
import PhotosUI
import SwiftUI

extension Date {
    var shortDay: String { formatted(.dateTime.month(.abbreviated).day().year()) }
    /// "Today, 9:41 AM", and further back the date.
    var spoken: String {
        let c = Calendar.current, time = formatted(date: .omitted, time: .shortened)
        return c.isDateInToday(self) ? "Today, \(time)" : c.isDateInYesterday(self) ? "Yesterday, \(time)" : shortDay
    }
}
extension Array { subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil } }

extension AppModel {
    func guide(for i: Incident) -> Guide { library.guide(garage.cars.first { $0.id == i.car }?.guide) }
    func title(_ i: Incident) -> String {
        if let m = i.messages.first, i.lights.isEmpty { return "\u{201C}\(m)\u{201D}" }
        if i.lights.isEmpty { return i.symptoms.first.flatMap { s in guide(for: i).allSymptoms.first { $0.id == s }?.name } ?? "Something you noticed" }
        let names = i.lights.map { library.name($0.sign, guide: guide(for: i)) }
        return names.count == 1 ? names[0] : names.count == 2 ? names.joined(separator: " and ") : "\(names[0]) and \(names.count - 1) more"
    }
    /// What the driver told us they saw. Never how the car is doing.
    func seen(_ l: LitLight, _ g: Guide) -> String {
        guard let light = library.light(l.sign, guide: g)?.light else { return "You saw it on" }
        guard let n = l.state, let s = light.states[safe: n] else { return "You saw it on" }
        switch s.when {
        case .steady where light.states.count > 1 && s.label.hasPrefix("Stays on"): return "You saw it stay on"
        case .flashing: return "You saw it flashing"
        case .flashThenSteady: return "You saw it flash, then stay on"
        default: return "You saw it on"
        }
    }
    func seen(_ i: Incident) -> String {
        if i.lights.count == 1 { return seen(i.lights[0], guide(for: i)) }
        return i.lights.isEmpty ? (i.messages.isEmpty ? "You noticed it" : "You saw it on the screen") : "You saw them on"
    }
}

/// The picture in front of something saved.
struct SavedTile: View {
    @Environment(AppModel.self) private var app
    let item: Incident
    var size: CGFloat = 46
    var body: some View {
        let g = app.guide(for: item)
        if let l = item.lights.first, let light = app.library.light(l.sign, guide: g)?.light { LampTile(art: app.library.art[app.library.artName(l.sign, guide: g)], color: l.state.flatMap { light.states[safe: $0]?.color } ?? light.color, size: size) }
        else { IconTile(icon: item.messages.isEmpty ? .sound : .message, size: size) }
    }
}

/// The Saved tab: only what the driver looked up and kept.
struct SavedScreen: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let all = app.garage.incidents.sorted { $0.date > $1.date }
        Screen("Saved", hasBack: false) {
            if all.isEmpty {
                Blank(icon: "bookmark", title: "Nothing here yet", text: "When you look up a light and tap \u{201C}Save this\u{201D}, it waits here for when you talk to a mechanic.", id: "nothing-saved")
                Button("Look up a light") { app.tab = .home; app.home() }.buttonStyle(.main).padding(.horizontal, 16 - Look.side).padding(.top, 22)
                SectionTitle("What you can keep")
                Card {
                    Tell(icon: "lightbulb", title: "The light you saw", detail: "And whether it stayed on or flashed")
                    Tell(icon: "square.and.pencil", title: "Your note and a photo", detail: "What happened, in your words")
                    Tell(icon: "doc.text", title: "A page for the mechanic", detail: "Send it or print it")
                }
            } else {
                Hint("What you looked up, ready for when you talk to a mechanic.").padding(.top, -8).padding(.bottom, 16)
                // With more than one car, each has its own list.
                ForEach(groups(all), id: \.first?.id) { list in
                    if app.garage.cars.count > 1 { SectionTitle(carName(list[0]) ?? "Without a car").padding(.top, list.first?.id == all.first?.id ? -18 : 0) }
                    Card {
                        ForEach(list) { i in
                            Row(id: "saved-item") { app.open(.saved(i.id, isNew: false)) } label: { RowLabel(title: app.title(i), detail: app.seen(i) + "\n" + i.date.spoken) { SavedTile(item: i, size: 50) } }
                        }
                    }
                }
                Button { app.open(.report(nil)) } label: { IconLabel(.page, "Show a mechanic") }.buttonStyle(.tinted).padding(.horizontal, 16 - Look.side).padding(.top, 16).accessibilityIdentifier("make-report")
            }
        }
    }
    private func carName(_ i: Incident) -> String? { app.garage.cars.first { $0.id == i.car }?.shortName }
    /// Newest first, and the car with the newest one first.
    private func groups(_ all: [Incident]) -> [[Incident]] {
        var cars: [UUID?] = []
        for i in all where !cars.contains(i.car) { cars.append(i.car) }
        return cars.map { c in all.filter { $0.car == c } }
    }
}

/// One saved thing. Right after saving it says so, and offers what usually comes next.
struct SavedItemScreen: View {
    @Environment(AppModel.self) private var app
    let id: UUID
    let isNew: Bool
    @State private var note = ""
    @State private var miles = ""
    @State private var found = ""
    @State private var repair = ""
    @State private var cost = ""
    @State private var isAdding = false
    @State private var isRemoving = false
    @State private var item: PhotosPickerItem?

    var body: some View {
        if let i = app.garage.incidents.first(where: { $0.id == id }) {
            Screen(page: { content(i) }, foot: {
                Pair {
                    if isNew { Button("Done") { store(); app.home() }.buttonStyle(.tinted).frame(maxWidth: 150).accessibilityIdentifier("done") }
                    Button { store(); app.open(.report(id)) } label: { IconLabel(.page, "Show a mechanic") }.buttonStyle(.main).accessibilityIdentifier("item-report")
                }
            })
            .onAppear { note = i.note; miles = app.fromMiles(i.miles); found = i.found; repair = i.repair; cost = i.cost.map { $0.formatted(.number.grouping(.never)) } ?? "" }
            .onDisappear { store() }
            .onChange(of: item) { _, new in Task { if let d = try? await new?.loadTransferable(type: Data.self), let p = UIImage(data: d) { let old = i.photo, name = app.keeper.store(p); app.keeper.change(incident: id) { $0.photo = name }; app.keeper.removePhoto(old) } } }
            .confirmationDialog("Delete this?", isPresented: $isRemoving, titleVisibility: .visible) { Button("Delete it", role: .destructive) { app.back(); app.keeper.remove(incident: id) } } message: { Text("Its note and photo go too. This can\u{2019}t be undone.") }
        }
    }
    @ViewBuilder private func content(_ i: Incident) -> some View {
        Text(isNew ? "Saved" : app.title(i)).headline().padding(.top, 6).accessibilityAddTraits(.isHeader).accessibilityIdentifier("saved-title")
        Text(isNew ? "It\u{2019}s here when you talk to a mechanic." : i.date.spoken).type(17).foregroundStyle(Look.soft).padding(.top, 4).padding(.bottom, 18)
        Card { what(i) }
        if !tells(i).isEmpty { SectionTitle("What you told us"); Card { ForEach(tells(i), id: \.self) { Line($0) } } }
        SectionTitle("Your note")
        Field(hint: "What happened, in your words", text: $note, id: "note", isMultiline: true)
        if let p = app.keeper.image(i.photo) { Color.clear.frame(height: 190).overlay { Image(uiImage: p).resizable().scaledToFill() }.clipShape(.rect(cornerRadius: Look.Corner.card)).padding(.top, 12).accessibilityLabel("Your photo") }
        PhotosPicker(selection: $item, matching: .images) { IconLabel(.photo, i.photo == nil ? "Add a photo" : "Change the photo").type(17, 540).foregroundStyle(Look.link).frame(minHeight: 50).contentShape(.rect) }
        if isNew {
            Card {
                if app.car == nil { Row(id: "saved-add-car") { store(); app.cover = .addCar } label: { RowLabel(title: "Add your car", detail: "Its name goes on the page for your mechanic") { RowIcon("car") } } }
                Row(id: "another") { store(); app.home() } label: { RowLabel(title: "Look up another light") { RowIcon("magnifyingglass") } }
                Row(id: "road-help") { store(); app.open(.roadside) } label: { RowLabel(title: "Call for help") { RowIcon("phone") } }
            }
            .padding(.top, 10)
        } else {
            FieldLabel(app.garage.usesKilometers ? "Kilometers at the time" : "Miles at the time"); Field(hint: "Like 46200", text: $miles, id: "item-miles", keyboard: .numberPad)
            if isAdding || !(i.found.isEmpty && i.repair.isEmpty && i.cost == nil) {
                SectionTitle("After the mechanic")
                FieldLabel("What they said").padding(.top, -16); Field(hint: "Like: worn brake pads", text: $found, id: "found", isMultiline: true)
                FieldLabel("What was done"); Field(hint: "Like: new pads in front", text: $repair, id: "repair", isMultiline: true)
                FieldLabel("What it cost"); Field(hint: "Like 180", text: $cost, id: "cost", keyboard: .decimalPad)
            } else {
                Button { withAnimation { isAdding = true } } label: { IconLabel(.note, "Add what the mechanic said") }.buttonStyle(TextButton()).padding(.top, 10).accessibilityIdentifier("add-mechanic")
            }
            Button("Delete this") { isRemoving = true }.buttonStyle(TextButton(color: Look.stop)).padding(.top, 6).accessibilityIdentifier("delete-item")
        }
    }
    @ViewBuilder private func what(_ i: Incident) -> some View {
        let g = app.guide(for: i), isMine = app.guide.id == g.id
        ForEach(i.lights, id: \.self) { l in
            Row(id: "saved-light") { if isMine { app.open(l.state.map { .answer(l.sign, $0) } ?? app.page(for: l.sign)) } } label: {
                RowLabel(title: app.library.name(l.sign, guide: g), detail: app.seen(l, g) + (isNew ? "\n" + i.date.spoken : ""), hasChevron: isMine) { LampTile(art: app.library.art[app.library.artName(l.sign, guide: g)], color: app.library.light(l.sign, guide: g)?.light.color ?? .yellow, size: 50) }
            }
        }
        if i.lights.isEmpty { Row { } label: { RowLabel(title: app.title(i), detail: app.seen(i), hasChevron: false) { SavedTile(item: i, size: 50) } }.allowsHitTesting(false) }
        ForEach(i.lights.isEmpty ? Array(i.messages.dropFirst()) : i.messages, id: \.self) { Line("\u{201C}\($0)\u{201D}") }
        if let n = times(i) { Line(n) }
    }
    private func store() {
        guard app.garage.incidents.contains(where: { $0.id == id }) else { return }
        app.keeper.change(incident: id) { $0.note = note; $0.miles = app.toMiles(miles); $0.found = found; $0.repair = repair; $0.cost = Double(cost.replacingOccurrences(of: ",", with: ".")) }
    }
    private func tells(_ i: Incident) -> [String] { app.library.interview.questions.compactMap { q in i.answers[q.id].flatMap { a in q.answers.first { $0.id == a }?.effect?.tell } } }
    private func times(_ i: Incident) -> String? {
        guard let top = i.lights.map({ ($0.sign, app.garage.times($0.sign, car: i.car)) }).max(by: { $0.1 < $1.1 }), top.1 > 1 else { return nil }
        return "You\u{2019}ve saved the \(app.library.name(top.0, guide: app.guide(for: i)).lowercasedFirst) light \(top.1) times. That helps a mechanic."
    }
}

/// The page for the mechanic, as it will be printed.
struct ReportScreen: View {
    @Environment(AppModel.self) private var app
    /// One saved thing, or nil for all of them.
    let id: UUID?
    @State private var chosen: Set<UUID>?
    @State private var file: URL?
    var body: some View {
        let one = app.garage.incidents.first { $0.id == id }, carID = id == nil ? app.car?.id : one?.car
        let all = app.garage.incidents(of: carID), picked = chosen ?? Set(one.map { [$0.id] } ?? all.map(\.id))
        let report = Report(car: app.garage.cars.first { $0.id == carID }, incidents: all.filter { picked.contains($0.id) }, garage: app.garage, library: app.library)
        Screen("For the mechanic", page: {
            Hint("It says what you saw. It doesn\u{2019}t say what is broken, because only a mechanic can.").padding(.top, -8).padding(.bottom, 16)
            ReportPaper(report: report, image: { app.keeper.image($0) }, miles: app.miles).fixedSize(horizontal: false, vertical: true)
                .scaleEffect(0.6, anchor: .top).frame(width: 612 * 0.6, height: 380, alignment: .top).clipShape(.rect(cornerRadius: Look.Corner.tile))
                .overlay { RoundedRectangle(cornerRadius: Look.Corner.tile).strokeBorder(Look.line, lineWidth: 1) }
                .frame(maxWidth: .infinity).accessibilityHidden(true)
            SectionTitle("What should be on it?")
            if all.isEmpty { Para("Nothing saved for this car yet, so the page only has its details.") }
            Card {
                ForEach(all) { i in
                    let on = picked.contains(i.id)
                    Row(id: "include") { var p = picked; if on { p.remove(i.id) } else { p.insert(i.id) }; chosen = p; file = nil } label: {
                        RowLabel(title: app.title(i), detail: i.date.shortDay, hasChevron: false) { Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 25, weight: .regular)).foregroundStyle(on ? Look.blue : Look.edge) }
                    }
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }, foot: {
            if let file { ShareLink(item: file) { Text("Send or print it") }.buttonStyle(.main).accessibilityIdentifier("share-report") }
            else { Button("Send or print it") {}.buttonStyle(.main).disabled(true) }
        })
        .task(id: picked) { file = make(report) }
    }
    /// Letter size pages. One warning never runs over two pages unless it is taller than a page.
    private func make(_ r: Report) -> URL? {
        let url = URL.temporaryDirectory.appending(path: "\(r.car.map { "\($0.year) \($0.model)" } ?? "Dashwise") report.pdf".replacingOccurrences(of: "/", with: "-"))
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
            Text(report.car?.fullName ?? "What the driver saw").font(Letters.fixed(30, 720)).tracking(-0.7)
            Text(([report.car?.version, report.car?.miles.map(miles), report.car?.vin.map { "VIN \($0)" }].compactMap { $0 }).joined(separator: "   ")).font(Letters.fixed(12.5, 480)).padding(.top, 5)
            Text("Written by the driver on \(Date.now.shortDay). It lists what was seen, not what is broken.").font(Letters.fixed(12.5, 480)).foregroundStyle(Look.soft).padding(.top, 3).padding(.bottom, 14)
            }
            ForEach(items ?? report.items) { i in
                Look.blue.frame(height: 2)
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(i.date.shortDay).font(Letters.fixed(14, 680)); if let m = i.miles { Text(miles(m)).font(Letters.fixed(12.5, 480)) }
                    }
                    .frame(width: 108, alignment: .leading)
                    VStack(alignment: .leading, spacing: 9) {
                        part("Lights on the dash", i.lights); part("Message on the screen", i.messages); part("What the driver noticed", i.saw)
                        if !i.note.isEmpty { part("In the driver\u{2019}s words", [i.note]) }
                        if !i.found.isEmpty { part("What a mechanic said, in the driver\u{2019}s words", [i.found]) }
                        if !i.repair.isEmpty { part("What was done, in the driver\u{2019}s words", [i.repair]) }
                        if let p = image(i.photo) { Image(uiImage: p).resizable().scaledToFit().frame(maxWidth: 260, maxHeight: 170, alignment: .leading) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 13)
            }
            if isLast {
            Look.line.frame(height: 1)
            Text("Mechanic\u{2019}s notes").font(Letters.fixed(14, 680)).padding(.top, 13)
            ForEach(0..<4, id: \.self) { _ in Look.line.frame(height: 1).padding(.top, 27) }
            Text("Made with Dashwise").font(Letters.fixed(11, 520)).foregroundStyle(Look.soft).padding(.top, 20)
            }
        }
        .foregroundStyle(Look.ink).padding(40).frame(width: 612, alignment: .topLeading).background(.white).environment(\.colorScheme, .light)
    }
    @ViewBuilder private func part(_ title: String, _ lines: [String]) -> some View {
        if !lines.isEmpty { VStack(alignment: .leading, spacing: 2) { Text(title).font(Letters.fixed(12, 640)).foregroundStyle(Look.soft); ForEach(lines, id: \.self) { Text($0).font(Letters.fixed(14, 520)).fixedSize(horizontal: false, vertical: true) } } }
    }
}
