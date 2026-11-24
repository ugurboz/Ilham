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
    /// Bu günden az veri kaldıysa bağlantı geldiğinde hemen yenilenir (kullanıcıya uyarı gösterilmez).
    public static let staleDaysThreshold = 5

    public let repository: PrayerDataRepository
    public let zikirmatik: ZikirmatikModel
    public let favorites: FavoritesModel
    public let dailyGoal: DailyGoalModel
    public let collections: CollectionsModel
    public let kaza: KazaModel
    public let quran: QuranModel
    /// Panelden sabitlenmiş mesajlar (feed adresi yoksa hiç ağa çıkmaz).
    @ObservationIgnored let pinnedRepository: PinnedContentRepository
    public internal(set) var pinnedFeed: PinnedFeed = .empty
    /// "Bugün gizle" ile kapatılan mesajlar (kimlik#revizyon#gün; cihaza özel kolaylık).
    public internal(set) var hiddenPinnedKeys: Set<String> = []

    @ObservationIgnored let notificationScheduling: any NotificationScheduling
    @ObservationIgnored let now: @Sendable () -> Date
    @ObservationIgnored private var locationResolverStorage: (any LocationResolving)?
    @ObservationIgnored var lastLocationCheck: Date?
    @ObservationIgnored var isFollowingLocation = false
    @ObservationIgnored private var refreshTask: Task<Bool, Never>?
    /// Devam eden yenilemenin `force` ile başlatılıp başlatılmadığı.
    @ObservationIgnored private var refreshTaskIsForced = false
    /// Süren ağ işlemi (yenileme/ilçe değişimi) sayısı; `isRefreshing` bundan türetilir.
    @ObservationIgnored private var activeOperations = 0 {
        didSet { isRefreshing = activeOperations > 0 }
    }
    /// Bildirim kurulumlarını sıraya sokan zincirin son halkası.
    @ObservationIgnored var notificationTask: Task<Void, Never>?
    /// İlçe seçimlerini sıraya sokan zincirin son halkası.
    @ObservationIgnored var selectionTask: Task<DistrictSelectionOutcome, Never>?
    /// Her ilçe isteğinde artar; yalnızca en son istenen seçimin sonucu uygulanır.
    @ObservationIgnored var selectionGeneration = 0
    @ObservationIgnored private(set) var hasStarted = false
    @ObservationIgnored var lastRefreshAttempt: Date?
    @ObservationIgnored var lastNotificationDecision: NotificationDecision?
    /// Henüz tablosu inmemiş ilçenin adını gösterebilmek için seçilen son ilçe.
    @ObservationIgnored var lastSelectedDistrict: DistrictCatalog.District?
    /// Bağlantı izleyicisi (bkz. `AppModel+Connectivity`); yalnızca uygulama hedefinde başlatılır.
    @ObservationIgnored var connectivityMonitor: ConnectivityMonitor?

    public private(set) var displayState: PrayerDisplayState = .noData
    public private(set) var selection: DistrictSelection = .fallback
    public private(set) var districtName = "İstanbul"
    public private(set) var cityName: String?
    public private(set) var isRefreshing = false
    /// Son yenileme hatası. Ana ekranda gösterilmez (çevrimdışıyken kayıtlı vakitlerle sessizce devam edilir);
    /// bağlantı gelince yeniden denemek ve ilçe değişimi gibi kullanıcının başlattığı işlemler için tutulur.
    public internal(set) var refreshErrorMessage: String?
    public internal(set) var notificationPreferences: NotificationPreferences
    public internal(set) var notificationAuthorization: NotificationAuthorization = .notDetermined
    public internal(set) var locationState: LocationRequestState = .idle
    public var isOnboardingPresented: Bool
    /// Günün içeriği için kayıtlar (ör. `ContentLibrary` yüklendiğinde app tarafından atanır).
    public var contentItems: [ContentItem] {
        didSet { contentCache = nil }
    }
    /// `contentItems`'tan türeyen ağır değerler (arama dizini, bildirim metinleri); ilk kullanımda bir kez kurulur.
    @ObservationIgnored var contentCache: ContentDerivedCache?
    /// Veri hattının yayınladığı dini günler; her çizimde diskten okunmasın diye yerel durum yenilenirken tutulur.
    public internal(set) var religiousDays: [ReligiousDayOccurrence]?
    /// "Bugün" kartlarında ve widget'ta gösterilecek içeriğin kaynağı (bkz. `AppModel+Content`).
    public internal(set) var contentDisplayPreference: ContentDisplayPreference
    /// Görünüm tercihi (Sistem / Açık / Koyu).
    public internal(set) var theme: AppTheme
    /// Koyu görünümün rengi (Lacivert / Antrasit).
    public internal(set) var darkPalette: DarkPalette
    /// Uygulama simgesi tercihi.
    public internal(set) var appIcon: AppIconChoice
    /// Simgeyi gerçekten değiştiren katman (uygulamada `UIApplication`; testlerde sahte).
    @ObservationIgnored var iconSetter: any AppIconSetting = SystemAppIconSetter()
    /// Apple Watch eşitlemesi; saat desteklenmiyorsa ya da testlerde `nil`.
    @ObservationIgnored var watchSync: WatchSync?
    /// Seçili ilçenin tablosu artık yayında değil (B-05): Bugün'de "İlçe seç" uyarısı; kayıtlı vakitler bitene kadar
    /// gösterilmeye devam eder.
    public internal(set) var isDistrictUnpublished = false
    /// Bir kayıt (işaret, favori, ayar…) diske yazılamadı; Bugün ekranında oturumda bir kez sakin uyarı gösterilir.
    public internal(set) var showsStorageWarning = false
    @ObservationIgnored var storageWarningDismissed = false
    @ObservationIgnored private var storageFailureObserver: (any NSObjectProtocol)?

    var store: AppGroupStore { repository.store }

    public convenience init(
        repository: PrayerDataRepository = PrayerDataRepository(),
        notifications: NotificationScheduler = NotificationScheduler()
    ) {
        self.init(repository: repository, notificationScheduling: notifications)
        attachWatchSync(WatchSync.system())
    }

    /// Saat eşitlemesini bağlar: oturum hazır olunca (eşleşme, kurulum) güncel durum hemen gönderilir.
    func attachWatchSync(_ sync: WatchSync?) {
        watchSync = sync
        sync?.onReady { [unowned self] in (displayState, now()) }
    }

    /// Bağımlılıkların tamamen enjekte edildiği kurucu (testler ve önizlemeler).
    public init(
        repository: PrayerDataRepository,
        notificationScheduling: any NotificationScheduling,
        locationResolver: (any LocationResolving)? = nil,
        contentItems: [ContentItem] = [],
        pinnedRepository: PinnedContentRepository? = nil,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.repository = repository
        self.pinnedRepository = pinnedRepository ?? PinnedContentRepository(store: repository.store)
        self.notificationScheduling = notificationScheduling
        self.locationResolverStorage = locationResolver
        self.contentItems = contentItems
        self.now = now
        let store = repository.store
        zikirmatik = ZikirmatikModel(store: store)
        favorites = FavoritesModel(store: store, now: now)
        dailyGoal = DailyGoalModel(store: store, now: now)
        collections = CollectionsModel(store: store)
        kaza = KazaModel(store: store, now: now)
        quran = QuranModel(store: store, now: now)
        notificationPreferences = NotificationPreferences.load(from: store)
        contentDisplayPreference = store.load(ContentDisplayPreference.self, from: ContentDisplayPreference.fileName) ?? .default
        let appearance = store.load(AppearanceState.self, from: AppearanceState.fileName)
        theme = appearance?.theme ?? .system
        let palette = appearance?.darkPalette ?? .navy
        darkPalette = palette
        DarkPalette.current = palette
        appIcon = appearance?.icon ?? .standard
        let onboarding = store.load(OnboardingState.self, from: OnboardingState.fileName)
        isOnboardingPresented = !(onboarding?.completed ?? false)
        reloadLocalState()
        // Hedef tamamlanınca bugünkü akşam hatırlatması kaldırılsın.
        dailyGoal.onChange = { [weak self] in Task { await self?.rescheduleNotifications() } }
        dailyGoal.dayCalendar = { [weak self] in self?.dayCalendar ?? .turkey }
        kaza.dayCalendar = { [weak self] in self?.dayCalendar ?? .turkey }
        kaza.onSetUp = { [weak self] in Task { await self?.rescheduleNotifications() } }
        storageFailureObserver = NotificationCenter.default.addObserver(
            forName: AppGroupStore.saveFailedNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.noteStorageFailure() }
        }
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
        await refreshPinned()
        await followLocationIfNeeded()
    }

    /// Uygulama öne geldiğinde: gün değişmiş, izin değişmiş olabilir; gerekiyorsa ağdan yenile.
    public func sceneBecameActive() async {
        guard hasStarted else { return } // ilk açılışı `start()` yönetir
        reloadLocalState()
        notificationAuthorization = await notificationScheduling.authorizationStatus()
        await rescheduleNotifications()
        if shouldRefreshOnActivation { await refresh() }
        await refreshPinned()
        await followLocationIfNeeded()
    }

    /// `BGAppRefreshTask` için: yenile + bildirimleri yeniden kur. Başarıyı döner.
    public func performBackgroundRefresh() async -> Bool {
        _ = await repository.installSeedIfNeeded()
        notificationAuthorization = await notificationScheduling.authorizationStatus()
        // Önce kayıtlı vakitlerle kuyruk ileri kaydırılır: arka plan süresi ağ beklerken biterse bildirimler yine
        // kurulmuş olur (A-11). Yenileme veri değiştirirse kuyruk ikinci kez (yalnızca fark) kurulur.
        reloadLocalState()
        await rescheduleNotifications()
        let refreshed = await refresh()
        await refreshPinned()
        return refreshed
    }

    var shouldRefreshOnActivation: Bool {
        if case .noData = displayState { return true }
        guard let last = lastRefreshAttempt else { return true }
        return now().timeIntervalSince(last) >= Self.activationRefreshInterval
    }

    // MARK: - Veri

    /// Ağdan yeniler. Aynı anda gelen çağrılar tek bir isteği paylaşır; ancak `force` istenmiş ve
    /// süren yenileme zorlamalı değilse, o bittikten sonra zorlamalı bir yenileme daha yapılır.
    @discardableResult
    public func refresh(force: Bool = false) async -> Bool {
        if let inFlight = refreshTask {
            let inFlightIsForced = refreshTaskIsForced
            let result = await inFlight.value
            if refreshTask == inFlight { refreshTask = nil }
            guard force, !inFlightIsForced else { return result }
            return await refresh(force: true)
        }
        let task = Task { await performRefresh(force: force) }
        refreshTask = task
        refreshTaskIsForced = force
        let result = await task.value
        if refreshTask == task { refreshTask = nil }
        return result
    }

    /// Ağ işlemi sürerken `isRefreshing` açık kalır (iç içe/çakışan işlemler sayılır).
    func beginNetworkActivity() { activeOperations += 1 }
    func endNetworkActivity() { activeOperations -= 1 }

    private func performRefresh(force: Bool) async -> Bool {
        beginNetworkActivity()
        defer { endNetworkActivity() }
        lastRefreshAttempt = now()
        let success: Bool
        do {
            _ = try await repository.refresh(force: force)
            refreshErrorMessage = nil
            isDistrictUnpublished = false
            success = true
        } catch {
            refreshErrorMessage = Self.message(for: error)
            if case PrayerDataError.districtNotPublished = error { isDistrictUnpublished = true }
            success = false
        }
        reloadLocalState()
        await rescheduleNotifications()
        return success
    }

    /// Diskteki seçim ve tabloyu yeniden okur (widget/arka plan değiştirmiş olabilir).
    /// Önbellekteki tablo seçili ilçeye ait değilse (eski ilçe) vakitleri yeni adla göstermez; veri yok sayılır.
    func reloadLocalState() {
        religiousDays = repository.cachedReligiousDays
        pinnedFeed = pinnedRepository.feed
        hiddenPinnedKeys = Set(UserDefaults.standard.stringArray(forKey: Self.hiddenPinnedKey) ?? [])
        selection = repository.selection
        let state = repository.displayState(at: now())
        if case let .ready(timetable, _, _) = state, timetable.districtId != selection.districtId {
            displayState = .noData
        } else {
            displayState = state
        }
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

    /// Ana ekrandaki sakin uyarı için kalan gün: veri azaldıysa **ve** son yenileme başarısızsa. Kullanıcı
    /// çevrimdışıyken uyarı istemiyor; yalnızca vakitler gerçekten bitmek üzereyken ve kendiliğinden yenilenemiyorken.
    public var dataExpiryWarningDays: Int? {
        guard case let .ready(_, _, daysLeft) = displayState, daysLeft < Self.staleDaysThreshold,
              refreshErrorMessage != nil else { return nil }
        return daysLeft
    }

    static func message(for error: any Error) -> String {
        if error is URLError {
            return "İnternet bağlantısı yok. Kayıtlı vakitler gösteriliyor."
        }
        if case PrayerDataError.districtNotPublished = error {
            return "Bu ilçenin vakitleri artık yayınlanmıyor. Yakındaki bir ilçeyi seçin."
        }
        if case PrayerDataError.badStatus = error {
            return "Sunucuya şu an ulaşılamıyor. Kayıtlı vakitler gösteriliyor."
        }
        return "Vakitler güncellenemedi. Kayıtlı vakitler gösteriliyor."
    }

    // MARK: - Katalog

    /// İlçe kataloğu (önbellekte yoksa indirir).
    public func loadCatalog() async throws -> DistrictCatalog {
        try await repository.catalog()
    }

    // MARK: - Tanıtım

    /// Tanıtımı kapatır, bayrağı kaydeder ve bildirim iznini ister.
    public func completeOnboarding() async {
        store.saveReporting(OnboardingState(completed: true), to: OnboardingState.fileName)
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

extension AppModel {
    func noteStorageFailure() {
        guard !storageWarningDismissed else { return }
        showsStorageWarning = true
    }

    /// "Tamam": bu oturumda bir daha gösterilmez.
    public func dismissStorageWarning() {
        showsStorageWarning = false
        storageWarningDismissed = true
    }
}
