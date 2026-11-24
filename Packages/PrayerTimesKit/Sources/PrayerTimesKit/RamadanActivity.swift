import Foundation
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif

/// Ramazan'da kilit ekranı / Dynamic Island geri sayımının içeriği (Live Activity durumu).
///
/// Geri sayımı sistem çizer (`Text(timerInterval:)`); içerik yalnızca evre değişince güncellenir, push gerekmez.
public struct RamadanActivityContent: Codable, Hashable, Sendable {
    public enum Phase: String, Codable, Sendable {
        case sahur
        case iftar
    }

    public let phase: Phase
    /// Ramazan'ın kaçıncı günü (Diyanet hicri günü).
    public let fastDay: Int
    /// Geri sayımın başladığı an (ilerleme için), bilinmiyorsa `nil`.
    public let start: Date?
    /// Sahur için imsak, iftar için akşam anı.
    public let target: Date
    /// Hedef saat, tablodaki haliyle ("05:37").
    public let targetTime: String

    public init(phase: Phase, fastDay: Int, start: Date?, target: Date, targetTime: String) {
        self.phase = phase
        self.fastDay = fastDay
        self.start = start
        self.target = target
        self.targetTime = targetTime
    }

    public var title: String { phase == .sahur ? "Sahurun bitmesine (imsak)" : "İftara kalan" }
    public var shortTitle: String { phase == .sahur ? "İmsak" : "İftar" }
    /// Süre dolup henüz güncellenmediyse gösterilecek metin.
    public var finishedText: String { phase == .sahur ? "İmsak vakti girdi" : "İftar vakti · Hayırlı iftarlar" }
}

/// Ne zaman ve hangi içerikle geri sayım gösterileceği. Saf kural: test edilebilir, ActivityKit çağrısı yok.
public enum RamadanActivityPlanner {
    /// Hedefe bu kadar kala başlar: oruçta öğleden sonra iftar, gece yarısına doğru sahur. Live Activity en fazla
    /// 8 saat etkin kalabildiği için 6 saat seçildi.
    public static let leadTime: TimeInterval = 6 * 60 * 60
    /// Süre dolduktan sonra "eski" sayılma payı (uygulama o an çalışmıyorsa sistem kartı soluk gösterir).
    public static let staleGrace: TimeInterval = 20 * 60

    /// `nil`: geri sayım gösterilmemeli (Ramazan değil ya da hedef henüz uzak) — varsa kapatılır.
    public static func content(schedule: PrayerSchedule, now: Date) -> RamadanActivityContent? {
        guard let status = Ramadan.status(in: schedule, at: now) else { return nil }
        let remaining = status.target.timeIntervalSince(now)
        guard remaining > 0, remaining <= leadTime else { return nil }
        let phase: RamadanActivityContent.Phase = status.phase == .sahur ? .sahur : .iftar
        return RamadanActivityContent(
            phase: phase, fastDay: status.fastDay, start: status.start, target: status.target,
            targetTime: phase == .sahur ? status.imsakTime : status.iftarTime
        )
    }

    public static func staleDate(for content: RamadanActivityContent) -> Date {
        content.target.addingTimeInterval(staleGrace)
    }
}

#if canImport(ActivityKit) && os(iOS)
/// Uygulama ve widget uzantısının paylaştığı Live Activity tanımı.
public struct RamadanActivityAttributes: ActivityAttributes {
    public typealias ContentState = RamadanActivityContent
    public let districtName: String

    public init(districtName: String) {
        self.districtName = districtName
    }
}
#endif
