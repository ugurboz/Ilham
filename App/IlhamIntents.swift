import AppIntents
import PrayerTimesKit

/// "Hey Siri, İlham sonraki namaz ne zaman?" — uygulamayı açmadan, App Group'taki vakitlerden cevaplar.
struct NextPrayerIntent: AppIntent {
    static let title: LocalizedStringResource = "Sonraki namaz vakti"
    static var description: IntentDescription {
        IntentDescription("Bulunduğunuz ilçede sıradaki ezan vaktini ve kalan süreyi söyler.")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let now = Date()
        let state = PrayerDataRepository(onDataChanged: {}).displayState(at: now)
        return .result(dialog: IntentDialog(stringLiteral: SpokenAnswers.nextPrayer(state, now: now)))
    }
}

/// "Hey Siri, İlham iftara ne kadar var?" — Ramazan'da iftar/sahur, dışında sıradaki vakit.
struct IftarIntent: AppIntent {
    static let title: LocalizedStringResource = "İftara ne kadar var"
    static var description: IntentDescription {
        IntentDescription("Ramazan'da iftara ya da sahurun bitişine kalan süreyi söyler.")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let now = Date()
        let state = PrayerDataRepository(onDataChanged: {}).displayState(at: now)
        return .result(dialog: IntentDialog(stringLiteral: SpokenAnswers.iftar(state, now: now)))
    }
}

/// Siri'de ve Kestirmeler'de kurulum gerektirmeden görünen kısa yollar.
struct IlhamShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: NextPrayerIntent(),
            phrases: [
                "\(.applicationName) sonraki namaz ne zaman",
                "\(.applicationName) sonraki vakit",
                "\(.applicationName) ezana ne kadar var",
            ],
            shortTitle: "Sonraki vakit",
            systemImageName: "clock"
        )
        AppShortcut(
            intent: IftarIntent(),
            phrases: [
                "\(.applicationName) iftara ne kadar var",
                "\(.applicationName) iftar ne zaman",
                "\(.applicationName) sahur ne zaman bitiyor",
            ],
            shortTitle: "İftar",
            systemImageName: "moon.stars"
        )
    }
}
