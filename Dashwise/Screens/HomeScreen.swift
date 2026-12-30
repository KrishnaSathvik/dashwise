import DashwiseKit
import SwiftUI

extension AppModel {
    /// The lights a driver worries about first: four red ones and four yellow ones that this car has.
    func homeSigns(_ g: Guide) -> [String] {
        let first = ["oil", "charge", "brake", "airbag", "belt", "electric", "temp", "park", "door", "security",
                     "engine", "tire", "abs", "slip", "steering", "gearbox", "brakeYellow", "parkFault", "emergencyBrake", "master", "slipOff", "fuel"]
        let order = (first + library.signs.map(\.id).filter { !first.contains($0) }).filter { g.light($0) != nil }
        // On a car without a manual, two yellow brake lights share one drawing. Only the first shows here.
        var seen: Set<String> = []
        func pick(_ color: LightColor) -> [String] {
            Array(order.filter { g.light($0)?.color == color && seen.insert(library.artName($0, guide: g)).inserted }.prefix(4))
        }
        return pick(.red) + pick(.yellow)
    }
    /// A name short enough to sit under a small drawing.
    func shortName(_ sign: String) -> String {
        ["oil": "Oil pressure", "charge": "Battery", "brake": "Brakes", "airbag": "Airbag", "engine": "Check engine", "tire": "Tire pressure", "abs": "Anti-lock", "slip": "Skid control", "belt": "Seat belt", "electric": "Car system"][sign] ?? name(sign)
    }
}

/// The car as a small picture. Only sedans look like our own drawing, so other cars get a plain outline.
struct CarPicture: View {
    let car: Car?
    var width: CGFloat = 92
    var body: some View {
        if let m = car?.model, ["Altima", "Civic"].contains(where: { m.contains($0) }) { Image("CarSedan").resizable().scaledToFit().frame(width: width) }
        else { Image(systemName: ["RAV4", "CR-V", "Model Y"].contains { car?.model.contains($0) == true } ? "suv.side" : "car.side").font(.system(size: width * 0.28, weight: .regular)).foregroundStyle(Look.soft).frame(minWidth: width * 0.5) }
    }
}

struct HomeScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var textSize
    var body: some View {
        Screen(hasBack: false, bar: { bar }, page: {
            Text("What light\ndo you see?").type(40, 720).tracking(-0.9).fixedSize(horizontal: false, vertical: true).padding(.top, 16).padding(.bottom, 22).accessibilityAddTraits(.isHeader)
            // With very large letters the lights fill the screen, so the photo button comes before them and stays in sight.
            if textSize.isAccessibilitySize { photo.padding(.bottom, 16) }
            DashPanel { lights }
            if !textSize.isAccessibilitySize { photo.padding(.top, 20) }
            Text("Can\u{2019}t find it, or not a light?").type(15, 540).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 20).padding(.bottom, 9).accessibilityAddTraits(.isHeader)
            others.padding(.horizontal, 16 - Look.side)
        })
    }
    private var photo: some View {
        Button { app.cover = .camera } label: { IconLabel(.camera, "Take a photo of your dash") }.buttonStyle(MainButton(height: 60)).accessibilityIdentifier("photo")
            .padding(.horizontal, 16 - Look.side)
    }
    /// The other ways in: small, but always in sight.
    private var others: some View {
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            other("Describe it", .words, "describe", "Describe the light in your own words") { app.open(.describe("")) }
            other("Message from the car", .message, "messages", "A message on the car\u{2019}s screen") { app.open(.messages) }
            other("Sound, smell or feel", .sound, "symptoms", "A sound, a smell or a feeling") { app.open(.symptoms) }
        }
    }
    private func other(_ title: String, _ icon: Glyph.Kind, _ id: String, _ spoken: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                if !textSize.isAccessibilitySize { Glyph(icon, size: 19, color: Look.green) }
                Text(title).type(13, 560).foregroundStyle(Look.ink).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85)
            }
            .padding(.horizontal, 4).frame(maxWidth: .infinity, minHeight: 66).background(Look.card, in: .rect(cornerRadius: Look.Corner.button)).contentShape(.rect)
        }
        .buttonStyle(Quiet()).accessibilityLabel(spoken).accessibilityIdentifier(id)
    }
    private var bar: some View {
        HStack(spacing: 8) {
            if let car = app.car {
                Menu {
                    ForEach(app.garage.cars) { c in
                        Button { app.changeCar { $0.current = c.id } } label: { if c.id == car.id { Label(c.shortName, systemImage: "checkmark") } else { Text(c.shortName) } }
                    }
                    Divider()
                    Button { app.cover = .addCar } label: { Label("Add a car", systemImage: "plus") }
                } label: { name(car.shortName, "chevron.down") }
                .accessibilityLabel("\(car.shortName). Switch cars").accessibilityIdentifier("car-switch")
            } else {
                Button { app.cover = .addCar } label: { name("Add your car", "plus") }.accessibilityIdentifier("car-switch")
            }
            Spacer(minLength: 0)
            Button { app.open(.settings) } label: { Glyph(.gear, size: 22).frame(width: 44, height: 44, alignment: .trailing).contentShape(.rect) }.accessibilityLabel("Settings").accessibilityIdentifier("settings")
        }
        .buttonStyle(Quiet()).foregroundStyle(Look.ink).padding(.leading, Look.side - 10)
    }
    private func name(_ text: String, _ icon: String) -> some View {
        HStack(spacing: 8) {
            if !textSize.isAccessibilitySize { CarPicture(car: app.car) }
            Text(text).type(17, 600).lineLimit(1).minimumScaleFactor(0.7)
            Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundStyle(Look.soft)
        }
        .foregroundStyle(Look.ink).frame(minHeight: 44).contentShape(.rect)
    }
    private var lights: some View {
        let signs = app.homeSigns(app.guide), big = textSize.isAccessibilitySize
        return VStack(spacing: 0) {
            HStack {
                Text("Tap the one you see").type(17, 600)
                Spacer(minLength: 8)
                Button { app.open(.allLights) } label: { HStack(spacing: 4) { Text("All \(app.guide.lights.count)").type(15, 600); Chevron(size: 12, color: Look.onDash) }.foregroundStyle(Look.onDash).frame(minWidth: 60, minHeight: 44, alignment: .trailing).contentShape(.rect) }
                    .buttonStyle(Quiet()).accessibilityLabel("See all lights with their names").accessibilityIdentifier("all-lights")
            }
            .padding(.horizontal, 20).padding(.top, 8)
            ForEach(rows(signs, big ? 2 : 4), id: \.self) { row in
                if row != rows(signs, big ? 2 : 4).first { Color.white.opacity(0.11).frame(height: 1).padding(.horizontal, 8) }
                HStack(alignment: .top, spacing: 0) {
                    ForEach(row, id: \.self) { s in
                        Button { app.open(.check(s)) } label: {
                            VStack(spacing: 12) {
                                Lamp(app.art(s), app.color(s), height: 42, maxWidth: 54).frame(height: 48)
                                Text(app.shortName(s)).type(12.5, 540).foregroundStyle(Color(hex: 0xD5DEEC)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity, minHeight: 118).contentShape(.rect)
                        }
                        .buttonStyle(Quiet()).accessibilityLabel(app.name(s)).accessibilityIdentifier("lamp-" + s)
                    }
                }
                .padding(.horizontal, 8)
            }
            Color.clear.frame(height: 6)
        }
    }
    private func rows(_ s: [String], _ n: Int) -> [[String]] { stride(from: 0, to: s.count, by: n).map { Array(s[$0..<min($0 + n, s.count)]) } }
}
