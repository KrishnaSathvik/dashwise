import DashwiseKit
import SwiftUI

/// Every screen: a slim bar, a big title, the page, and maybe buttons that stay at the bottom.
struct Screen<Bar: View, Page: View, Foot: View>: View {
    let title: String?
    let hasBack: Bool
    let bar: Bar
    let page: Page
    let foot: Foot

    init(_ title: String? = nil, hasBack: Bool = true, @ViewBuilder bar: () -> Bar, @ViewBuilder page: () -> Page, @ViewBuilder foot: () -> Foot) {
        self.title = title; self.hasBack = hasBack; self.bar = bar(); self.page = page(); self.foot = foot()
    }

    var body: some View {
        VStack(spacing: 0) {
            if hasBack || Bar.self != EmptyView.self {
                HStack(spacing: 8) {
                    if hasBack { BackButton() }
                    Spacer(minLength: 0)
                    bar
                }
                .type(17, 500).foregroundStyle(Look.link)
                .padding(.leading, 8).padding(.trailing, Look.side).frame(minHeight: 44)
            } else { Color.clear.frame(height: 8) }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let title { Text(title).headline().padding(.top, 6).padding(.bottom, 16).accessibilityAddTraits(.isHeader).accessibilityIdentifier("title") }
                    page
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Look.side).padding(.bottom, 28)
            }
            .defaultScrollAnchor(Launch.isDown ? .bottom : .top)
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
            if Foot.self != EmptyView.self {
                foot.padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 10).frame(maxWidth: .infinity)
                    .overlay(alignment: .top) { Rule() }
            }
        }
        .foregroundStyle(Look.ink)
        .background(Look.page.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden()
    }
}
extension Screen where Bar == EmptyView, Foot == EmptyView {
    init(_ title: String? = nil, hasBack: Bool = true, @ViewBuilder page: () -> Page) { self.init(title, hasBack: hasBack, bar: { EmptyView() }, page: page, foot: { EmptyView() }) }
}
extension Screen where Foot == EmptyView {
    init(_ title: String? = nil, hasBack: Bool = true, @ViewBuilder bar: () -> Bar, @ViewBuilder page: () -> Page) { self.init(title, hasBack: hasBack, bar: bar, page: page, foot: { EmptyView() }) }
}
extension Screen where Bar == EmptyView {
    init(_ title: String? = nil, hasBack: Bool = true, @ViewBuilder page: () -> Page, @ViewBuilder foot: () -> Foot) { self.init(title, hasBack: hasBack, bar: { EmptyView() }, page: page, foot: foot) }
}

private struct GoBackKey: EnvironmentKey { static let defaultValue: (@MainActor @Sendable () -> Void)? = nil }
extension EnvironmentValues { var goBack: (@MainActor @Sendable () -> Void)? { get { self[GoBackKey.self] } set { self[GoBackKey.self] = newValue } } }

struct BackButton: View {
    @Environment(\.goBack) private var goBack
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Button { if let goBack { goBack() } else { dismiss() } } label: {
            Image(systemName: "chevron.left").font(.system(size: 21, weight: .semibold)).foregroundStyle(Look.link).frame(width: 44, height: 44).contentShape(.rect)
        }
        .buttonStyle(Quiet()).accessibilityLabel("Back").accessibilityIdentifier("back")
    }
}

struct Chevron: View {
    var size: CGFloat = 14
    var color = Look.link
    var body: some View { Image(systemName: "chevron.right").font(.system(size: size, weight: .semibold)).foregroundStyle(color).accessibilityHidden(true) }
}

struct Rule: View { var color = Look.line; var height: CGFloat = 1; var body: some View { color.frame(height: height).frame(maxWidth: .infinity).accessibilityHidden(true) } }

/// A piece of the dashboard. The quiet marks at its sides are the edges of two dials.
struct DashPanel<Content: View>: View {
    var hasTicks = false
    var fill = Look.dash
    @ViewBuilder var content: Content
    var body: some View {
        content.frame(maxWidth: .infinity).foregroundStyle(.white).environment(\.colorScheme, .dark)
            .background { fill.overlay { if hasTicks { DialEdges() } } }
            .clipShape(.rect(cornerRadius: Look.Corner.panel))
            .overlay { if fill == Look.dash { RoundedRectangle(cornerRadius: Look.Corner.panel).strokeBorder(Look.dashEdge, lineWidth: 1) } }
            .padding(.horizontal, 16 - Look.side)
    }
}
private struct DialEdges: View {
    var body: some View {
        Canvas { c, s in
            let r: CGFloat = 160
            for side in [CGFloat(1), -1] {
                let x = side > 0 ? 74 - r : s.width - 74 + r
                for i in -14...14 {
                    let a = CGFloat(i) * 5 * .pi / 180, isLong = i % 4 == 0, inner = r - (isLong ? 15 : 8)
                    var p = Path()
                    p.move(to: CGPoint(x: x + side * r * cos(a), y: s.height / 2 + r * sin(a)))
                    p.addLine(to: CGPoint(x: x + side * inner * cos(a), y: s.height / 2 + inner * sin(a)))
                    c.stroke(p, with: .color(Look.ticks), style: StrokeStyle(lineWidth: isLong ? 2.5 : 1.5, lineCap: .round))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Lines that belong together. Each line draws a rule under itself, and the last one is cut off here.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }.padding(.bottom, -1)
            .padding(.horizontal, 16).background(Look.card).clipShape(.rect(cornerRadius: Look.Corner.card))
            .padding(.horizontal, 16 - Look.side)
    }
}

struct MainButton: ButtonStyle {
    enum Kind { case filled, tinted, quiet, outline, stop, onDark }
    var kind = Kind.filled
    var height: CGFloat = 56
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .type(17, 600).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75)
            .foregroundStyle(front)
            .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: height)
            .background(back, in: .rect(cornerRadius: Look.Corner.button))
            .overlay { if kind == .outline { RoundedRectangle(cornerRadius: Look.Corner.button).strokeBorder(Look.line, lineWidth: 1.5) } }
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .contentShape(.rect)
    }
    private var front: Color { switch kind { case .filled, .stop: .white; case .tinted: Look.onTint; case .quiet: Look.ink; case .outline: Look.green; case .onDark: Color(hex: 0x0B1830) } }
    private var back: Color { switch kind { case .filled: Look.blue; case .stop: Look.stopFill; case .tinted: Look.tint; case .quiet: Look.card; case .outline: .clear; case .onDark: .white } }
}
extension ButtonStyle where Self == MainButton {
    static var main: MainButton { MainButton() }
    static var tinted: MainButton { MainButton(kind: .tinted) }
    static var quiet: MainButton { MainButton(kind: .quiet) }
    static var stop: MainButton { MainButton(kind: .stop) }
    static var onDark: MainButton { MainButton(kind: .onDark) }
}

/// Two buttons side by side, or one above the other when the letters are very large.
struct Pair<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var textSize
    @ViewBuilder var content: Content
    var body: some View {
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
        layout { content }
    }
}

/// Words that can be tapped.
struct TextButton: ButtonStyle {
    var color = Look.link
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.type(17, 500).foregroundStyle(color).frame(minHeight: 44).opacity(configuration.isPressed ? 0.5 : 1).contentShape(.rect)
    }
}
struct Quiet: ButtonStyle { func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.5 : 1).contentShape(.rect) } }

struct IconLabel: View {
    let icon: Glyph.Kind
    let text: String
    init(_ icon: Glyph.Kind, _ text: String) { self.icon = icon; self.text = text }
    @Environment(\.dynamicTypeSize) private var textSize
    var body: some View {
        HStack(spacing: 10) {
            // With very large letters the words need the room.
            if !textSize.isAccessibilitySize { Image(systemName: icon.name).font(.system(size: 20, weight: .medium)) }
            Text(text)
        }
    }
}

/// A line of text that opens something.
struct RowLabel<Lead: View>: View {
    let title: String
    var detail: String? = nil
    var trailing: String? = nil
    var hasChevron = true
    var detailColor = Look.soft
    @ViewBuilder var lead: Lead
    var body: some View {
        HStack(spacing: 14) {
            lead
            VStack(alignment: .leading, spacing: 2) {
                Text(title).type(17, detail == nil ? 520 : 600)
                if let detail, !detail.isEmpty { Text(detail).type(15).foregroundStyle(detailColor).fixedSize(horizontal: false, vertical: true) }
            }
            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            if let trailing { Text(trailing).type(15).foregroundStyle(Look.soft).multilineTextAlignment(.trailing) }
            if hasChevron { Chevron() }
        }
        .foregroundStyle(Look.ink).padding(.vertical, 12).frame(minHeight: 54).contentShape(.rect)
    }
}
extension RowLabel where Lead == EmptyView {
    init(_ title: String, detail: String? = nil, trailing: String? = nil, hasChevron: Bool = true, detailColor: Color = Look.soft) {
        self.title = title; self.detail = detail; self.trailing = trailing; self.hasChevron = hasChevron; self.detailColor = detailColor; self.lead = EmptyView()
    }
}

/// The small square picture in front of a line. The same everywhere, so that long pages are easy to scan.
struct RowIcon: View {
    @Environment(\.dynamicTypeSize) private var textSize
    let name: String
    var color = Look.link
    init(_ name: String, color: Color = Look.link) { self.name = name; self.color = color }
    var body: some View {
        // With very large letters the words need the room.
        if !textSize.isAccessibilitySize {
            Image(systemName: name).font(.system(size: 18, weight: .medium)).foregroundStyle(color).frame(width: 40, height: 40).background(Look.page, in: .rect(cornerRadius: 12)).accessibilityHidden(true)
        }
    }
}

/// A line that only tells something, with its small picture.
struct Tell: View {
    let icon: String
    let title: String
    var detail: String? = nil
    var trailing: String? = nil
    var color = Look.link
    var body: some View { VStack(spacing: 0) { RowLabel(title: title, detail: detail, trailing: trailing, hasChevron: false) { RowIcon(icon, color: color) }; Rule() }.accessibilityElement(children: .combine) }
}

/// A page with nothing on it yet, or where something didn't work: what it is, why, and what to do.
struct Blank: View {
    let icon: String
    let title: String
    let text: String
    var id = "blank"
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(systemName: icon).font(.system(size: 30, weight: .medium)).foregroundStyle(Look.link).frame(width: 76, height: 76).background(Look.tint, in: .rect(cornerRadius: Look.Corner.card)).accessibilityHidden(true)
            Text(title).type(22, 680).fixedSize(horizontal: false, vertical: true).padding(.top, 18).accessibilityIdentifier(id).accessibilityAddTraits(.isHeader)
            Para(text).foregroundStyle(Look.soft).padding(.top, 6)
        }
        .padding(.top, 10)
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

/// "Still working   Your normal brakes"
struct Fact: View {
    let label: String
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) { Text(label).type(15).foregroundStyle(Look.soft); Text(text).type(17) }
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 11)
            Rule()
        }
        .accessibilityElement(children: .combine)
    }
}
/// One line of plain text in a card.
struct Line: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { VStack(spacing: 0) { Text(text).type(17).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12); Rule() } }
}

struct Steps: View {
    let steps: [String]
    var isStop = false
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                if i > 0 { Rule() }
                HStack(spacing: 14) {
                    Text("\(i + 1)").type(isStop ? 17 : 15, 600).foregroundStyle(isStop ? Look.stop : Look.onTint).padding(4)
                        .frame(minWidth: isStop ? 34 : 28, minHeight: isStop ? 34 : 28).background(isStop ? Look.stopTint : Look.tint, in: .circle)
                    Text(s).type(isStop ? 20 : 17, isStop ? 600 : 400).frame(maxWidth: .infinity, alignment: .leading)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, isStop ? 13 : 11)
                .accessibilityElement(children: .combine).accessibilityLabel("Step \(i + 1). \(s)")
            }
        }
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).type(20, 650).fixedSize(horizontal: false, vertical: true).padding(.top, 26).padding(.bottom, 10).accessibilityAddTraits(.isHeader) }
}

struct Para: View {
    let text: String
    var size: CGFloat = 17
    init(_ text: String, size: CGFloat = 17) { self.text = text; self.size = size }
    var body: some View { Text(text).type(size).lineSpacing(2).fixedSize(horizontal: false, vertical: true) }
}
/// Small gray words under something.
struct Hint: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).type(15).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading) }
}

/// Where a fact comes from. Tapping shows the page to look for.
struct SourceLine: View {
    @Environment(AppModel.self) private var app
    let source: Source
    var body: some View {
        Button { app.open(.source(source)) } label: {
            HStack(spacing: 7) { Image(systemName: "book").font(.system(size: 15, weight: .medium)); Text(app.from(source)).type(15, 540).multilineTextAlignment(.leading) }
                .foregroundStyle(Look.green).frame(minHeight: 40).contentShape(.rect)
        }
        .buttonStyle(Quiet()).accessibilityIdentifier("source").accessibilityHint("Shows where to find this")
    }
}
/// Several sources, each named once.
struct SourceLines: View {
    @Environment(AppModel.self) private var app
    let sources: [Source]
    var body: some View {
        var seen: Set<String> = []
        let list = sources.filter { seen.insert(app.from($0)).inserted }
        VStack(alignment: .leading, spacing: 0) { ForEach(Array(list.enumerated()), id: \.offset) { SourceLine(source: $1) } }
    }
}

/// Said on every answer that isn't from the car's own manual.
struct GeneralNote: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        if app.garage.car == nil {
            Button { app.cover = .addCar } label: { (Text("General help for any car. ").foregroundStyle(Look.soft) + Text("Choose yours for its own answer").foregroundStyle(Look.link)).type(15).multilineTextAlignment(.leading).frame(minHeight: 44).contentShape(.rect) }
                .buttonStyle(Quiet()).accessibilityIdentifier("general-note")
        } else { Hint("General help. We don\u{2019}t have your car\u{2019}s manual, so check it there too.").accessibilityIdentifier("general-note") }
    }
}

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
            .type(17).foregroundStyle(Look.ink).tint(Look.blue)
            .keyboardType(keyboard).textInputAutocapitalization(caps).autocorrectionDisabled(id == "vin" || id == "edit-vin")
            .padding(.horizontal, 16).padding(.vertical, 14).frame(minHeight: 54)
            .background(Look.card, in: .rect(cornerRadius: Look.Corner.button))
            .accessibilityLabel(hint).accessibilityIdentifier(id)
    }
}
struct FieldLabel: View { let text: String; init(_ text: String) { self.text = text }; var body: some View { Text(text).type(15).foregroundStyle(Look.soft).padding(.top, 16).padding(.bottom, 7) } }

/// Two or more choices side by side.
struct Choice: View {
    let title: String
    let isOn: Bool
    let id: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).type(16, 600).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(isOn ? .white : Look.ink).padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 46)
                .background(isOn ? Look.blue : Look.card, in: .rect(cornerRadius: Look.Corner.tile))
        }
        .buttonStyle(Quiet()).accessibilityAddTraits(isOn ? .isSelected : []).accessibilityIdentifier(id)
    }
}

/// The app's icons, all from the iPhone's own set and in one weight.
struct Glyph: View {
    enum Kind {
        case camera, mic, close, photo, plus, check, speaker, stop, pin, phone, flash, words, wheel, warning, search, note, page, message, sound, question, gear, car, save, saved
        var name: String {
            switch self {
            case .camera: "camera"; case .mic: "mic"; case .close: "xmark"; case .photo: "photo"; case .plus: "plus"; case .check: "checkmark"
            case .speaker: "speaker.wave.2"; case .stop: "stop.fill"; case .pin: "location"; case .phone: "phone"; case .flash: "bolt"
            case .words: "text.bubble"; case .wheel: "steeringwheel"; case .warning: "exclamationmark.octagon"; case .search: "magnifyingglass"
            case .note: "square.and.pencil"; case .page: "doc.text"; case .message: "text.alignleft"; case .sound: "ear"; case .question: "questionmark.circle"; case .gear: "gearshape"; case .car: "car"; case .save: "bookmark"; case .saved: "bookmark.fill"
            }
        }
    }
    let kind: Kind
    var size: CGFloat = 22
    var color: Color = Look.ink
    init(_ kind: Kind, size: CGFloat = 22, color: Color = Look.ink) { self.kind = kind; self.size = size; self.color = color }
    var body: some View { Image(systemName: kind.name).font(.system(size: size, weight: .medium)).foregroundStyle(color).frame(minWidth: size + 6).accessibilityHidden(true) }
}
