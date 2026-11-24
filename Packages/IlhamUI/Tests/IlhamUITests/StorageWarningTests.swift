import CoreKit
import Foundation
@testable import IlhamUI
import Testing

@MainActor
struct StorageWarningTests {
    private func postFailure() {
        NotificationCenter.default.post(name: AppGroupStore.saveFailedNotification, object: nil,
                                        userInfo: [AppGroupStore.fileNameKey: "daily-goal.json"])
    }

    /// Gözlemci ana kuyruğa gönderilir; bir sonraki tura kadar beklenir.
    private func settle() async {
        for _ in 0..<20 { await Task.yield(); try? await Task.sleep(for: .milliseconds(5)) }
    }

    @Test func failedSaveShowsWarningOncePerSession() async {
        let model = makeModel(notifications: FakeNotifications())
        #expect(!model.showsStorageWarning)
        postFailure()
        await settle()
        #expect(model.showsStorageWarning)
        model.dismissStorageWarning()
        postFailure()
        await settle()
        #expect(!model.showsStorageWarning)
    }
}
