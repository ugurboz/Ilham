import PrayerTimesKit
import SwiftUI

/// Kıble pusulası: kadran cihazın yönüyle döner, kıble işareti hedef yönde durur.
struct QiblaView: View {
    @State private var model = QiblaModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                switch model.status {
                case .denied:
                    permissionDenied
                case .failed:
                    ContentUnavailableView {
                        Label("Konum alınamadı", systemImage: "location.slash")
                    } description: {
                        Text("Kıble yönünü hesaplamak için konum gerekiyor.")
                    } actions: {
                        Button("Tekrar dene") { model.start() }
                            .buttonStyle(IlhamProminentButtonStyle())
                    }
                case .idle, .locating:
                    ProgressView("Konum alınıyor…")
                        .frame(maxWidth: .infinity, minHeight: 320)
                case .ready:
                    if let bearing = model.bearing {
                        compass(bearing: bearing)
                        guidance(bearing: bearing)
                    }
                }
                tips
            }
            .padding()
        }
        .ilhamScreenBackground()
        .navigationTitle("Kıble")
        .onAppear { model.start() }
        .onDisappear { model.stop() }
        .sensoryFeedback(.success, trigger: isAligned) { _, new in new }
    }

    private var isAligned: Bool {
        guard let turn = model.turn else { return false }
        return abs(turn) < 4
    }

    private func compass(bearing: Double) -> some View {
        let heading = model.heading == nil ? 0 : model.continuousHeading
        return ZStack {
            Circle()
                .fill(IlhamColor.surface)
            Circle()
                .strokeBorder(isAligned ? IlhamColor.accent : IlhamColor.accentTrack, lineWidth: isAligned ? 6 : 2)
                .padding(10)
            // Kadran: kuzey cihazın yönüne göre döner.
            ZStack {
                ForEach(0..<72, id: \.self) { tick in
                    Capsule()
                        .fill(IlhamColor.secondaryText.opacity(tick % 6 == 0 ? 0.8 : 0.35))
                        .frame(width: tick % 6 == 0 ? 3 : 1.5, height: tick % 6 == 0 ? 14 : 8)
                        .offset(y: -128)
                        .rotationEffect(.degrees(Double(tick) * 5))
                }
                ForEach([("K", 0.0), ("D", 90.0), ("G", 180.0), ("B", 270.0)], id: \.1) { label, angle in
                    Text(label)
                        .font(.headline)
                        .foregroundStyle(angle == 0 ? IlhamColor.danger : IlhamColor.secondaryText)
                        .rotationEffect(.degrees(-angle + heading))
                        .offset(y: -100)
                        .rotationEffect(.degrees(angle))
                }
                // Kıble işareti
                VStack(spacing: 2) {
                    Image(systemName: "location.north.fill")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(IlhamColor.accent)
                    Rectangle()
                        .fill(IlhamColor.accent)
                        .frame(width: 4, height: 70)
                }
                .offset(y: -50)
                .rotationEffect(.degrees(bearing))
            }
            .rotationEffect(.degrees(-heading))
            .animation(.easeOut(duration: 0.25), value: heading)
            Circle()
                .fill(IlhamColor.accent)
                .frame(width: 14, height: 14)
        }
        .frame(width: 300, height: 300)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kıble pusulası")
        .accessibilityValue(accessibilityGuidance(bearing: bearing))
    }

    private func guidance(bearing: Double) -> some View {
        VStack(spacing: 6) {
            if let turn = model.turn {
                Text(isAligned ? "Kıbleye dönüksünüz" : (turn > 0 ? "Sağa dönün" : "Sola dönün"))
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .foregroundStyle(isAligned ? IlhamColor.accent : .primary)
                if !isAligned {
                    Text("\(Int(abs(turn).rounded()))°")
                        .font(.title3.monospacedDigit())
                        .foregroundStyle(IlhamColor.secondaryText)
                }
            } else if model.hasCompass {
                // İlk pusula okuması gelene dek (her iPhone'da pusula var; "yok" yazısı açılışta yanlışlıkla çıkıyordu).
                ProgressView("Pusula hazırlanıyor…")
            } else {
                Text("Bu cihazda pusula yok")
                    .font(.system(.title3, design: .serif).weight(.semibold))
            }
            if model.heading != nil && !model.isTrueNorth {
                Text("Gerçek kuzey henüz alınamadı; manyetik kuzey kullanılıyor (birkaç derece sapabilir).")
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.warning)
            }
            Text("Kıble kuzeyden saat yönünde \(Int(bearing.rounded()))° (\(Qibla.compassName(bearing)))")
                .font(IlhamTypography.caption)
                .foregroundStyle(IlhamColor.secondaryText)
            if let km = model.distanceKilometers {
                Text("Kâbe'ye yaklaşık \(Int(km.rounded()).formatted(.number.locale(Locale(identifier: "tr_TR")))) km")
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.secondaryText)
            }
        }
        .multilineTextAlignment(.center)
    }

    private func accessibilityGuidance(bearing: Double) -> String {
        guard let turn = model.turn else { return "Kıble kuzeyden \(Int(bearing.rounded())) derece" }
        if isAligned { return "Kıbleye dönüksünüz" }
        return "\(Int(abs(turn).rounded())) derece \(turn > 0 ? "sağa" : "sola") dönün"
    }

    private var tips: some View {
        Label {
            Text(model.needsCalibration
                 ? "Pusula ayarsız görünüyor. Telefonu havada 8 çizerek ayarlayın."
                 : "Telefonu düz tutun; mıknatıs ve metal eşyalardan uzak durun.")
        } icon: {
            Image(systemName: model.needsCalibration ? "exclamationmark.triangle" : "info.circle")
        }
        .font(IlhamTypography.caption)
        .foregroundStyle(model.needsCalibration ? IlhamColor.warning : IlhamColor.secondaryText)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(IlhamColor.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var permissionDenied: some View {
        ContentUnavailableView {
            Label("Konum izni gerekli", systemImage: "location.slash")
        } description: {
            Text("Kıble yönü bulunduğunuz yere göre hesaplanır. Konumunuz saklanmaz ve paylaşılmaz.")
        } actions: {
            #if os(iOS)
            Button("Ayarları aç") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .buttonStyle(.borderedProminent)
            #endif
        }
    }
}
