import Foundation

extension String {
    /// Lowercase letters and digits only, accents removed, words split by one space.
    public var plain: String {
        let folded = folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US")).lowercased()
        var out = "", gap = false
        for c in folded.unicodeScalars {
            if CharacterSet.alphanumerics.contains(c) { if gap, !out.isEmpty { out += " " }; out.unicodeScalars.append(c); gap = false }
            else if c != "'" && c != "\u{2019}" { gap = true }
        }
        return out
    }
}
