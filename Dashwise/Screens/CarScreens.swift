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
            SectionTitle("Learn your car")
            Card {
                Row(id: "dash") { app.open(.dash) } label: { RowLabel("What the dials show") }
                Row(id: "startup") { app.open(.startup) } label: { RowLabel("Lights when you start the car") }
                Row(id: "systems") { app.open(.systems) } label: { RowLabel("How things work") }
                if !guide.allButtons.isEmpty { Row(id: "buttons") { app.open(.buttons) } label: { RowLabel("What\u{2019}s this button?") } }
                if !guide.hoodSpots(version: car?.version).isEmpty { Row(id: "hood") { app.open(.hood) } label: { RowLabel(guide.isElectric ? "Under the front hood" : "Under the hood") } }
                Row(id: "ask") { app.open(.ask("")) } label: { RowLabel("Ask a question") }
            }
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
            Row(id: "service") { app.open(.service(car.id)) } label: { RowLabel("Service", detail: "What the manual says, and your notes") }
            if !guide.allSpecs.isEmpty { Row(id: "facts") { app.open(.facts(car.id)) } label: { RowLabel("Tires, fuel and fluids", detail: "What to use") } }
            Row(id: "recalls") { app.open(.recalls(car.id)) } label: { RowLabel("Safety recalls", detail: "Look up this model") }
            if !guide.isElectric { Row(id: "reader") { app.open(.reader) } label: { RowLabel("Plug-in reader", detail: "Read the car\u{2019}s own codes") } }
        }
    }
    @ViewBuilder private func cars(_ car: Car?) -> some View {
        SectionTitle("Another car")
        Card {
            ForEach(app.garage.cars.filter { $0.id != car?.id }) { c in
                Row(id: "use-" + c.model) { app.keeper.change { $0.current = c.id }; app.photo = nil } label: { RowLabel("Use the \(c.shortName)", hasChevron: false) }
            }
            Row(id: "add-another") { app.cover = .addCar } label: { RowLabel("Add a car", detail: "Also a rental, or one you want to buy") }
        }
        Button("Remove this car") { isRemoving = true }.buttonStyle(TextButton(color: Look.stop)).padding(.top, 10).accessibilityIdentifier("remove-car")
    }
}

struct OfflineScreen: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Screen("Works without internet") {
            Hint(app.isOnline ? "Your phone is connected now." : "Your phone has no connection now.").padding(.top, -8)
            SectionTitle("Already on your phone")
            Card {
                ForEach(app.library.guides) { g in Fact(label: g.yearsText, text: "\(g.make ?? "") \(g.model ?? "")") }
                Fact(label: "Any car", text: "General help and roadside steps"); Fact(label: "Photos", text: "Read on the phone, never sent"); Fact(label: "Yours", text: "Your cars, saved lights, photos and service notes")
            }
            SectionTitle("Needs a connection")
            Card { Fact(label: "Car number", text: "Finding your car by its number"); Fact(label: "Recalls", text: "Checking the government\u{2019}s list"); Fact(label: "Manuals", text: "Opening the full book online") }
        }
    }
}
