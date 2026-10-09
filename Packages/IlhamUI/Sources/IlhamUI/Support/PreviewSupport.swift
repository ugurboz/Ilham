import ContentKit
import CoreKit
import Foundation
import PrayerTimesKit

/// Önizlemeler için geçici klasörde, çevrimdışı, İstanbul seed'li model.
@MainActor
enum PreviewSupport {
    static func makeModel(onboardingCompleted: Bool = true, contentItems: [ContentItem] = sampleContent) -> AppModel {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("IlhamPreview-\(UUID().uuidString)")
        let store = AppGroupStore(directory: directory)
        if onboardingCompleted {
            try? store.save(OnboardingState(completed: true), to: OnboardingState.fileName)
        }
        return AppModel(
            repository: PrayerDataRepository(store: store, client: OfflineHTTPClient()),
            notificationScheduling: PreviewNotifications(),
            contentItems: contentItems
        )
    }

    static let sampleContent = [
        ContentItem(
            id: "preview-verse",
            kind: .verse,
            arabic: "لَا يُكَلِّفُ اللّٰهُ نَفْسًا اِلَّا وُسْعَهَا",
            turkish: "Allah hiçbir kimseye gücünün yetmediği bir şeyi yüklemez.",
            reference: "Bakara 2:286",
            attribution: "Önizleme metni"
        ),
        ContentItem(
            id: "preview-hadith",
            kind: .hadith,
            arabic: nil,
            turkish: "Ameller niyetlere göredir.",
            reference: "Buhârî, Bed'ü'l-vahy 1",
            attribution: "Önizleme metni"
        )
    ]
}

/// Her isteği "internet yok" ile reddeden istemci.
struct OfflineHTTPClient: HTTPClient {
    func get(_ url: URL) async throws -> Data {
        throw URLError(.notConnectedToInternet)
    }
}

/// Hiçbir şey kurmayan bildirim katmanı.
struct PreviewNotifications: NotificationScheduling {
    func authorizationStatus() async -> NotificationAuthorization { .authorized }
    func requestAuthorization() async throws -> Bool { true }
    func replaceAll(with planned: [PlannedNotification]) async throws {}
    func removeAll() async {}
}
