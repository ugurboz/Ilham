import BackgroundTasks
import ContentKit
import IlhamUI
import SwiftUI

@main
struct IlhamApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: AppModel
    /// Uygulama açılışı bitmeden kurulmalı ki bildirim butonuyla arka planda açılışta da yanıt işlensin.
    private let notificationHandler: NotificationActionHandler

    init() {
        let model = AppModel()
        model.contentItems = (try? ContentLibrary.bundled().items) ?? []
        _model = State(initialValue: model)
        notificationHandler = NotificationActionHandler(model: model)
        NotificationSoundLibrary.install()
        model.startConnectivityMonitoring()
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { BackgroundRefresh.schedule() }
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) {
            await BackgroundRefresh.schedule()
            _ = await model.performBackgroundRefresh()
        }
    }
}

/// Vakit tablosunu ve bildirim kuyruğunu arka planda tazeler. iOS çalıştırma zamanını garanti etmez;
/// bu yüzden bildirim kuyruğunun sonunda "uygulamayı açın" hatırlatması da vardır.
enum BackgroundRefresh {
    /// Config/Ilham-Info.plist → BGTaskSchedulerPermittedIdentifiers ile aynı olmalı.
    static let identifier = "com.ugurboz.ilhamapp.refresh"

    @MainActor
    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 4 * 60 * 60) // kill-switch'in bildirim kuyruğuna da ulaşması için
        try? BGTaskScheduler.shared.submit(request)
    }
}
