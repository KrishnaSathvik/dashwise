import DashwiseKit
import SwiftUI

/// Every color, size and corner in the app. White, navy, blue and a little green. Red and amber are only for warning lights and for "stop".
enum Look {
    static let page = Color(0xFFFFFF, dark: 0x081120), card = Color(0xF2F6FB, dark: 0x121F36)
    static let ink = Color(0x0A1A33, dark: 0xF5F8FD), soft = Color(0x566580, dark: 0x9FAEC6)
    static let line = Color(0xE1E8F1, dark: 0x22314C), edge = Color(0xB9C6D8, dark: 0x3B4F74)
    /// The main button, and words that can be tapped.
    static let blue = Color(0x0A5FF0, dark: 0x2670F5), link = Color(0x0A5FF0, dark: 0x6FA3FF)
    static let tint = Color(0xE8F0FE, dark: 0x172B50), onTint = Color(0x0A56DB, dark: 0x8DB8FF)
    static let green = Color(0x08764F, dark: 0x46D39A)
    static let stop = Color(0xC4231A, dark: 0xFF8B80), stopTint = Color(0xFDECEA, dark: 0x3A1A20), stopFill = Color(0xC4231A, dark: 0xB3221A)
    /// The piece of dashboard that lights sit on. Dark in both themes.
    static let dash = Color(0x0B1830, dark: 0x020711), dashEdge = Color(0x0B1830, dark: 0x22314C), ticks = Color(0x223455, dark: 0x1C2B47)
    static let panel = Color(hex: 0x101E38), off = Color(hex: 0x24344F), dashLine = Color(hex: 0x22314C), dim = Color(hex: 0xA9B8D0), white = Color(hex: 0xF4F7FB)
    static let onDash = Color(hex: 0x8DB8FF)
    static let zone = Color(hex: 0x9C3A33)
    static let side: CGFloat = 20
    enum Corner { static let panel: CGFloat = 28, card: CGFloat = 22, button: CGFloat = 18, tile: CGFloat = 14 }
}

extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: 1) }
    init(_ light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { UIColor(Color(hex: $0.userInterfaceStyle == .dark ? dark : light)) })
    }
}

extension LightColor {
    var color: Color {
        switch self {
        case .red: Color(hex: 0xFF4B3E)
        case .yellow: Color(hex: 0xFFB31A)
        case .green: Color(hex: 0x3EDB86)
        case .blue: Color(hex: 0x5B9BFF)
        case .white: Look.white
        }
    }
    var word: String { rawValue.capitalized }
}

/// The iPhone's own typeface. Sizes in use: 34, 20, 17, 15, 13. They follow the text size set on the phone.
enum Letters {
    static func weight(_ w: CGFloat) -> Font.Weight { w < 510 ? .regular : w < 590 ? .medium : w < 700 ? .semibold : .bold }
    /// For drawings, where the size must not change.
    static func fixed(_ size: CGFloat, _ weight: CGFloat = 560, _ width: CGFloat = 100) -> Font { .system(size: size, weight: Self.weight(weight)) }
}

private struct Lettering: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let weight: CGFloat
    init(size: CGFloat, weight: CGFloat) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: size > 26 ? .largeTitle : .body)
        self.weight = weight
    }
    func body(content: Content) -> some View { content.font(.system(size: size, weight: Letters.weight(weight))) }
}

extension View {
    func type(_ size: CGFloat, _ weight: CGFloat = 400) -> some View { modifier(Lettering(size: size, weight: weight)) }
    func headline(_ size: CGFloat = 34) -> some View { type(size, 720).fixedSize(horizontal: false, vertical: true) }
}
