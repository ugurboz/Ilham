import Foundation
import PrayerTimesKit

/// App Store değerlendirme isteğinin ne zaman gösterileceği. Saf kural: test edilebilir, sistem çağrısı yok.
///
/// Yalnızca olumlu bir anda (kullanıcı bugün bir namazı "Kıldım" diye işaretledi) ve uygulamayı gerçekten kullanan
/// birine sorulur. İlk açılışta, hata sonrasında ya da aynı sürümde ikinci kez sorulmaz. Apple ayrıca yılda en fazla
/// 3 kez gösterir; burada 120 gün beklenir ki kota boşa harcanmasın.
enum ReviewPromptPolicy {
    /// En az bu kadar farklı günde namaz işaretlemiş olmalı.
    static let minimumActiveDays = 5
    static let minimumInterval: TimeInterval = 120 * 24 * 60 * 60

    static func shouldRequest(
        goal: DailyGoalState,
        todayKey: String,
        lastRequestAt: Date?,
        lastRequestVersion: String?,
        currentVersion: String,
        now: Date
    ) -> Bool {
        guard goal.days[todayKey]?.prayers.isEmpty == false else { return false }
        let activeDays = goal.days.values.filter { !$0.prayers.isEmpty }.count
        guard activeDays >= minimumActiveDays else { return false }
        if lastRequestVersion == currentVersion { return false }
        if let lastRequestAt, now.timeIntervalSince(lastRequestAt) < minimumInterval { return false }
        return true
    }
}

/// İsteğin en son ne zaman gösterildiği (cihaza özel kolaylık bilgisi; kaybolursa en kötü ihtimalle bir kez daha sorulur).
struct ReviewPromptRecord {
    private static let dateKey = "ilham.review.lastRequestAt"
    private static let versionKey = "ilham.review.lastRequestVersion"
    let defaults: UserDefaults

    var lastRequestAt: Date? { defaults.object(forKey: Self.dateKey) as? Date }
    var lastRequestVersion: String? { defaults.string(forKey: Self.versionKey) }

    func recordRequest(at date: Date, version: String) {
        defaults.set(date, forKey: Self.dateKey)
        defaults.set(version, forKey: Self.versionKey)
    }

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }
}

extension AppModel {
    /// Kullanıcı bir namazı işaretledikten sonra çağrılır; değerlendirme istenmeliyse `true` döner ve kaydeder.
    func consumeReviewPromptOpportunity(defaults: UserDefaults = .standard) -> Bool {
        let record = ReviewPromptRecord(defaults: defaults)
        let version = ReviewPromptRecord.currentVersion
        let date = now()
        guard ReviewPromptPolicy.shouldRequest(
            goal: dailyGoal.state,
            todayKey: DailyGoalModel.key(for: date),
            lastRequestAt: record.lastRequestAt,
            lastRequestVersion: record.lastRequestVersion,
            currentVersion: version,
            now: date
        ) else { return false }
        record.recordRequest(at: date, version: version)
        return true
    }
}
