import Foundation

/// Uygulamanın dış bağlantıları (tek yerde).
enum AppLinks {
    /// App Store sayfası (ASC app id 6821627022). Paylaşımlarda alıcı uygulamayı buradan bulur.
    static let appStore = URL(string: "https://apps.apple.com/tr/app/id6821627022")!
    static let writeReview = URL(string: "https://apps.apple.com/app/id6821627022?action=write-review")!

    /// Paylaşılan metnin son satırı.
    static var shareFooter: String { "İlham ile paylaşıldı: \(appStore.absoluteString)" }

    /// Metnin altına boş bir satırla bağlantı ekler.
    static func withShareFooter(_ text: String) -> String { "\(text)\n\n\(shareFooter)" }
}
