import CoreLocation
import SwiftUI

/// Finds where the phone is, once, when the driver asks to send it.
@MainActor @Observable final class Place: NSObject, CLLocationManagerDelegate {
    enum Status: Equatable { case idle, looking, refused, failed, found(latitude: Double, longitude: Double, within: Int) }
    private(set) var status = Status.idle
    @ObservationIgnored private let manager = CLLocationManager()

    override init() { super.init(); manager.delegate = self; manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters }

    func find() {
        if Launch.isDenied { status = .refused; return }
        #if DEBUG
        if Launch.isStill { status = .found(latitude: 38.5767, longitude: -92.1735, within: 10); return }
        #endif
        status = .looking
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: status = .refused
        default: manager.requestLocation()
        }
    }
    static func link(_ latitude: Double, _ longitude: Double) -> URL {
        URL(string: "https://maps.apple.com/?ll=\(String(format: "%.5f,%.5f", latitude, longitude))&q=My%20car")!
    }

    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        let s = m.authorizationStatus
        Task { @MainActor in
            guard self.status == .looking else { return }
            if s == .authorizedWhenInUse || s == .authorizedAlways { self.manager.requestLocation() } else if s != .notDetermined { self.status = .refused }
        }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations all: [CLLocation]) {
        guard let l = all.last else { return }
        let (a, b, w) = (l.coordinate.latitude, l.coordinate.longitude, Int(max(l.horizontalAccuracy, 0)))
        Task { @MainActor in self.status = .found(latitude: a, longitude: b, within: w) }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError error: any Error) {
        Task { @MainActor in if self.status == .looking { self.status = .failed } }
    }
}
