import CoreKit
import Foundation
import PrayerTimesKit

/// İlk açılış tanıtımının gösterilip gösterilmediği.
struct OnboardingState: VersionedStorable, Equatable {
    static let currentSchemaVersion = 1
    static let fileName = "onboarding.json"

    var completed: Bool
}

/// Zikirmatik sayacı. App Group'ta tutulur (ileride widget da okuyabilir).
public struct ZikirState: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "zikirmatik.json"

    /// Toplam çekilen zikir sayısı (turlar dahil).
    public var count: Int
    /// Bir turun hedefi (33, 99, 100 veya özel).
    public var target: Int

    public init(count: Int = 0, target: Int = 33) {
        self.count = count
        self.target = target
    }

    /// Tamamlanan tur sayısı.
    public var rounds: Int { target > 0 ? count / target : 0 }
    /// İçinde bulunulan turdaki sayı.
    public var countInRound: Int { target > 0 ? count % target : count }
    /// İçinde bulunulan turun ilerlemesi (0...1).
    public var progress: Double { target > 0 ? Double(countInRound) / Double(target) : 0 }
}

/// Favori içerik kimlikleri; en son eklenen başta. App Group'ta tutulur (ileride widget da okuyabilir).
public struct FavoritesState: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "favorites.json"

    public struct Entry: Codable, Sendable, Equatable {
        /// `ContentItem.id`.
        public let id: String
        public let addedAt: Date

        public init(id: String, addedAt: Date) {
            self.id = id
            self.addedAt = addedAt
        }
    }

    public var entries: [Entry]

    public init(entries: [Entry] = []) {
        self.entries = entries
    }
}

extension DistrictTimetable {
    /// Tablodaki büyük harfli adları Türkçe kurallarla gösterime hazırlar.
    var displayDistrict: DistrictCatalog.District {
        DistrictCatalog.District(
            id: districtId, name: districtName, nameEn: districtName,
            cityId: cityId, city: cityName, cityEn: cityName, countryId: countryId
        )
    }
}

extension DistrictCatalog.District {
    /// İlçe şehirle aynı adlıysa (merkez) yalnızca bir kez gösterilir.
    var subtitle: String? {
        displayCity == displayName ? nil : displayCity
    }
}

extension Prayer {
    /// Her vakit için SF Symbol.
    var symbolName: String {
        switch self {
        case .imsak: "moon.stars"
        case .gunes: "sunrise"
        case .ogle: "sun.max"
        case .ikindi: "sun.min"
        case .aksam: "sunset"
        case .yatsi: "moon"
        }
    }
}
