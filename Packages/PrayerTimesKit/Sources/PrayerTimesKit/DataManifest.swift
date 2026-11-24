import CoreKit
import Foundation

/// CDN'deki `manifest.json`. Küçüktür; uygulama her yenilemede önce bunu indirir.
public struct DataManifest: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "manifest.json"

    public struct KillSwitch: Codable, Sendable, Equatable {
        /// true ise uygulama ve widget'lar vakit göstermez, bakım mesajı gösterir.
        public let enabled: Bool
        public let message: String?
        /// Yalnızca bu ilçelerde uygulanır; `nil` ise her yerde. Eski sürümler bu alanı bilmez ve her yerde uygular
        /// (güvenli taraf: yanlış vakit göstermektense vakit göstermez).
        public let districtIds: [Int]?
        /// Bu andan sonra kendiliğinden kalkar; `nil` ise elle kapatılana dek sürer. Eski sürümler bilmez.
        public let until: Date?

        public init(enabled: Bool, message: String?, districtIds: [Int]? = nil, until: Date? = nil) {
            self.enabled = enabled
            self.message = message
            self.districtIds = districtIds
            self.until = until
        }

        private enum CodingKeys: String, CodingKey { case enabled, message, districtIds, until }

        /// Kapsam alanları bozuksa yok sayılır: kill-switch her yerde ve süresiz uygulanır. Yazım hatası
        /// manifest'in tamamını okunamaz yapıp kill-switch'i sessizce devre dışı bırakmamalı.
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            enabled = try container.decode(Bool.self, forKey: .enabled)
            message = try? container.decodeIfPresent(String.self, forKey: .message)
            districtIds = (try? container.decodeIfPresent([Int].self, forKey: .districtIds)) ?? nil
            until = (try? container.decodeIfPresent(Date.self, forKey: .until)) ?? nil
        }

        /// Seçili ilçede, verilen anda vakitler gizlenmeli mi.
        public func applies(to districtId: Int, at now: Date) -> Bool {
            guard enabled else { return false }
            if let until, now >= until { return false }
            if let districtIds { return districtIds.contains(districtId) }
            return true
        }
    }

    public let schemaVersion: Int
    /// Verinin derlendiği an. Değişmediyse ilçe dosyasını yeniden indirmeye gerek yok.
    public let dataVersion: String
    public let generatedAt: Date
    public let killSwitch: KillSwitch
    public let defaultDistrictId: Int
    public let catalogPath: String
    public let catalogSha256: String
    /// "times/{id}.json"
    public let timetablePathTemplate: String
    /// Tüm Türkiye için dini günler dosyası; eski manifest'lerde yoktur.
    public let religiousDaysPath: String?
    public let religiousDaysSha256: String?

    public init(
        schemaVersion: Int = Self.currentSchemaVersion,
        dataVersion: String,
        generatedAt: Date,
        killSwitch: KillSwitch,
        defaultDistrictId: Int,
        catalogPath: String = "districts.json",
        catalogSha256: String,
        timetablePathTemplate: String = "times/{id}.json",
        religiousDaysPath: String? = nil,
        religiousDaysSha256: String? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.dataVersion = dataVersion
        self.generatedAt = generatedAt
        self.killSwitch = killSwitch
        self.defaultDistrictId = defaultDistrictId
        self.catalogPath = catalogPath
        self.catalogSha256 = catalogSha256
        self.timetablePathTemplate = timetablePathTemplate
        self.religiousDaysPath = religiousDaysPath
        self.religiousDaysSha256 = religiousDaysSha256
    }

    /// Bu manifest'in kill-switch'iyle, ama `other`'ın veri sürümüyle bir kopya.
    func keepingDataVersion(of other: DataManifest) -> DataManifest {
        DataManifest(
            schemaVersion: schemaVersion, dataVersion: other.dataVersion, generatedAt: other.generatedAt,
            killSwitch: killSwitch, defaultDistrictId: defaultDistrictId, catalogPath: other.catalogPath,
            catalogSha256: other.catalogSha256, timetablePathTemplate: other.timetablePathTemplate,
            religiousDaysPath: religiousDaysPath, religiousDaysSha256: religiousDaysSha256
        )
    }

    /// Hiçbir veri sürümü işlenmemiş gibi (sonraki yenileme tabloyu mutlaka indirir).
    func withoutDataVersion() -> DataManifest {
        DataManifest(
            schemaVersion: schemaVersion, dataVersion: "", generatedAt: generatedAt, killSwitch: killSwitch,
            defaultDistrictId: defaultDistrictId, catalogPath: catalogPath, catalogSha256: catalogSha256,
            timetablePathTemplate: timetablePathTemplate, religiousDaysPath: religiousDaysPath,
            religiousDaysSha256: religiousDaysSha256
        )
    }

    public func timetablePath(for districtId: Int) -> String {
        timetablePathTemplate.replacingOccurrences(of: "{id}", with: String(districtId))
    }
}

/// Kullanıcının seçtiği ilçe. App ve widget aynı dosyayı okur.
public struct DistrictSelection: VersionedStorable, Equatable {
    public static let currentSchemaVersion = 1
    public static let fileName = "selection.json"

    public enum Origin: String, Codable, Sendable {
        /// İlk açılış varsayılanı (İstanbul).
        case defaultValue
        /// Kullanıcı listeden seçti.
        case manual
        /// Konumdan bulundu.
        case location
    }

    public let districtId: Int
    public let origin: Origin

    public init(districtId: Int, origin: Origin) {
        self.districtId = districtId
        self.origin = origin
    }

    /// Diyanet ilçe kimliği: İSTANBUL / İSTANBUL.
    public static let istanbulDistrictId = 9541
    public static let fallback = DistrictSelection(districtId: istanbulDistrictId, origin: .defaultValue)
}
