import DashwiseKit
import SwiftUI

/// Every screen: a black bar that stays, a dark dash that scrolls away, a white page, and maybe buttons that stay at the bottom.
struct Screen<Bar: View, Dash: View, Page: View, Foot: View>: View {
    var hasBack = true
    var isDark = false
    @ViewBuilder var bar: Bar
    @ViewBuilder var dash: Dash
    @ViewBuilder var page: Page
    @ViewBuilder var foot: Foot

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                if hasBack { BackButton() }
                bar.frame(maxWidth: .infinity, alignment: .leading)
            }
            .type(17, 600).foregroundStyle(.white)
            .padding(.horizontal, Look.side).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(Look.dash.ignoresSafeArea(edges: .top))
            ScrollView {
                VStack(spacing: 0) {
                    dash.frame(maxWidth: .infinity).background(alignment: .bottom) { Look.dash.frame(height: 1500) }.environment(\.colorScheme, .dark)
                    VStack(alignment: .leading, spacing: 0) { page }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Look.side).padding(.bottom, 28)
                        .foregroundStyle(isDark ? .white : Look.ink)
                        .background(isDark ? Look.dash : Look.page)
                        .environment(\.colorScheme, isDark ? .dark : .light)
                }
            }
            .defaultScrollAnchor(Launch.isDown ? .bottom : .top)
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
            .background(isDark ? Look.dash : Look.page)
            if Foot.self != EmptyView.self {
                foot.padding(.horizontal, Look.side).padding(.top, 12).padding(.bottom, 10)
                    .frame(maxWidth: .infinity)
                    .background(alignment: .top) { (isDark ? Look.dash : Look.page).ignoresSafeArea(edges: .bottom) }
                    .environment(\.colorScheme, isDark ? .dark : .light)
            }
        }
        .background(isDark ? Look.dash : Look.page)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden()
    }
}
extension Screen where Foot == EmptyView {
    init(hasBack: Bool = true, isDark: Bool = false, @ViewBuilder bar: () -> Bar, @ViewBuilder dash: () -> Dash, @ViewBuilder page: () -> Page) {
        self.hasBack = hasBack; self.isDark = isDark; self.bar = bar(); self.dash = dash(); self.page = page(); self.foot = EmptyView()
    }
}

private struct GoBackKey: EnvironmentKey { static let defaultValue: (@MainActor @Sendable () -> Void)? = nil }
extension EnvironmentValues { var goBack: (@MainActor @Sendable () -> Void)? { get { self[GoBackKey.self] } set { self[GoBackKey.self] = newValue } } }

struct BackButton: View {
    @Environment(\.goBack) private var goBack
    @Environment(\.dismiss) private var dismiss
    var color = Color.white
    var body: some View {
        Button { if let goBack { goBack() } else { dismiss() } } label: {
            Chevron(size: 20, weight: 2.6).rotationEffect(.degrees(180)).foregroundStyle(color)
                .frame(width: 44, height: 44, alignment: .leading).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel("Back").accessibilityIdentifier("back")
        .frame(width: 26, alignment: .leading)
    }
}

struct Chevron: View {
    var size: CGFloat = 13
    var weight: CGFloat = 2.2
    var body: some View {
        Path { p in p.move(to: CGPoint(x: 1, y: 1)); p.addLine(to: CGPoint(x: size * 0.46, y: size / 2)); p.addLine(to: CGPoint(x: 1, y: size - 1)) }
            .stroke(style: StrokeStyle(lineWidth: weight)).frame(width: size * 0.56, height: size).accessibilityHidden(true)
    }
}

struct Rule: View { var color = Look.line; var height: CGFloat = 1; var body: some View { color.frame(height: height).frame(maxWidth: .infinity).accessibilityHidden(true) } }

struct MainButton: ButtonStyle {
    enum Kind { case filled, outlined, onDark }
    var kind = Kind.filled
    var height: CGFloat = 58
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .type(18.5, 640).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75)
            .foregroundStyle(kind == .filled ? .white : kind == .outlined ? Look.ink : Look.ink)
            .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: height)
            .background(kind == .filled ? Look.ink : .white, in: .rect(cornerRadius: 12))
            .overlay { if kind == .outlined { RoundedRectangle(cornerRadius: 12).strokeBorder(Look.ink, lineWidth: 1.75) } }
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.35)
            .contentShape(.rect)
    }
}
extension ButtonStyle where Self == MainButton {
    static var main: MainButton { MainButton() }
    static var outlined: MainButton { MainButton(kind: .outlined) }
    static var onDark: MainButton { MainButton(kind: .onDark) }
}

/// A line of text that opens something.
struct RowLabel<Lead: View>: View {
    let title: String
    var detail: String? = nil
    var trailing: String? = nil
    var hasChevron = true
    var isStrong = false
    @ViewBuilder var lead: Lead
    var body: some View {
        HStack(spacing: 14) {
            lead
            VStack(alignment: .leading, spacing: 3) {
                Text(title).type(isStrong ? 20 : 17, isStrong ? 720 : 620).tracking(isStrong ? -0.3 : 0)
                if let detail, !detail.isEmpty { Text(detail).type(15).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true) }
            }
            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            if let trailing { Text(trailing).type(15.5, 540).foregroundStyle(Look.soft).multilineTextAlignment(.trailing) }
            if hasChevron { Chevron() }
        }
        .foregroundStyle(Look.ink).padding(.vertical, 13).contentShape(.rect)
    }
}
extension RowLabel where Lead == EmptyView {
    init(_ title: String, detail: String? = nil, trailing: String? = nil, hasChevron: Bool = true, isStrong: Bool = false) {
        self.title = title; self.detail = detail; self.trailing = trailing; self.hasChevron = hasChevron; self.isStrong = isStrong; self.lead = EmptyView()
    }
}

/// A tappable line with a thin rule under it.
struct Row<Label: View>: View {
    var id: String? = nil
    let action: () -> Void
    @ViewBuilder var label: Label
    var body: some View {
        VStack(spacing: 0) {
            Button(action: action) { label }.buttonStyle(Quiet()).accessibilityIdentifier(id ?? "")
            Rule()
        }
    }
}
struct Quiet: ButtonStyle { func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.5 : 1).contentShape(.rect) } }

/// "Still working   Your normal brakes"
struct Fact: View {
    @Environment(\.dynamicTypeSize) private var type
    let label: String
    let text: String
    var isStacked = false
    var body: some View {
        VStack(spacing: 0) {
            Group {
                if isStacked || type.isAccessibilitySize || label.count > 14 {
                    VStack(alignment: .leading, spacing: 2) { Text(label).type(16, 680); Text(text).type(16) }.frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 12) { Text(label).type(16, 680).frame(width: 106, alignment: .leading); Text(text).type(16).frame(maxWidth: .infinity, alignment: .leading) }
                }
            }
            .fixedSize(horizontal: false, vertical: true).padding(.vertical, 10)
            Rule()
        }
        .accessibilityElement(children: .combine)
    }
}

struct Steps: View {
    let steps: [String]
    var isBig = false
    var body: some View {
        VStack(spacing: 0) {
            Rule(color: Look.ink, height: 2.5)
            ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text("\(i + 1)").type(isBig ? 22 : 18.5, 720, width: 112).frame(width: 36, alignment: .leading)
                    Text(s).type(isBig ? 22 : 18.5, isBig ? 660 : 600).tracking(isBig ? -0.26 : 0).frame(maxWidth: .infinity, alignment: .leading)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, isBig ? 14 : 12)
                .accessibilityElement(children: .combine).accessibilityLabel("Step \(i + 1). \(s)")
                Rule()
            }
        }
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).type(22, 700).tracking(-0.22).padding(.top, 28).padding(.bottom, 6).accessibilityAddTraits(.isHeader) }
}

struct Para: View {
    let text: String
    var size: CGFloat = 16.5
    init(_ text: String, size: CGFloat = 16.5) { self.text = text; self.size = size }
    var body: some View { Text(text).type(size).lineSpacing(3).fixedSize(horizontal: false, vertical: true) }
}

/// Where a fact comes from. Tapping shows the page to look for.
struct SourceLine: View {
    @Environment(AppModel.self) private var app
    let source: Source
    var text: String? = nil
    var body: some View {
        Button { app.open(.source(source)) } label: {
            Text(text ?? app.library.words(for: source, guide: app.guide)).type(14.5, 560).multilineTextAlignment(.leading)
                .padding(.bottom, 2).overlay(alignment: .bottom) { Look.ink.frame(height: 1.5) }.padding(.vertical, 9).contentShape(.rect)
        }
        .buttonStyle(Quiet()).accessibilityIdentifier("source").accessibilityHint("Shows where to find this")
    }
}

/// Said on every answer that isn't from the car's own manual.
struct GeneralNote: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(app.garage.car == nil ? "General help for any car. Add yours for its own answers." : "General help. We don\u{2019}t have your car\u{2019}s manual, so check it there too.")
                .type(15, 560).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityIdentifier("general-note")
    }
}

/// Asks before anything is sent or removed.
struct Field: View {
    let hint: String
    @Binding var text: String
    var id = "field"
    var keyboard: UIKeyboardType = .default
    var caps: TextInputAutocapitalization = .sentences
    var isMultiline = false
    var body: some View {
        TextField("", text: $text, prompt: Text(hint).foregroundStyle(Look.soft), axis: isMultiline ? .vertical : .horizontal)
            .lineLimit(isMultiline ? 1...5 : 1...1)
            .type(17, 520).foregroundStyle(Look.ink).tint(Look.ink)
            .keyboardType(keyboard).textInputAutocapitalization(caps).autocorrectionDisabled(id == "vin" || id == "edit-vin")
            .padding(.horizontal, 16).padding(.vertical, 14).frame(minHeight: 54)
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Look.edge, lineWidth: 1.5) }
            .accessibilityLabel(hint).accessibilityIdentifier(id)
    }
}

/// Small line drawings in the weight of the type.
struct Glyph: View {
    enum Kind { case camera, mic, close, photo, plus, check, speaker, stop, pin, phone, flash }
    let kind: Kind
    var size: CGFloat = 22
    var color: Color = Look.ink
    init(_ kind: Kind, size: CGFloat = 22, color: Color = Look.ink) { self.kind = kind; self.size = size; self.color = color }
    var body: some View {
        Canvas { c, s in
            let k = s.width / 24
            func P(_ f: (inout Path) -> Void) { var p = Path(); f(&p); c.stroke(p.applying(.init(scaleX: k, y: k)), with: .color(color), style: StrokeStyle(lineWidth: 2.1 * k, lineCap: .round, lineJoin: .round)) }
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
            switch kind {
            case .camera:
                P { $0.addLines([pt(2, 7), pt(7, 7), pt(9, 3.5), pt(15, 3.5), pt(17, 7), pt(22, 7), pt(22, 20), pt(2, 20)]); $0.closeSubpath() }
                P { $0.addEllipse(in: CGRect(x: 8, y: 9, width: 8, height: 8)) }
            case .mic:
                P { $0.addRoundedRect(in: CGRect(x: 8.5, y: 1.5, width: 7, height: 12.5), cornerSize: CGSize(width: 3.5, height: 3.5)) }
                P { $0.addArc(center: pt(12, 11), radius: 7, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false) }
                P { $0.move(to: pt(12, 18)); $0.addLine(to: pt(12, 22.5)) }
            case .close: P { $0.move(to: pt(5, 5)); $0.addLine(to: pt(19, 19)); $0.move(to: pt(19, 5)); $0.addLine(to: pt(5, 19)) }
            case .photo:
                P { $0.addRoundedRect(in: CGRect(x: 2.5, y: 4, width: 19, height: 16), cornerSize: CGSize(width: 2, height: 2)) }
                P { $0.addLines([pt(3, 17), pt(9, 11), pt(14, 16), pt(17, 13), pt(21, 17)]) }
            case .plus: P { $0.move(to: pt(12, 4)); $0.addLine(to: pt(12, 20)); $0.move(to: pt(4, 12)); $0.addLine(to: pt(20, 12)) }
            case .check: P { $0.addLines([pt(4, 13), pt(9.5, 18.5), pt(20, 6)]) }
            case .speaker:
                P { $0.addLines([pt(3, 9), pt(7, 9), pt(12, 4.5), pt(12, 19.5), pt(7, 15), pt(3, 15)]); $0.closeSubpath() }
                P { $0.addArc(center: pt(12, 12), radius: 5, startAngle: .degrees(-45), endAngle: .degrees(45), clockwise: false) }
                P { $0.addArc(center: pt(12, 12), radius: 9, startAngle: .degrees(-45), endAngle: .degrees(45), clockwise: false) }
            case .stop: P { $0.addRoundedRect(in: CGRect(x: 6, y: 6, width: 12, height: 12), cornerSize: CGSize(width: 1.5, height: 1.5)) }
            case .pin:
                P { $0.move(to: pt(12, 22)); $0.addCurve(to: pt(5, 9.5), control1: pt(9, 17), control2: pt(5, 14)); $0.addArc(center: pt(12, 9), radius: 7, startAngle: .degrees(176), endAngle: .degrees(4), clockwise: false); $0.addCurve(to: pt(12, 22), control1: pt(19, 14), control2: pt(15, 17)) }
                P { $0.addEllipse(in: CGRect(x: 9.5, y: 6.5, width: 5, height: 5)) }
            case .phone:
                P { $0.move(to: pt(5, 3)); $0.addLine(to: pt(9, 3)); $0.addLine(to: pt(11, 8)); $0.addLine(to: pt(8.5, 10)); $0.addCurve(to: pt(14, 15.5), control1: pt(9.5, 12.5), control2: pt(11.5, 14.5)); $0.addLine(to: pt(16, 13)); $0.addLine(to: pt(21, 15)); $0.addLine(to: pt(21, 19)); $0.addCurve(to: pt(5, 3), control1: pt(20, 24), control2: pt(1, 6)) }
            case .flash: P { $0.addLines([pt(13, 2), pt(5, 14), pt(11, 14), pt(10, 22), pt(19, 9.5), pt(13, 9.5)]); $0.closeSubpath() }
            }
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
}
