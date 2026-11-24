import CoreLocation
import Foundation

public enum LocationResolveError: Error, Equatable {
    case permissionDenied
    case locationUnavailable
    case placeNotFound
}

/// Tek seferlik konum alır, ters coğrafi kodlamayla adlarını çıkarır ve katalogdaki Diyanet ilçesine eşler.
///
/// Konum yalnızca ilçe bulmak için kullanılır (her istekte tek ölçüm, sürekli takip yok); saklanmaz, sunucuya gönderilmez
/// (ters kodlama Apple'ın CLGeocoder servisiyle yapılır).
@MainActor
public final class LocationDistrictResolver: NSObject {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation, any Error>?

    override public init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    public var isDenied: Bool {
        [.denied, .restricted].contains(manager.authorizationStatus)
    }

    public var isAuthorized: Bool {
        #if os(macOS)
        manager.authorizationStatus == .authorizedAlways
        #else
        [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus)
        #endif
    }

    public func resolve(in catalog: DistrictCatalog) async throws -> DistrictCatalog.District {
        let location = try await requestLocation()
        let placemark = try await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "tr_TR")).first
        guard let placemark else { throw LocationResolveError.placeNotFound }
        let names = PlaceNames(
            isoCountryCode: placemark.isoCountryCode,
            administrativeArea: placemark.administrativeArea,
            subAdministrativeArea: placemark.subAdministrativeArea,
            locality: placemark.locality,
            subLocality: placemark.subLocality
        )
        guard let district = catalog.match(names) else { throw LocationResolveError.placeNotFound }
        return district
    }

    private func requestLocation() async throws -> CLLocation {
        if isDenied { throw LocationResolveError.permissionDenied }
        continuation?.resume(throwing: CancellationError())
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            if manager.authorizationStatus == .notDetermined {
                manager.requestWhenInUseAuthorization() // sonuç delegate'e gelir
            } else {
                manager.requestLocation()
            }
        }
    }

    private func finish(_ result: Result<CLLocation, any Error>) {
        continuation?.resume(with: result)
        continuation = nil
    }
}

extension LocationDistrictResolver: CLLocationManagerDelegate {
    // CLLocationManager delegate'i, yöneticinin oluşturulduğu (ana) thread'de çağırır.
    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated {
            guard continuation != nil else { return }
            switch self.manager.authorizationStatus {
            case .notDetermined:
                return
            case .denied, .restricted:
                finish(.failure(LocationResolveError.permissionDenied))
            default:
                self.manager.requestLocation()
            }
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated {
            if let location = locations.last {
                finish(.success(location))
            }
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        MainActor.assumeIsolated {
            finish(.failure(LocationResolveError.locationUnavailable))
        }
    }
}
