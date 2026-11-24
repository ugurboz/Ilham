import Foundation
import PrayerTimesKit

/// Bir ilçe seçim isteğinin sonucu.
enum DistrictSelectionOutcome: Equatable, Sendable {
    /// Yeni ilçe seçildi ve ekrana uygulandı.
    case applied
    /// Vakitler indirilemedi; önceki ilçe korunuyor.
    case failed
    /// Bu istek bitmeden daha yeni bir ilçe istendi; sonucu uygulanmadı.
    case superseded
}

extension AppModel {
    /// Yeni ilçenin tablosunu indirip doğrular; başarılıysa seçimi değiştirir ve bildirimleri yeniden kurar.
    /// Çevrimdışıyken önceki ilçe ve vakitleri korunur. Art arda seçimlerde en son istenen kazanır.
    @discardableResult
    public func selectDistrict(_ district: DistrictCatalog.District, origin: DistrictSelection.Origin = .manual) async -> Bool {
        await requestDistrict(district, origin: origin) == .applied
    }

    /// Seçimleri sıraya sokar: her istek bir öncekinin bitmesini bekler, ama yalnızca en yeni istek uygulanır.
    func requestDistrict(_ district: DistrictCatalog.District, origin: DistrictSelection.Origin) async -> DistrictSelectionOutcome {
        selectionGeneration += 1
        let generation = selectionGeneration
        let previous = selectionTask
        let task = Task {
            _ = await previous?.value
            return await performDistrictSelection(district, origin: origin, generation: generation)
        }
        selectionTask = task
        let outcome = await task.value
        if selectionTask == task { selectionTask = nil }
        return outcome
    }

    private func performDistrictSelection(
        _ district: DistrictCatalog.District,
        origin: DistrictSelection.Origin,
        generation: Int
    ) async -> DistrictSelectionOutcome {
        // Sırası gelmeden yenisi istendiyse ağa hiç çıkma.
        guard generation == selectionGeneration else { return .superseded }
        beginNetworkActivity()
        defer { endNetworkActivity() }
        do {
            try await repository.switchDistrict(to: DistrictSelection(districtId: district.id, origin: origin))
        } catch {
            guard generation == selectionGeneration else { return .superseded }
            refreshErrorMessage = error is URLError
                ? "İlçe değiştirmek için internet bağlantısı gerekli. Önceki ilçe korunuyor."
                : "\(district.displayName) için vakitler alınamadı. Önceki ilçe korunuyor."
            // Diskteki seçim beklenmedik biçimde değişmiş olabilir; ekran onunla uyumlu kalsın.
            reloadLocalState()
            await rescheduleNotifications()
            return .failed
        }
        // Disk artık bu ilçede; adı gösterebilmek için hatırla (yenisi gelirse o da üzerine yazar).
        lastSelectedDistrict = district
        guard generation == selectionGeneration else { return .superseded }
        refreshErrorMessage = nil
        isDistrictUnpublished = false
        reloadLocalState()
        await rescheduleNotifications()
        return .applied
    }
}
