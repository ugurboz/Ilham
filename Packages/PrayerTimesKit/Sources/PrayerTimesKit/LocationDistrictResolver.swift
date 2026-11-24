import CoreLocation
import Dispatch
import Foundation

public enum LocationResolveError: Error, Equatable {
    case permissionDenied
    case locationUnavailable
    case placeNotFound
}

/// Tek seferlik konum/izin isteğini iptal edilebilir kılar ve continuation'ın en fazla bir kez tamamlanmasını sağlar.
@MainActor
final class OneShotLocationGate<Value: Sendable> {
    private struct Pending {
        let id: UUID
        var continuation: CheckedContinuation<Value, any Error>?
        var isFinished = false
    }

    private var pending: Pending?

    var hasPending: Bool {
        pending.map { !$0.isFinished } ?? false
    }

    func perform(
        start: @escaping @MainActor () -> Void,
        onCancel: @escaping @MainActor () -> Void
    ) async throws -> Value {
        if Task.isCancelled {
            onCancel()
            throw CancellationError()
        }
        finish(.failure(CancellationError()))
        let requestID = UUID()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if Task.isCancelled {
                    onCancel()
                    continuation.resume(throwing: CancellationError())
                    return
                }
                pending = Pending(id: requestID, continuation: continuation)
                start()
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.cancel(id: requestID, onCancel: onCancel)
            }
        }
    }

    func finish(_ result: Result<Value, any Error>) {
        guard var current = pending, !current.isFinished else { return }
        current.isFinished = true
        let continuation = current.continuation
        pending = nil
        continuation?.resume(with: result)
    }

    private func cancel(id: UUID, onCancel: @MainActor () -> Void) {
        guard let current = pending, current.id == id, !current.isFinished else { return }
        onCancel()
        finish(.failure(CancellationError()))
    }
}

/// Tek seferlik konum alır, ters coğrafi kodlamayla adlarını çıkarır ve katalogdaki Diyanet ilçesine eşler.
///
/// Konum yalnızca ilçe bulmak için kullanılır (her istekte tek ölçüm, sürekli takip yok); saklanmaz, sunucuya gönderilmez
/// (ters kodlama Apple'ın CLGeocoder servisiyle yapılır).
@MainActor
public final class LocationDistrictResolver: NSObject {
    private let manager: CLLocationManager
    private let gate = OneShotLocationGate<CLLocation>()

    override public init() {
        // Delegate geri çağrıları `MainActor.assumeIsolated` kullanır; yönetici ana kuyrukta oluşturulmalıdır.
        dispatchPrecondition(condition: .onQueue(.main))
        manager = CLLocationManager()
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
        return try await gate.perform(
            start: { [weak self] in
                guard let self else { return }
                if self.manager.authorizationStatus == .notDetermined {
                    self.manager.requestWhenInUseAuthorization() // sonuç delegate'e gelir
                } else {
                    self.manager.requestLocation()
                }
            },
            onCancel: { [weak self] in
                self?.manager.stopUpdatingLocation()
            }
        )
    }

    private func finish(_ result: Result<CLLocation, any Error>) {
        gate.finish(result)
    }
}

extension LocationDistrictResolver: CLLocationManagerDelegate {
    // CLLocationManager delegate'i, yöneticinin oluşturulduğu (ana) thread'de çağırır.
    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated {
            guard gate.hasPending else { return }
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
