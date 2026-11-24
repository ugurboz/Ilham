import PrayerTimesKit
import SwiftUI

/// Vakit başına bildirim ayarları (aç/kapat, ses, ön hatırlatma), içerik tercihi ve izin durumu.
struct NotificationSettingsSection: View {
    let model: AppModel
    @AppStorage(RamadanLiveActivity.enabledKey) private var showsRamadanCountdown = true

    var body: some View {
        Section {
            permissionRow
            ForEach(Prayer.allCases, id: \.self) { prayer in
                NavigationLink {
                    PrayerNotificationDetailView(model: model, prayer: prayer)
                } label: {
                    LabeledContent {
                        Text(summary(for: prayer))
                    } label: {
                        Label(prayer.displayName, systemImage: prayer.symbolName)
                    }
                }
                .disabled(model.notificationAuthorization == .denied)
            }
            Toggle(isOn: Binding(
                get: { model.notificationPreferences.includesContent },
                set: { value in Task { await model.setNotificationIncludesContent(value) } }
            )) {
                Label("Bildirimde ayet veya hadis", systemImage: "text.quote")
            }
            .disabled(model.notificationAuthorization == .denied)
            Toggle(isOn: Binding(
                get: { model.notificationPreferences.notifiesReligiousDays },
                set: { value in Task { await model.setNotifiesReligiousDays(value) } }
            )) {
                Label("Kandil ve bayram bildirimleri", systemImage: "moon.stars")
            }
            .disabled(model.notificationAuthorization == .denied)
            Toggle(isOn: Binding(
                get: { model.notificationPreferences.remindsFriday },
                set: { value in Task { await model.setRemindsFriday(value) } }
            )) {
                Label("Cuma hatırlatması (öğleden 1 saat önce)", systemImage: "hands.and.sparkles")
            }
            .disabled(model.notificationAuthorization == .denied)
            Toggle(isOn: Binding(
                get: { model.notificationPreferences.remindsDailyGoal },
                set: { value in Task { await model.setDailyGoalReminder(value) } }
            )) {
                Label("Günlük hedef hatırlatması (21:00)", systemImage: "flame")
            }
            .disabled(model.notificationAuthorization == .denied)
            // Bildirim izninden bağımsız: Live Activity ayrı bir sistem izniyle yönetilir.
            Toggle(isOn: $showsRamadanCountdown) {
                Label("Ramazan'da kilit ekranında geri sayım", systemImage: "moon.haze")
            }
            .onChange(of: showsRamadanCountdown) {
                Task { await model.rescheduleNotifications() }
            }
        } header: {
            Text("Bildirimler")
        } footer: {
            Text("Her vakit için sesi ve vakitten kaç dakika önce hatırlatılacağını seçebilirsiniz. Güneş bir ezan vakti "
                + "olmadığı için varsayılan olarak kapalıdır. Bildirimlerin devam etmesi için uygulamayı haftada bir açmanız yeterli.")
        }
    }

    private func summary(for prayer: Prayer) -> String {
        let setting = model.notificationSetting(for: prayer)
        guard setting.isEnabled else { return "Kapalı" }
        var parts = [setting.sound == NotificationPreferences.defaultSound ? "Açık" : setting.sound.shortName]
        if let minutes = setting.reminderMinutes { parts.append("\(minutes) dk önce") }
        return parts.joined(separator: " · ")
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

}

/// Tek vaktin bildirim ayarı.
struct PrayerNotificationDetailView: View {
    let model: AppModel
    let prayer: Prayer

    var body: some View {
        let setting = model.notificationSetting(for: prayer)
        Form {
            Group {
                Section {
                    Toggle("Vakit bildirimi", isOn: Binding(
                        get: { setting.isEnabled },
                        set: { value in Task { await model.setNotification(prayer, enabled: value) } }
                    ))
                }
                Section {
                    Picker("Ses", selection: Binding(
                        get: { setting.sound },
                        set: { value in
                            NotificationSoundLibrary.preview(value)
                            Task { await model.setNotificationSound(value, for: prayer) }
                        }
                    )) {
                        ForEach(NotificationSound.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    Button("Bu sesi tüm vakitlere uygula") {
                        Task { await model.setNotificationSoundForAll(setting.sound) }
                    }
                } header: {
                    Text("Ses")
                } footer: {
                    Text("Seçtiğiniz ses bir kez çalınır. Telefon sessizdeyken titreşim için iPhone Ayarlar > Sesler ve "
                        + "Dokunuş bölümünde sessiz modda dokunuşun açık olması gerekir. Vakit bildirimleri Odak "
                        + "modlarında da gelir.")
                }
                .disabled(!setting.isEnabled)
                Section {
                    Picker("Vakitten önce", selection: Binding(
                        get: { setting.reminderMinutes },
                        set: { value in Task { await model.setReminderMinutes(value, for: prayer) } }
                    )) {
                        Text("Hatırlatma yok").tag(Int?.none)
                        ForEach(PrayerNotificationSetting.reminderChoices, id: \.self) { minutes in
                            Text("\(minutes) dakika önce").tag(Int?.some(minutes))
                        }
                    }
                } footer: {
                    Text("Ön hatırlatma, vakit girmeden seçtiğiniz süre kadar önce ayrı bir bildirim olarak gelir.")
                }
                .disabled(!setting.isEnabled)
            }
            .listRowBackground(IlhamColor.listRow)
        }
        .ilhamListBackground()
        .navigationTitle(prayer.displayName)
    }
}
