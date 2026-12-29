import DashwiseKit
import SwiftUI

/// The dark top of the home screen: the lights of this car, and the dials with the car's screen between them.
struct LitDash: View {
    @Environment(AppModel.self) private var app
    let signs: [String]
    let title: String
    let detail: String
    var hasMore = true
    var beat: (String) -> Lamp.Beat = { _ in .steady }
    var tap: ((String) -> Void)? = nil
    @State private var pressed: String?

    var body: some View {
        GeometryReader { g in
            let k = g.size.width / 402
            ZStack(alignment: .top) {
                if app.guide.isElectric { TouchFrame().frame(width: 316 * k, height: 230 * k).frame(width: g.size.width).offset(y: rowsHeight * k + 16 * k) }
                else { Cluster(hasStrip: false, hasInsets: false).frame(width: 540 * k).frame(width: g.size.width).offset(y: rowsHeight * k - 22 * k) }
                screen(k).frame(width: (app.guide.isElectric ? 250 : 146) * k, height: 96 * k).offset(y: rowsHeight * k + 38 * k)
                grid(k).padding(.horizontal, 13 * k).padding(.top, 2 * k).frame(width: g.size.width)
            }
            .frame(width: g.size.width)
        }
        .aspectRatio(402 / (rowsHeight + 151), contentMode: .fit)
        .clipped()
    }
    private var rows: Int { (signs.count + (hasMore ? 1 : 0) + 5) / 6 }
    private var rowsHeight: CGFloat { CGFloat(rows) * 62 }

    private func screen(_ k: CGFloat) -> some View {
        VStack(spacing: 5 * k) {
            Text(pressed.map(app.name) ?? title).font(Archivo.fixed(23 * k, 700, 96)).tracking(-0.4).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.7)
            if pressed == nil, !detail.isEmpty { Text(detail).font(Archivo.fixed(15.5 * k, 500)).foregroundStyle(Look.dim).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8) }
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
    }
    private func grid(_ k: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(0..<6, id: \.self) { c in cell(r * 6 + c, k).frame(maxWidth: .infinity).frame(height: 62 * k) }
                }
            }
        }
    }
    @ViewBuilder private func cell(_ i: Int, _ k: CGFloat) -> some View {
        if i < signs.count {
            let s = signs[i]
            Button { tap?(s) } label: {
                Lamp(app.art(s), app.color(s), height: 34 * k, maxWidth: 46 * k, beat: beat(s)).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(.rect)
            }
            .buttonStyle(Watched { isDown in pressed = isDown ? s : (pressed == s ? nil : pressed) })
            .disabled(tap == nil).accessibilityLabel(app.name(s)).accessibilityIdentifier("lamp-" + s)
        } else if i == signs.count, hasMore {
            Button { app.open(.allLights) } label: { Text("See\nall").font(Archivo.fixed(15 * k, 600)).multilineTextAlignment(.center).foregroundStyle(.white).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(.rect) }
                .buttonStyle(Quiet()).accessibilityLabel("See all lights with their names").accessibilityIdentifier("all-lights")
        } else { Color.clear }
    }
}

/// The edge of a car's touchscreen, for cars without dials.
struct TouchFrame: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 20).fill(Color(hex: 0x111114))
            .strokeBorder(LinearGradient(colors: [Color(hex: 0xE9EAEE), Color(hex: 0x6B6D75), Color(hex: 0xB9BBC3)], startPoint: .top, endPoint: .bottom), lineWidth: 2.5)
            .accessibilityHidden(true)
    }
}

/// Tells when a finger is down, so the light's name can show before it opens.
private struct Watched: ButtonStyle {
    let change: (Bool) -> Void
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 1.18 : 1).animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, now in change(now) }
    }
}

extension AppModel {
    /// The lights on the home dash: the ones a driver worries about first, in rows by color.
    func homeSigns(_ g: Guide) -> [String] {
        let have = library.signs.map(\.id).filter { g.light($0) != nil }
        func color(_ s: String) -> LightColor { g.light(s)?.color ?? .white }
        let first = ["oil", "charge", "brake", "airbag", "belt", "park", "temp", "door", "electric", "security",
                     "engine", "tire", "abs", "slip", "slipOff", "steering", "gearbox", "brakeYellow", "parkFault", "emergencyBrake", "master", "fuel",
                     "turn", "side", "highAuto", "hold", "high", "low", "fog", "cruise", "lane"]
        let order = first + have.filter { !first.contains($0) }
        // On a car without a manual, two yellow brake lights share one drawing. Only the more urgent one, listed first above, shows here.
        var seen: Set<String> = []
        func pick(_ colors: Set<LightColor>, _ n: Int) -> [String] {
            Array(order.filter { have.contains($0) && colors.contains(color($0)) && seen.insert("\(library.artName($0, guide: g)) \(color($0))").inserted }.prefix(n))
        }
        var out = pick([.red], 6)
        out += pick([.yellow], 12 - out.count)
        out += pick([.green, .blue, .white], 17 - out.count)
        return out
    }
}

struct HomeScreen: View {
    @Environment(AppModel.self) private var app
    @State private var isChoosing = false
    var body: some View {
        Screen(hasBack: false) {
            HStack {
                Button { app.garage.cars.isEmpty ? (app.cover = .addCar) : (isChoosing = true) } label: {
                    HStack(spacing: 8) { Text(app.car?.shortName ?? "Add your car"); Chevron(size: 12).rotationEffect(.degrees(90)) }.frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(Quiet()).accessibilityIdentifier("car-switch")
                Spacer()
                Button { app.open(.roadside) } label: { Text("Help").frame(minHeight: 44).contentShape(.rect) }.buttonStyle(Quiet()).accessibilityIdentifier("help")
            }
        } dash: {
            LitDash(signs: app.homeSigns(app.guide), title: "Which light\nis on?", detail: "Tap it above.", tap: { app.open(app.page(for: $0)) })
        } page: {
            Text("Not sure which one it is?").type(22, 700).tracking(-0.22).padding(.top, 24).accessibilityAddTraits(.isHeader)
            Button { app.cover = .camera } label: { HStack(spacing: 11) { Glyph(.camera, size: 25, color: .white); Text("Take a photo of your dash") } }
                .buttonStyle(MainButton(height: 62)).padding(.top, 14).accessibilityIdentifier("photo")
            HStack(spacing: 0) {
                Button { app.open(.describe("")) } label: {
                    Text("Describe it: \u{201C}yellow car, squiggly lines\u{201D}").type(16, 480).foregroundStyle(Look.soft).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading).contentShape(.rect)
                }
                .accessibilityIdentifier("describe")
                Button { app.open(.describe("\u{1F3A4}")) } label: { Glyph(.mic, size: 23).frame(width: 44, height: 56, alignment: .trailing).contentShape(.rect) }.accessibilityLabel("Describe it by voice")
            }
            .buttonStyle(Quiet()).padding(.horizontal, 16).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Look.edge, lineWidth: 1.5) }.padding(.top, 12)
            .padding(.bottom, 6)
            Row(id: "messages") { app.open(.messages) } label: { RowLabel("There\u{2019}s a message on the car\u{2019}s screen") }
            Row(id: "symptoms") { app.open(.symptoms) } label: { RowLabel("It sounds, smells or feels wrong") }
            Button { app.open(.ask("")) } label: { RowLabel("I have a question") }.buttonStyle(Quiet()).accessibilityIdentifier("ask")
        }
        .confirmationDialog("Which car are you in?", isPresented: $isChoosing, titleVisibility: .visible) {
            ForEach(app.garage.cars) { c in Button(c.shortName) { app.keeper.change { $0.current = c.id } } }
            Button("Add another car") { app.cover = .addCar }
        }
    }
}
