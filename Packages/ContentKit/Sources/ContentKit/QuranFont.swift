import CoreText
import Foundation

/// Kur'an'ın Arapça metni için Diyanet'in mushaf yazı tipi (Shaikh Hamdullah Mushaf; Kur'an Yolu > Yayınlar).
/// Metin Diyanet'in Word dosyasından alındığı için Türk mushafı işaretleri (ör. yatık kesre) içerir; bunlar ancak bu
/// yazı tipiyle doğru görünür. Uygulama ve widget aynı dosyayı kullanır.
public enum QuranFont {
    /// PostScript adı (`Font.custom` ile kullanılır).
    public static let name = "ShaikhHamdullahMushaf"

    /// Süreç başına bir kez; tekrar çağrılması zararsızdır.
    public static func registerIfNeeded() {
        _ = registration
    }

    private static let registration: Void = {
        guard let url = Bundle.module.url(forResource: "KuranKerimFontHamdullah", withExtension: "ttf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()
}
