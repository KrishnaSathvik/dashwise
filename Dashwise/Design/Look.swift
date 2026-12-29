import DashwiseKit
import SwiftUI

/// Colors belong to the lights. Everything else is black, white and gray.
enum Look {
    static let dash = Color(hex: 0x0B0B0D), panel = Color(hex: 0x141417), off = Color(hex: 0x2B2C31), dashLine = Color(hex: 0x33343A)
    static let page = Color(hex: 0xFFFFFF), ink = Color(hex: 0x0D0D0F), soft = Color(hex: 0x5A5C63), line = Color(hex: 0xD9DADD), edge = Color(hex: 0x8B8D95)
    static let white = Color(hex: 0xF4F5F7), dim = Color(hex: 0xB6B8C0)
    static let red = Color(hex: 0xFF3B2C), yellow = Color(hex: 0xFFB21A), green = Color(hex: 0x38DB72), blue = Color(hex: 0x4F8FFF)
    static let zone = Color(hex: 0x8E3029)
    static let side: CGFloat = 22
}

extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: 1) }
}

extension LightColor {
    var color: Color {
        switch self { case .red: Look.red; case .yellow: Look.yellow; case .green: Look.green; case .blue: Look.blue; case .white: Look.white }
    }
    var word: String { rawValue.capitalized }
}

/// Archivo, one variable font file. Weight 100 to 900, width 62 to 125.
enum Archivo {
    @MainActor private static var made: [String: UIFont] = [:]
    @MainActor static func ui(_ size: CGFloat, _ weight: CGFloat, _ width: CGFloat) -> UIFont {
        let key = "\(size)-\(weight)-\(width)"
        if let f = made[key] { return f }
        let axes: [Int: CGFloat] = [2_003_265_652: weight, 2_003_072_104: width] // wght, wdth
        let d = UIFontDescriptor(fontAttributes: [.name: "Archivo-SemiBold", UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): axes])
        let f = UIFont(descriptor: d, size: size)
        made[key] = f
        return f
    }
    @MainActor static func scaled(_ size: CGFloat, _ weight: CGFloat, _ width: CGFloat, _ type: DynamicTypeSize) -> Font {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(type))
        let style: UIFont.TextStyle = size > 26 ? .largeTitle : .body
        let factor = UIFontMetrics(forTextStyle: style).scaledValue(for: 100, compatibleWith: traits) / 100
        return Font(ui((size * factor * 4).rounded() / 4, weight, width) as CTFont)
    }
    /// For drawings, where the size must not change.
    @MainActor static func fixed(_ size: CGFloat, _ weight: CGFloat = 560, _ width: CGFloat = 100) -> Font { Font(ui(size, weight, width) as CTFont) }
}

private struct Lettering: ViewModifier {
    @Environment(\.dynamicTypeSize) private var type
    let size: CGFloat, weight: CGFloat, width: CGFloat
    func body(content: Content) -> some View { content.font(Archivo.scaled(size, weight, width, type)) }
}

extension View {
    func type(_ size: CGFloat, _ weight: CGFloat = 480, width: CGFloat = 100) -> some View { modifier(Lettering(size: size, weight: weight, width: width)) }
    func headline(_ size: CGFloat = 31) -> some View { type(size, 720, width: 96).tracking(-size * 0.024).fixedSize(horizontal: false, vertical: true) }
}
