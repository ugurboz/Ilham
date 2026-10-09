import Foundation
import PrayerTimesKit
import UserNotifications

/// Bildirim izninin sade hali (UI ve testler için platformdan bağımsız).
public enum NotificationAuthorization: Sendable, Equatable {
    case notDetermined
    case authorized
    case denied
}

/// Bildirim kuyruğunu kuran katman. Varsayılanı `NotificationScheduler`; testlerde sahtesi verilir
/// (`UNUserNotificationCenter`, bundle'sız `swift test` ortamında çöker).
public protocol NotificationScheduling: Sendable {
    func authorizationStatus() async -> NotificationAuthorization
    func requestAuthorization() async throws -> Bool
    func replaceAll(with planned: [PlannedNotification]) async throws
    func removeAll() async
}

extension NotificationScheduler: NotificationScheduling {
    public func authorizationStatus() async -> NotificationAuthorization {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        switch status {
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        default: return .authorized // authorized, provisional, ephemeral
        }
    }
}

/// Konumdan ilçe bulan katman. Varsayılanı `LocationDistrictResolver`; testlerde sahtesi verilir.
@MainActor
public protocol LocationResolving: AnyObject {
    /// Konum izni zaten verilmiş mi (arka plan kontrolü izin penceresi açmaz).
    var isAuthorized: Bool { get }
    func resolve(in catalog: DistrictCatalog) async throws -> DistrictCatalog.District
}

extension LocationDistrictResolver: LocationResolving {}
