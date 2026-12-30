import Foundation

/// "Can I keep driving?" for a light, answered only from what the checked advice already says. Nil where the question doesn't help.
/// Sounds, smells and messages only get it where their own steps say to stop first: they say too little about driving on.
public enum Drive: String, Sendable, CaseIterable {
    case forNow = "Yes, for now"
    case yes = "Yes"
    case buckled = "Yes, once everyone is buckled up"
    case stopFirst = "Stop somewhere safe first"
    case stepsFirst = "Do the steps below first"
    case no = "No. Pull over and stop"

    public static func advice(_ urgency: Urgency, steps: [String]) -> Drive? {
        let all = steps.joined(separator: " / ").lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        func has(_ words: String...) -> Bool { words.contains { all.contains($0) } }
        switch urgency {
        case .stop: return .no
        case .info, .unsure: return nil
        case .soon, .care:
            if has("before driving") { return .stepsFirst }
            if has("pull over", "stop somewhere", "stop when it is safe", "park somewhere", "don't drive") { return .stopFirst }
            if urgency == .soon { return has("right away", "immediately") ? nil : .forNow }
            if has("buckle", "seat belt") { return .buckled }
            // Things to do this second, or while the car is parked anyway.
            if has(" now", "park,", "hold the brake", "right away", "look", "steer", "brake pedal", "press the brake", "switch the car", "key", "plug", "read the message", "off the gas", "parking brake switch", "in front", "slow down") { return nil }
            return .yes
        }
    }
    /// Only what the steps say outright.
    public static func stated(_ urgency: Urgency, steps: [String]) -> Drive? {
        let all = steps.joined(separator: " / ").lowercased()
        guard urgency == .soon || urgency == .care else { return nil }
        if all.contains("before driving") { return .stepsFirst }
        return ["pull over", "stop somewhere", "stop safely", "stop when it is safe", "park somewhere", "stop and release"].contains { all.contains($0) } ? .stopFirst : nil
    }
}
