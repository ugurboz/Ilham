import ContentKit
import CoreKit
import Foundation
import Observation
import PrayerTimesKit

/// Uygulamanın tek durum kaynağı. Görünümler incedir; veri, bildirim ve konum kararları buradadır.
@MainActor
@Observable
public final class AppModel {
    /// Uygulama öne geldiğinde en az bu kadar süre geçtiyse yeniden ağdan yenilenir.
    static let activationRefreshInterval: TimeInterval = 30 * 60
    /// Bu günden az veri kaldıysa "internete bağlanın" uyarısı gösterilir.
    public static let staleDaysThreshold = 5

    public let repository: PrayerDataRepository
    public let zikirmatik: ZikirmatikModel

    @ObservationIgnored let notificationScheduling: any NotificationScheduling
    @ObservationIgnored let now: @Sendable () -> Date
    @ObservationIgnored private var locationResolverStorage: (any LocationResolving)?
    @ObservationIgnored private var refreshTask: Task<Bool, Never>?
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored var lastRefreshAttempt: Date?
    @ObservationIgnored var lastNotificationDecision: NotificationDecision?
    /// Henüz tablosu inmemiş ilçenin adını gösterebilmek için seçilen son ilçe.
    @ObservationIgnored private var lastSelectedDistrict: DistrictCatalog.District?

    public private(set) var displayState: PrayerDisplayState = .noData
    public private(set) var selection: DistrictSelection = .fallback
    public private(set) var districtName = "İstanbul"
    public private(set) var cityName: String?
    public private(set) var isRefreshing = false
    /// Son yenileme hatası (engelleyici değil; önbellekteki vakitler gösterilmeye devam eder).
    public private(set) var refreshErrorMessage: String?
    public internal(set) var notificationPreferences: NotificationPreferences
    public internal(set) var notificationAuthorization: NotificationAuthorization = .notDetermined
    public internal(set) var locationState: LocationRequestState = .idle
    public var isOnboardingPresented: Bool
    /// Günün içeriği için kayıtlar (ör. `ContentLibrary` yüklendiğinde app tarafından atanır).
    public var contentItems: [ContentItem]

    var store: AppGroupStore { repository.store }

    public convenience init(
        repository: PrayerDataRepository = PrayerDataRepository(),
        notifications: NotificationScheduler = NotificationScheduler()
    ) {
        self.init(repository: repository, notificationScheduling: notifications)
    }

    /// Bağımlılıkların tamamen enjekte edildiği kurucu (testler ve önizlemeler).
    public init(
        repository: PrayerDataRepository,
        notificationScheduling: any NotificationScheduling,
        locationResolver: (any LocationResolving)? = nil,
        contentItems: [ContentItem] = [],
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.repository = repository
        self.notificationScheduling = notificationScheduling
        self.locationResolverStorage = locationResolver
        self.contentItems = contentItems
        self.now = now
        let store = repository.store
        zikirmatik = ZikirmatikModel(store: store)
        notificationPreferences = store.load(NotificationPreferences.self, from: NotificationPreferences.fileName) ?? .default
        let onboarding = store.load(OnboardingState.self, from: OnboardingState.fileName)
        isOnboardingPresented = !(onboarding?.completed ?? false)
        reloadLocalState()
    }

    // MARK: - Yaşam döngüsü

    /// İlk açılış: seed'i kurar, yerel durumu okur, bildirimleri kurar ve ağdan yeniler. Tekrar çağrılırsa bir şey yapmaz.
    public func start() async {
        guard !hasStarted else { return }
        hasStarted = true
        _ = await repository.installSeedIfNeeded()
        reloadLocalState()
        notificationAuthorization = await notificationScheduling.authorizationStatus()
        await rescheduleNotifications()
        await refresh()
    }

    /// Uygulama öne geldiğinde: gün değişmiş, izin değişmiş olabilir; gerekiyorsa ağdan yenile.
    public func sceneBecameActive() async {
        guard hasStarted else { return } // ilk açılışı `start()` yönetir
        reloadLocalState()
        notificationAuthorization = await notificationScheduling.authorizationStatus()
        await rescheduleNotifications()
        if shouldRefreshOnActivation { await refresh() }
    }

    /// `BGAppRefreshTask` için: yenile + bildirimleri yeniden kur. Başarıyı döner.
    public func performBackgroundRefresh() async -> Bool {
        _ = await repository.installSeedIfNeeded()
        notificationAuthorization = await notificationScheduling.authorizationStatus()
        return await refresh()
    }

    var shouldRefreshOnActivation: Bool {
        if case .noData = displayState { return true }
        guard let last = lastRefreshAttempt else { return true }
        return now().timeIntervalSince(last) >= Self.activationRefreshInterval
    }

    // MARK: - Veri

    /// Ağdan yeniler. Aynı anda gelen çağrılar tek bir isteği paylaşır.
    @discardableResult
    public func refresh(force: Bool = false) async -> Bool {
        if let refreshTask { return await refreshTask.value }
        let task = Task { await performRefresh(force: force) }
        refreshTask = task
        let result = await task.value
        refreshTask = nil
        return result
    }

    private func performRefresh(force: Bool) async -> Bool {
        isRefreshing = true
        defer { isRefreshing = false }
        lastRefreshAttempt = now()
        let success: Bool
        do {
            _ = try await repository.refresh(force: force)
            refreshErrorMessage = nil
            success = true
        } catch {
            refreshErrorMessage = Self.message(for: error)
            success = false
        }
        reloadLocalState()
        await rescheduleNotifications()
        return success
    }

    /// Diskteki seçim ve tabloyu yeniden okur (widget/arka plan değiştirmiş olabilir).
    func reloadLocalState() {
        selection = repository.selection
        displayState = repository.displayState(at: now())
        if let timetable = repository.cachedTimetable, timetable.districtId == selection.districtId {
            apply(district: timetable.displayDistrict)
        } else if let district = lastSelectedDistrict, district.id == selection.districtId {
            apply(district: district)
        } else if selection.districtId == DistrictSelection.istanbulDistrictId {
            districtName = "İstanbul"
            cityName = nil
        } else {
            districtName = "Seçili ilçe"
            cityName = nil
        }
    }

    private func apply(district: DistrictCatalog.District) {
        districtName = district.displayName
        cityName = district.subtitle
    }

    /// Bugün için kalan gün sayısı az mı (veri yenilenemezse vakitler yakında bitecek)?
    public var isDataStale: Bool {
        if case let .ready(_, _, daysLeft) = displayState { return daysLeft < Self.staleDaysThreshold }
        return false
    }

    static func message(for error: any Error) -> String {
        if error is URLError {
            return "İnternet bağlantısı yok. Kayıtlı vakitler gösteriliyor."
        }
        if case PrayerDataError.badStatus = error {
            return "Sunucuya şu an ulaşılamıyor. Kayıtlı vakitler gösteriliyor."
        }
        return "Vakitler güncellenemedi. Kayıtlı vakitler gösteriliyor."
    }

    // MARK: - İlçe seçimi

    /// Yeni ilçenin tablosunu indirip doğrular; başarılıysa seçimi değiştirir ve bildirimleri yeniden kurar.
    /// Çevrimdışıyken önceki ilçe ve vakitleri korunur.
    @discardableResult
    public func selectDistrict(_ district: DistrictCatalog.District, origin: DistrictSelection.Origin = .manual) async -> Bool {
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            try await repository.switchDistrict(to: DistrictSelection(districtId: district.id, origin: origin))
        } catch {
            refreshErrorMessage = error is URLError
                ? "İlçe değiştirmek için internet bağlantısı gerekli. Önceki ilçe korunuyor."
                : "\(district.displayName) için vakitler alınamadı. Önceki ilçe korunuyor."
            return false
        }
        refreshErrorMessage = nil
        lastSelectedDistrict = district
        reloadLocalState()
        await rescheduleNotifications()
        return true
    }

    /// İlçe kataloğu (önbellekte yoksa indirir).
    public func loadCatalog() async throws -> DistrictCatalog {
        try await repository.catalog()
    }

    // MARK: - Tanıtım

    /// Tanıtımı kapatır, bayrağı kaydeder ve bildirim iznini ister.
    public func completeOnboarding() async {
        try? store.save(OnboardingState(completed: true), to: OnboardingState.fileName)
        isOnboardingPresented = false
        if notificationAuthorization == .notDetermined {
            await requestNotificationPermission()
        }
    }

    // MARK: - Konum

    var locationResolver: any LocationResolving {
        if let locationResolverStorage { return locationResolverStorage }
        let resolver = LocationDistrictResolver()
        locationResolverStorage = resolver
        return resolver
    }
}
