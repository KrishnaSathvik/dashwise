import DashwiseKit
import SwiftUI

/// Everything behind the car's name: which car it is, its manual's plan and numbers, and learning how it works.
struct CarScreen: View {
    @Environment(AppModel.self) private var app
    @State private var isRemoving = false
    var body: some View {
        let car = app.car, guide = app.guide
        Screen(bar: { if let car { Button("Edit") { app.cover = .editCar(car.id) }.buttonStyle(TextButton()).accessibilityIdentifier("edit-car") } }, page: {
            head(car)
            if let car { care(car, guide) }
            SectionTitle(car == nil ? "Learn about cars" : "Get to know it")
            Card { Row(id: "learn") { app.open(.learn) } label: { RowLabel(title: car == nil ? "How a car works" : "Learn your car", detail: guide.allButtons.isEmpty ? "The dials, the lights and how things work" : "The dials, the buttons and what\u{2019}s under the hood") { RowIcon("book") } } }
            if !app.garage.cars.isEmpty { cars(car) }
        })
        .confirmationDialog("Remove \(car?.shortName ?? "")?", isPresented: $isRemoving, titleVisibility: .visible) {
            Button("Remove the car and what you saved for it", role: .destructive) { if let car { app.keeper.remove(car: car.id); app.carChanged(); app.home() } }
        } message: { Text("Its saved lights, photos and service notes go too. This can\u{2019}t be undone.") }
    }
    @ViewBuilder private func head(_ car: Car?) -> some View {
        if let car {
            CarPicture(car: car, width: 210).padding(.top, 6).padding(.leading, -6)
            Text(car.nickname ?? car.fullName).headline().padding(.top, 12).accessibilityAddTraits(.isHeader)
            let small = [car.nickname == nil ? nil : car.fullName, car.version, car.isShortStay ? "Rental or borrowed" : nil].compactMap { $0 }.joined(separator: "\n")
            if !small.isEmpty { Text(small).type(17).foregroundStyle(Look.soft).padding(.top, 4) }
            if car.guide == nil { Button("What works for this car") { app.open(.notCovered(car.id)) }.buttonStyle(TextButton()) }
        } else {
            Text("Which car is it?").headline().padding(.top, 6).accessibilityAddTraits(.isHeader)
            Para("Choose it, and the answers come from its own owner\u{2019}s manual. Without it you get general help for any car.").padding(.top, 8)
            Button("Choose my car") { app.cover = .addCar }.buttonStyle(.main).padding(.horizontal, 16 - Look.side).padding(.top, 18).accessibilityIdentifier("add-first")
        }
    }
    @ViewBuilder private func care(_ car: Car, _ guide: Guide) -> some View {
        SectionTitle("Look after it")
        Card {
            Row(id: "service") { app.open(.service(car.id)) } label: { RowLabel(title: "Service", detail: "What the manual plans, and your notes") { RowIcon("wrench.and.screwdriver") } }
            Row(id: "recalls") { app.open(.recalls(car.id)) } label: { RowLabel(title: "Safety recalls", detail: "Free fixes from the carmaker") { RowIcon("exclamationmark.shield") } }
            if !guide.allSpecs.isEmpty { Row(id: "facts") { app.open(.facts(car.id)) } label: { RowLabel(title: "Tires, fuel and fluids", detail: "Which ones to use") { RowIcon("fuelpump") } } }
            if !guide.isElectric { Row(id: "reader") { app.open(.reader) } label: { RowLabel(title: "Plug-in reader", detail: "Read the car\u{2019}s own codes") { RowIcon("cable.connector") } } }
        }
    }
    @ViewBuilder private func cars(_ car: Car?) -> some View {
        SectionTitle("Another car")
        Card {
            ForEach(app.garage.cars.filter { $0.id != car?.id }) { c in
                Row(id: "use-" + c.model) { app.keeper.change { $0.current = c.id }; app.photo = nil } label: { RowLabel(title: "Switch to the \(c.shortName)", hasChevron: false) { RowIcon("arrow.left.arrow.right") } }
            }
            Row(id: "add-another") { app.cover = .addCar } label: { RowLabel(title: "Add a car", detail: "Also a rental, or one you want to buy") { RowIcon("plus") } }
        }
        Button("Remove this car") { isRemoving = true }.buttonStyle(TextButton(color: Look.stop)).padding(.top, 10).accessibilityIdentifier("remove-car")
    }
}

/// Everything there is to learn about the car, on a page of its own.
struct LearnScreen: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let car = app.car, guide = app.guide
        Screen(car == nil ? "How a car works" : "Learn your car") {
            Hint(car == nil ? "General help for any car." : "For when you have a few quiet minutes, with the car parked.").padding(.top, -8).padding(.bottom, 16)
            Card { Row(id: "ask") { app.open(.ask("")) } label: { RowLabel(title: "Ask a question", detail: "In your own words, typed or spoken") { RowIcon("questionmark.bubble") } } }
            SectionTitle("In front of you")
            Card {
                Row(id: "dash") { app.open(.dash) } label: { RowLabel(title: "What the dials show", detail: "Tap each part of the dash") { RowIcon("gauge.with.needle") } }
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
                Tell(icon: "lightbulb", title: "Every light and what to do", detail: "All five cars, and general help for any other")
                Tell(icon: "lifepreserver", title: "Help on the road", detail: "Flat tire, dead battery, engine too hot")
                Tell(icon: "camera", title: "Photos of your dash", detail: "Read on the phone, never sent")
                Tell(icon: "bookmark", title: "What you saved", detail: "Your cars, lights, photos and service notes")
            }
            SectionTitle("Needs a connection")
            Card {
                Tell(icon: "exclamationmark.shield", title: "Safety recalls", detail: "They come from a government list")
                Tell(icon: "barcode.viewfinder", title: "Your car by its number")
                Tell(icon: "book", title: "The full manual online")
            }
        }
    }
}
