import CoreText
import SwiftUI

/// Uygulamaya gömülü yazı tipleri (SIL Open Font License; lisans metinleri `Resources/Fonts/*-OFL.txt`).
/// - Amiri: Arapça ayet metni (nesih).
/// - Aref Ruqaa: ana ekrandaki hat.
public enum IlhamFonts {
    static let arabicName = "Amiri-Regular"
    static let calligraphyName = "ArefRuqaa-Regular"

    /// Süreç başına bir kez; tekrar çağrılması zararsızdır.
    public static func registerIfNeeded() {
        _ = registration
    }

    private static let registration: Void = {
        guard let directory = Bundle.module.url(forResource: "Fonts", withExtension: nil),
              let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        else { return }
        for url in files where url.pathExtension == "ttf" {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()
}
