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
            "Konum izni verilmedi. İlçenizi listeden seçebilir ya da iPhone Ayarları'ndan konum iznini açabilirsiniz."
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

    /// İlçe konumdan seçildiyse ("konuma bağlı"), uygulama her öne geldiğinde konum sessizce yeniden okunur;
    /// kullanıcı başka bir ilçeye/şehre geçtiyse seçim değişir. İzin penceresi açılmaz, hata gösterilmez;
    /// konum veya internet yoksa mevcut ilçe kalır. Listeden elle seçim takibi bitirir (origin `.manual`).
    func followLocationIfNeeded() async {
        guard selection.origin == .location, locationResolver.isAuthorized, !locationState.isInProgress,
              !isFollowingLocation else { return }
        if let last = lastLocationCheck, now().timeIntervalSince(last) < Self.locationCheckInterval { return }
        isFollowingLocation = true
        defer { isFollowingLocation = false }
        lastLocationCheck = now()
        guard let catalog = try? await repository.catalog(),
              let district = try? await locationResolver.resolve(in: catalog),
              district.id != selection.districtId,
              selection.origin == .location // bu sırada elle seçim yapıldıysa dokunma
        else { return }
        _ = await requestDistrict(district, origin: .location)
    }

    /// Art arda öne gelişlerde konumu tekrar tekrar sormamak için.
    static let locationCheckInterval: TimeInterval = 5 * 60

    nonisolated static func failure(for error: LocationResolveError) -> LocationFailure {
        switch error {
        case .permissionDenied: .permissionDenied
        case .locationUnavailable: .locationUnavailable
        case .placeNotFound: .notFound
        }
    }
}
