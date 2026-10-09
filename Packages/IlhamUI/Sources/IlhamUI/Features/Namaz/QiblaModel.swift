import CoreLocation
import Observation
import PrayerTimesKit

/// Kıble pusulası için konum ve cihaz yönü. Konum yalnızca yönü hesaplamak için kullanılır; saklanmaz, gönderilmez.
@MainActor
@Observable
final class QiblaModel: NSObject {
    enum Status: Equatable {
        case idle, locating, ready, denied, failed
    }

    private(set) var status: Status = .idle
    /// Kıble yönü, kuzeyden saat yönünde derece.
    private(set) var bearing: Double?
    private(set) var distanceKilometers: Double?
    /// Cihazın baktığı yön (gerçek kuzeye göre; yoksa manyetik), derece.
    private(set) var heading: Double?
    /// Pusula doğruluğu (derece); negatifse geçersiz.
    private(set) var headingAccuracy: Double = -1
    let hasCompass = CLLocationManager.headingAvailable()

    @ObservationIgnored private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.headingFilter = 1
    }

    func start() {
        switch manager.authorizationStatus {
        case .notDetermined:
            status = .locating
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            status = .denied
        default:
            if bearing == nil { status = .locating }
            manager.requestLocation()
            if hasCompass { manager.startUpdatingHeading() }
        }
    }

    func stop() {
        manager.stopUpdatingHeading()
    }

    /// Kıbleye dönmek için gereken açı (-180...180, pozitif: sağa). Pusula yoksa `nil`.
    var turn: Double? {
        guard let bearing, let heading else { return nil }
        return Qibla.turn(from: heading, to: bearing)
    }

    var needsCalibration: Bool { hasCompass && heading != nil && (headingAccuracy < 0 || headingAccuracy > 25) }
}

extension QiblaModel: CLLocationManagerDelegate {
    // CLLocationManager delegate'i, yöneticinin oluşturulduğu (ana) thread'de çağırır.
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated {
            guard status != .idle else { return }
            start()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated {
            guard let location = locations.last else { return }
            let coordinate = location.coordinate
            bearing = Qibla.bearing(latitude: coordinate.latitude, longitude: coordinate.longitude)
            distanceKilometers = Qibla.distanceKilometers(latitude: coordinate.latitude, longitude: coordinate.longitude)
            status = .ready
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        let accuracy = newHeading.headingAccuracy
        MainActor.assumeIsolated {
            heading = value
            headingAccuracy = accuracy
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        MainActor.assumeIsolated {
            if bearing == nil { status = .failed }
        }
    }
}
