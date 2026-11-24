import Foundation

/// Widget'ın zaman çizelgesi üretirken manifest'i sunucudan yeniden kontrol edip etmeyeceği.
///
/// Uygulama uzun süre açılmasa da kill-switch ve yeni veri birkaç saat içinde widget'a ulaşmalı; ama her
/// `getTimeline` çağrısında ağa çıkmak WidgetKit bütçesini ve pili tüketir. Kural tek yerde ve test edilebilir.
public enum WidgetRefreshPolicy {
    /// Normal durumda (vakit var, veri yeterli) kontrol aralığı. Kill-switch ve yeni veri en geç bu sürede görülür.
    public static let routineInterval: TimeInterval = 3 * 60 * 60
    /// Veri yok ya da bitmek üzereyken daha sık denenir; yine de her yeniden yüklemede değil.
    public static let urgentInterval: TimeInterval = 30 * 60
    /// Bu kadar günden az veri kaldıysa acil sayılır.
    public static let lowDataDays = 3

    public static func needsRefresh(state: PrayerDisplayState, manifestCheckedAt: Date?, now: Date) -> Bool {
        guard let manifestCheckedAt else { return true }
        let age = now.timeIntervalSince(manifestCheckedAt)
        // Saat geri alınmışsa (gelecekte kontrol zamanı) kayıt güvenilmez: yeniden kontrol et.
        guard age >= 0 else { return true }
        switch state {
        case let .ready(_, _, daysLeft) where daysLeft >= lowDataDays:
            return age > routineInterval
        case .maintenance:
            // Kill-switch açıkken de yalnızca olağan aralıkla bakılır; kalkınca en geç 3 saatte görülür.
            return age > routineInterval
        case .ready, .noData:
            return age > urgentInterval
        }
    }
}
