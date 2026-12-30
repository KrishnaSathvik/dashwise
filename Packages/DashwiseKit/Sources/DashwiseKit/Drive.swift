import Foundation

/// "Can I keep driving?", answered only from what the checked advice already says. Nil where the question doesn't help.
/// Lights get theirs from their urgency and steps. For each sound, smell and message it is written down with the facts
/// (scripts/content/drives.py), because their manuals often don't say. Then the answer says exactly that.
public enum Drive: String, Codable, Sendable, CaseIterable {
    case forNow = "Yes, for now"
    case yes = "Yes"
    case slowly = "Yes, but slowly"
    case steering = "Yes, if you steer yourself"
    case running = "Yes, if the engine is running"
    case buckled = "Yes, once everyone is buckled up"
    case toShop = "Only to get it checked"
    case airedOut = "Only with all windows open"
    case fluidLow = "Not if the level is below MIN"
    case oilLow = "Not if the oil is below L"
    case tooHot = "Not if it reaches the red zone at H"
    case flatTire = "Not on a flat tire"
    case wornTires = "Not on worn out tires"
    case brakeLight = "Not if a brake light is on"
    case brakeStuck = "Not until the brake lets go"
    case unsaid = "The manual doesn\u{2019}t say. If in doubt, don\u{2019}t"
    case stopFirst = "Stop somewhere safe first"
    case stepsFirst = "Do the steps below first"
    case no = "No. Pull over and stop"

    /// The driver may go on without doing something first.
    public var goesOn: Bool { [.forNow, .yes, .slowly, .steering, .running, .buckled].contains(self) }

    public static func advice(_ urgency: Urgency, steps: [String]) -> Drive? {
        let all = steps.joined(separator: " / ").lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        func has(_ words: String...) -> Bool { words.contains { all.contains($0) } }
        switch urgency {
        case .stop: return .no
        case .info, .unsure: return nil
        case .soon, .care:
            if has("before driving") { return .stepsFirst }
            if has("pull over", "stop somewhere", "stop when it is safe", "park somewhere", "don't drive") { return .stopFirst }
            if urgency == .soon { return has("right away", "immediately") ? .toShop : .forNow }
            if has("buckle", "seat belt") { return .buckled }
            // Things to do this second, or while the car is parked anyway.
            if has(" now", "park,", "hold the brake", "right away", "look", "steer", "brake pedal", "press the brake", "switch the car", "key", "plug", "read the message", "off the gas", "parking brake switch", "in front", "slow down") { return nil }
            return .yes
        }
    }
}
