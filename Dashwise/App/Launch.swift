import Foundation

/// Switches for taking pictures and for tests. None of them exist in the app people get.
enum Launch {
    #if DEBUG
    private static let d = UserDefaults.standard
    static let resets = d.bool(forKey: "dwReset")
    static let isExample = d.bool(forKey: "dwExample")
    static let isOffline = d.bool(forKey: "dwOffline")
    static let isDenied = d.bool(forKey: "dwDenied")
    /// Lights stand still, so that pictures come out the same.
    static let isStill = d.bool(forKey: "dwStill")
    /// Starts at the bottom of a long page.
    static let isDown = d.bool(forKey: "dwDown")
    static let open = d.string(forKey: "dwOpen")
    static let picture = d.string(forKey: "dwPicture")
    static let reader = d.string(forKey: "dwReader")
    static let car = d.string(forKey: "dwCar")
    #else
    static let resets = false, isExample = false, isOffline = false, isDenied = false, isStill = false, isDown = false
    static let open: String? = nil, picture: String? = nil, reader: String? = nil, car: String? = nil
    #endif
}
