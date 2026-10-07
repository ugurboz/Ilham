import Foundation
import PrayerTimesKit

/// "Konumumu kullan" akışının durumu.
public enum LocationRequestState: Equatable, Sendable {
    case idle
    case inProgress
    case succeeded(districtName: String)
    case failed(LocationFailure)

    public var isInProgress: Bool { self == .inProgress }
}

public enum LocationFailure: Equatable, Sendable {
    case permissionDenied
    case catalogUnavailable
    case notFound
    case locationUnavailable
    /// İlçe bulundu ama vakitleri indirilemedi (ör. çevrimdışı); önceki ilçe korunuyor.
    case downloadFailed

    public var message: String {
        switch self {
        case .permissionDenied:
            "Konum izni verilmedi. İstanbul vakitleri gösteriliyor; ilçenizi Ayarlar'dan seçebilirsiniz."
        case .catalogUnavailable:
            "İlçe listesi indirilemedi. İnternete bağlanınca tekrar deneyin; şimdilik İstanbul vakitleri gösteriliyor."
        case .notFound:
            "Konumunuza uygun ilçe bulunamadı. İlçenizi listeden seçebilirsiniz."
        case .locationUnavailable:
            "Konum alınamadı. Tekrar deneyin veya ilçenizi listeden seçin."
        case .downloadFailed:
            "İlçe bulundu ama vakitleri indirilemedi. İnternet bağlantınızı kontrol edip tekrar deneyin; önceki ilçe korunuyor."
        }
    }
}

extension AppModel {
    /// Konumdan ilçeyi bulur, `.location` olarak seçer ve vakitleri yeniler.
    /// Başarısızlıkta seçim değişmez (ilk açılışta İstanbul kalır) ve `false` döner; tanıtım ekranı açık kalır.
    @discardableResult
    public func useCurrentLocation() async -> Bool {
        guard !locationState.isInProgress else { return false }
        locationState = .inProgress

        let catalog: DistrictCatalog
        do {
            catalog = try await repository.catalog()
        } catch {
            locationState = .failed(.catalogUnavailable)
            return false
        }

        let district: DistrictCatalog.District
        do {
            district = try await locationResolver.resolve(in: catalog)
        } catch let error as LocationResolveError {
            locationState = .failed(Self.failure(for: error))
            return false
        } catch {
            locationState = .failed(.locationUnavailable)
            return false
        }

        switch await requestDistrict(district, origin: .location) {
        case .applied:
            locationState = .succeeded(districtName: district.displayName)
            return true
        case .failed:
            locationState = .failed(.downloadFailed)
            return false
        case .superseded:
            // Bu sırada kullanıcı listeden başka bir ilçe seçti; o geçerli.
            locationState = .idle
            return false
        }
    }

    nonisolated static func failure(for error: LocationResolveError) -> LocationFailure {
        switch error {
        case .permissionDenied: .permissionDenied
        case .locationUnavailable: .locationUnavailable
        case .placeNotFound: .notFound
        }
    }
}
