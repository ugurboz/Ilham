import ContentKit
import SwiftUI

/// Uygulamaya gömülü yazı tipi: Kur'an'ın Arapçası ve ana ekrandaki hat için Diyanet'in mushaf yazı tipi
/// (`ContentKit.QuranFont`). Metinler Diyanet'in Kur'an-ı Kerim dosyasından gelir ve Türk mushafı işaretleri içerir.
public enum IlhamFonts {
    static let arabicName = QuranFont.name
    static let calligraphyName = QuranFont.name

    /// Süreç başına bir kez; tekrar çağrılması zararsızdır.
    public static func registerIfNeeded() {
        QuranFont.registerIfNeeded()
    }
}
