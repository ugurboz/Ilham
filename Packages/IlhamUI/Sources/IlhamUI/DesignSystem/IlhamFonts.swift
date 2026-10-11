import ContentKit
import CoreText
import SwiftUI

/// Uygulamaya gömülü yazı tipleri.
/// - Kur'an'ın Arapçası: Diyanet'in mushaf yazı tipi (`ContentKit.QuranFont`).
/// - Aref Ruqaa: ana ekrandaki hat (SIL Open Font License; `Resources/Fonts/ArefRuqaa-OFL.txt`).
public enum IlhamFonts {
    static let arabicName = QuranFont.name
    static let calligraphyName = "ArefRuqaa-Regular"

    /// Süreç başına bir kez; tekrar çağrılması zararsızdır.
    public static func registerIfNeeded() {
        _ = registration
    }

    private static let registration: Void = {
        QuranFont.registerIfNeeded()
        guard let directory = Bundle.module.url(forResource: "Fonts", withExtension: nil),
              let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        else { return }
        for url in files where url.pathExtension == "ttf" {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()
}
