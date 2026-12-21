import CoreLocation

/// Последнее место — для трат в поездке. Запрашивается, только если пользователь включил это сам.
final class LocationOnce: NSObject, CLLocationManagerDelegate {
    static let shared = LocationOnce()
    private let manager = CLLocationManager()
    private(set) var last: CLLocation?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    /// Свежая точка (не старше 15 минут).
    var recent: CLLocation? {
        guard let last, Date().timeIntervalSince(last.timestamp) < 900 else { return nil }
        return last
    }

    var authorized: Bool { [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus) }

    func start() {
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        if authorized { manager.requestLocation() }
    }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) { if authorized { m.requestLocation() } }
    func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) { last = locations.last }
    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {}
}
