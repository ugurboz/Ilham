import PrayerTimesKit
import SwiftUI

/// Vakit başına bildirim anahtarları ve izin durumu.
struct NotificationSettingsSection: View {
    let model: AppModel

    var body: some View {
        Section {
            permissionRow
            ForEach(Prayer.allCases, id: \.self) { prayer in
                Toggle(isOn: binding(for: prayer)) {
                    Label(prayer.displayName, systemImage: prayer.symbolName)
                }
                .disabled(model.notificationAuthorization == .denied)
            }
        } header: {
            Text("Bildirimler")
        } footer: {
            Text("Vakit girdiğinde bildirim gönderilir. Güneş bir ezan vakti olmadığı için varsayılan olarak kapalıdır. "
                + "Bildirimlerin devam etmesi için uygulamayı haftada bir açmanız yeterli.")
        }
    }

    @ViewBuilder
    private var permissionRow: some View {
        switch model.notificationAuthorization {
        case .denied:
            VStack(alignment: .leading, spacing: 6) {
                Label("Bildirim izni kapalı", systemImage: "bell.slash")
                    .foregroundStyle(IlhamColor.warning)
                Text("Vakit bildirimleri için Ayarlar'dan İlham'a bildirim izni verin.")
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.secondaryText)
                if let url = SystemSettings.url {
                    Link("Ayarlar'ı aç", destination: url)
                }
            }
        case .notDetermined:
            Button {
                Task { await model.requestNotificationPermission() }
            } label: {
                Label("Bildirimlere izin ver", systemImage: "bell.badge")
            }
        case .authorized:
            EmptyView()
        }
    }

    private func binding(for prayer: Prayer) -> Binding<Bool> {
        Binding(
            get: { model.isNotificationEnabled(for: prayer) },
            set: { enabled in
                Task { await model.setNotification(prayer, enabled: enabled) }
            }
        )
    }
}
