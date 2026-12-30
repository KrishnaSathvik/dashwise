import DashwiseKit
import SwiftUI

/// The My car tab: which car it is, looking after it, and learning how it works.
struct CarScreen: View {
    @Environment(AppModel.self) private var app
    @State private var isRemoving = false
    var body: some View {
        let car = app.car, guide = app.guide
        Screen(hasBack: false, bar: { if let car { Button("Edit") { app.cover = .editCar(car.id) }.buttonStyle(TextButton()).accessibilityIdentifier("edit-car") } }, page: {
            head(car)
            if let car { care(car, guide) } else { without }
            SectionTitle(car == nil ? "Just curious?" : "Get to know it")
            Card { Row(id: "learn") { app.open(.learn) } label: { RowLabel(title: car == nil ? "How a car works" : "Learn your car", detail: guide.allButtons.isEmpty ? "The gauges, the lights and how things work" : "The gauges, the buttons and what\u{2019}s under the hood") { RowIcon("book") } } }
            if !app.garage.cars.isEmpty { cars(car) }
        })
        .confirmationDialog("Remove \(car?.shortName ?? "")?", isPresented: $isRemoving, titleVisibility: .visible) {
            Button("Remove the car and what you saved for it", role: .destructive) { if let car { app.keeper.remove(car: car.id); app.changeCar { _ in } } }
        } message: { Text("Its saved lights, photos and service history go too. This can\u{2019}t be undone.") }
    }
    @ViewBuilder private func head(_ car: Car?) -> some View {
        if let car {
            CarPicture(car: car, width: 210).padding(.top, 6).padding(.leading, -6)
            Text(car.nickname ?? car.fullName).headline().padding(.top, 12).accessibilityAddTraits(.isHeader)
            let small = [car.nickname == nil ? nil : car.fullName, car.version, car.isShortStay ? "Rental or borrowed" : nil].compactMap { $0 }.joined(separator: "\n")
            if !small.isEmpty { Text(small).type(17).foregroundStyle(Look.soft).padding(.top, 4) }
            if car.guide == nil { Button("What works for this car") { app.open(.notCovered(car.id)) }.buttonStyle(TextButton()) }
        } else {
            Text("My car").headline().padding(.top, 6).accessibilityAddTraits(.isHeader)
            Para("Add your car to keep its service and recalls in one place. It stays on your phone.").foregroundStyle(Look.soft).padding(.top, 6)
            Button("Add my car") { app.cover = .addCar }.buttonStyle(.main).padding(.horizontal, 16 - Look.side).padding(.top, 18).accessibilityIdentifier("add-first")
        }
    }
    /// What the tab is for, before there is a car in it. The reader and the lessons work without one.
    @ViewBuilder private var without: some View {
        SectionTitle("What you get")
        Card {
            Tell(icon: "book", title: "Answers from its own manual", detail: "For the cars whose manual we have read")
            Tell(icon: "wrench.and.screwdriver", title: "Its service history")
            Tell(icon: "exclamationmark.shield", title: "Safety recalls", detail: "Free fixes from the carmaker")
        }
        SectionTitle("Works with any car")
        Card { reader }
    }
    private var reader: some View {
        Row(id: "reader") { app.open(.reader) } label: { RowLabel(title: "Plug-in code reader", detail: "See why the check engine light is on") { RowIcon("cable.connector") } }
    }
    @ViewBuilder private func care(_ car: Car, _ guide: Guide) -> some View {
        SectionTitle("Service and safety")
        Card {
            Row(id: "service") { app.open(.service(car.id)) } label: { RowLabel(title: "Service", detail: guide.allService.isEmpty ? "What was done, and when" : "The plan in the manual, and what was done") { RowIcon("wrench.and.screwdriver") } }
            Row(id: "recalls") { app.open(.recalls(car.id)) } label: { RowLabel(title: "Safety recalls", detail: "Free fixes from the carmaker") { RowIcon("exclamationmark.shield") } }
            if !guide.allSpecs.isEmpty { Row(id: "facts") { app.open(.facts(car.id)) } label: { RowLabel(title: guide.isElectric ? "Tires and fluids" : "Tires, fuel and fluids", detail: "The right pressure, sizes and types") { RowIcon(guide.isElectric ? "tirepressure" : "fuelpump") } } }
            if !guide.isElectric { reader }
        }
    }
    @ViewBuilder private func cars(_ car: Car?) -> some View {
        SectionTitle("Another car")
        Card {
            ForEach(app.garage.cars.filter { $0.id != car?.id }) { c in
                Row(id: "use-" + c.model) { app.changeCar { $0.current = c.id } } label: { RowLabel(title: "Switch to the \(c.shortName)", hasChevron: false) { RowIcon("arrow.left.arrow.right") } }
            }
            Row(id: "add-another") { app.cover = .addCar } label: { RowLabel(title: "Add a car", detail: "Also a rental, or one you want to buy") { RowIcon("plus") } }
        }
        Button("Remove this car") { isRemoving = true }.buttonStyle(TextButton(color: Look.stop)).padding(.top, 10).accessibilityIdentifier("remove-car")
    }
}

/// Asked only where the manual has other facts for another engine, never while adding the car.
struct EngineCard: View {
    @Environment(AppModel.self) private var app
    let car: Car
    let guide: Guide
    @State private var isHidden = false
    var body: some View {
        if car.version == nil, guide.engineMatters {
            if isHidden { Hint("This is for the \(first). You can pick another engine under Edit.").padding(.bottom, 14) } else {
                Text("Which one do you have?").type(17, 600).padding(.bottom, 2)
                Hint("The manual has different facts for each engine.").padding(.bottom, 10)
                Card {
                    ForEach(guide.choices, id: \.self) { v in Row(id: "version") { app.keeper.change(car.id) { $0.version = v } } label: { RowLabel(v, hasChevron: false) } }
                    Row(id: "version-unknown") { withAnimation { isHidden = true } } label: { RowLabel("I don\u{2019}t know", detail: "Then you see the \(first)", hasChevron: false) }
                }
                .padding(.bottom, 20)
            }
        }
    }
    private var first: String { guide.choices.first.map { String($0.prefix { $0 != "," }) } ?? "first one" }
}

/// Everything there is to learn about the car, on a page of its own.
struct LearnScreen: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let car = app.car, guide = app.guide
        Screen(car == nil ? "How a car works" : "Learn your car") {
            Hint(car == nil ? "General advice for any car." : "For when you have a few quiet minutes, with the car parked.").padding(.top, -8).padding(.bottom, 16)
            Card { Row(id: "ask") { app.open(.ask("")) } label: { RowLabel(title: "Ask a question", detail: "In your own words, typed or spoken") { RowIcon("questionmark.bubble") } } }
            SectionTitle("In front of you")
            Card {
                Row(id: "dash") { app.open(.dash) } label: { RowLabel(title: "What the gauges show", detail: "Tap each part of the dash") { RowIcon("gauge.with.needle") } }
                Row(id: "learn-lights") { app.open(.allLights) } label: { RowLabel(title: "What each light means", detail: "All \(guide.lights.count), with their names") { RowIcon("lightbulb") } }
                Row(id: "startup") { app.open(.startup) } label: { RowLabel(title: "Lights when you start the car", detail: "Which ones should come on and go off") { RowIcon("power") } }
                if !guide.allButtons.isEmpty { Row(id: "buttons") { app.open(.buttons) } label: { RowLabel(title: "What\u{2019}s this button?", detail: "Find it by the word or picture on it") { RowIcon("button.programmable") } } }
            }
            SectionTitle("Behind the scenes")
            Card {
                Row(id: "systems") { app.open(.systems) } label: { RowLabel(title: "How things work", detail: "Brakes, airbags, skid control and more") { RowIcon("gearshape.2") } }
                if !guide.hoodSpots(version: car?.version).isEmpty { Row(id: "hood") { app.open(.hood) } label: { RowLabel(title: guide.isElectric ? "Under the front hood" : "Under the hood", detail: "What each part is, and what to check") { RowIcon("engine.combustion") } } }
            }
            if guide.isGeneral { GeneralNote().padding(.top, 14) }
        }
    }
}

struct OfflineScreen: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Screen("Works without internet") {
            Hint(app.isOnline ? "Your phone is connected now." : "Your phone has no connection now.").padding(.top, -8)
            SectionTitle("Always works")
            Card {
                Tell(icon: "lightbulb", title: "Every light and what to do", detail: "Five cars from their own manual, and any other car")
                Tell(icon: "lifepreserver", title: "Help on the road", detail: "Flat tire, dead battery, engine too hot")
                Tell(icon: "camera", title: "Photos of your dash", detail: "Read on the phone, never sent")
                Tell(icon: "bookmark", title: "What you saved", detail: "Your cars, lights, photos and service history")
            }
            SectionTitle("Needs a connection")
            Card {
                Tell(icon: "exclamationmark.shield", title: "Safety recalls", detail: "They come from a government list")
                Tell(icon: "barcode.viewfinder", title: "Looking up your car by its VIN")
                Tell(icon: "map", title: "Finding a tow truck or repair shop")
                Tell(icon: "book", title: "The full manual online")
            }
        }
    }
}
