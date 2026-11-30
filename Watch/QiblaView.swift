import CoreLocation
import PrayerTimesKit
import SwiftUI
import WatchKit

/// Kıble: tek konum ölçümüyle yön hesaplanır; pusula yalnızca ekran görünürken açıktır (pil).
/// Kıbleye ±5° hizalanınca bir kez titreşir.
struct QiblaView: View {
    @State private var compass = QiblaCompass()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 6) {
            switch compass.status {
            case .needsPermission:
                Text("Kıble yönü için konum izni gerekiyor.").font(.footnote).multilineTextAlignment(.center)
                Button("İzin ver") { compass.requestPermission() }
            case .denied:
                Text("Konum izni kapalı. iPhone'da Watch uygulaması > Gizlilik'ten açabilirsiniz.")
                    .font(.footnote).multilineTextAlignment(.center)
            case .noCompass:
                Text("Bu saatte pusula yok.").font(.footnote)
                if let bearing = compass.bearing {
                    Text("Kıble: \(Int(bearing.rounded()))° \(Qibla.compassName(bearing))").font(.headline)
                }
            case .locating:
                ProgressView("Konum alınıyor…")
            case .ready:
                arrow
            }
        }
        .navigationTitle("Kıble")
        .onAppear { compass.start() }
        .onDisappear { compass.stop() }
        .onChange(of: scenePhase) { _, phase in
            phase == .active ? compass.start() : compass.stop()
        }
    }

    private var arrow: some View {
        let turn = compass.turn ?? 0
        let aligned = abs(turn) <= 5
        return VStack(spacing: 4) {
            Image(systemName: "location.north.fill")
                .font(.system(size: 54))
                .foregroundStyle(aligned ? WatchPalette.gold : .primary)
                .rotationEffect(.degrees(turn))
                .animation(.easeOut(duration: 0.2), value: turn)
                .accessibilityHidden(true)
            Text(aligned ? "Kıbleye dönüksünüz" : (turn > 0 ? "Sağa \(Int(turn.rounded()))°" : "Sola \(Int((-turn).rounded()))°"))
                .font(.footnote)
            if compass.isCalibrationNeeded {
                Text("Pusula ayarı için saati 8 çizerek hareket ettirin.").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// CoreLocation sarmalayıcısı: tek ölçüm + görünürken pusula.
@MainActor
@Observable
final class QiblaCompass: NSObject {
    enum Status { case needsPermission, denied, noCompass, locating, ready }

    private(set) var status: Status = .locating
    private(set) var bearing: Double?
    private(set) var heading: Double?
    private(set) var isCalibrationNeeded = false
    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var wasAligned = false

    var turn: Double? {
        guard let bearing, let heading else { return nil }
        return Qibla.turn(from: heading, to: bearing)
    }

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer // kıble için şehir düzeyi yeterli
        manager.headingFilter = 2
    }

    func requestPermission() { manager.requestWhenInUseAuthorization() }

    func start() {
        switch manager.authorizationStatus {
        case .notDetermined:
            status = .needsPermission
            return
        case .denied, .restricted:
            status = .denied
            return
        default:
            break
        }
        if bearing == nil { manager.requestLocation() }
        if CLLocationManager.headingAvailable() {
            manager.startUpdatingHeading()
        }
        updateStatus()
    }

    func stop() {
        manager.stopUpdatingHeading()
    }

    private func updateStatus() {
        if !CLLocationManager.headingAvailable() {
            status = .noCompass
        } else {
            status = bearing == nil || heading == nil ? .locating : .ready
        }
    }

    private func alignmentChanged() {
        let aligned = (turn.map { abs($0) <= 5 }) ?? false
        if aligned && !wasAligned { WKInterfaceDevice.current().play(.success) }
        wasAligned = aligned
    }
}

extension QiblaCompass: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in self.start() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        let value = Qibla.bearing(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
        Task { @MainActor in
            self.bearing = value
            self.updateStatus()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        let needsCalibration = newHeading.headingAccuracy < 0 || newHeading.headingAccuracy > 25
        Task { @MainActor in
            self.heading = value
            self.isCalibrationNeeded = needsCalibration
            self.updateStatus()
            self.alignmentChanged()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        Task { @MainActor in self.updateStatus() }
    }
}
