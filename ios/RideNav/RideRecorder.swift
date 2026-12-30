import CoreLocation
import Foundation

/// Records GPS fixes while a ride runs, including with the screen locked.
/// Fixes wait in `pending` (and in a file, in case the app is closed) until the web app takes them.
final class RideRecorder: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var pending: [[String: Any]] = []
    private var wanted = false
    private var servicesOn = true
    private let file: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("points.json")
    }()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
        manager.activityType = .otherNavigation
        manager.pausesLocationUpdatesAutomatically = false
        if let data = try? Data(contentsOf: file),
           let saved = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            pending = saved
        }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let on = CLLocationManager.locationServicesEnabled()
            DispatchQueue.main.async { self?.servicesOn = on }
        }
    }

    /// "ok", "off" (location turned off on the phone) or "denied" (not allowed for RideNav).
    var state: String {
        switch manager.authorizationStatus {
        case .denied, .restricted: return "denied"
        default: return servicesOn ? "ok" : "off"
        }
    }

    func start(fresh: Bool) {
        if fresh { pending = []; persist() }
        wanted = true
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways: begin()
        default: break
        }
    }

    func stop() {
        wanted = false
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        persist()
    }

    private func begin() {
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
    }

    /// Hands over every waiting fix. Call `putBack` if the web app could not take them.
    func take() -> [[String: Any]] {
        let out = pending
        pending = []
        if !out.isEmpty { persist() }
        return out
    }

    func putBack(_ points: [[String: Any]]) {
        pending = points + pending
        persist()
    }

    private func persist() {
        if let data = try? JSONSerialization.data(withJSONObject: pending) {
            try? data.write(to: file, options: .atomic)
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if wanted && (status == .authorizedWhenInUse || status == .authorizedAlways) { begin() }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let on = CLLocationManager.locationServicesEnabled()
            DispatchQueue.main.async { self?.servicesOn = on }
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        for l in locations where l.horizontalAccuracy >= 0 {
            var p: [String: Any] = [
                "la": l.coordinate.latitude,
                "lo": l.coordinate.longitude,
                "t": Int64(l.timestamp.timeIntervalSince1970 * 1000),
                "acc": l.horizontalAccuracy,
            ]
            if l.verticalAccuracy >= 0 { p["e"] = l.altitude }
            if l.speed >= 0 { p["v"] = l.speed }
            pending.append(p)
        }
        if pending.count % 10 == 0 { persist() }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Temporary GPS errors are expected (tunnels, indoors). The web app shows "Searching for GPS".
    }
}
