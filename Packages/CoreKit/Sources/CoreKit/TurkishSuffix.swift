import Foundation

/// Sayı, saat ve yıl gibi değerlere Türkçe hal eki ekler: "12:30'dan", "17:53'ten", "Mart 2033'te", "19:11'de".
///
/// Ek, değerin **okunuşunun** son sesine göre seçilir (ünlü uyumu ve ünsüz benzeşmesi):
/// "12:30" → "on iki otuz" → "otuz" → `'dan`; "05:40" → "kırk" → `'tan`; "2000" → "iki bin" → `'den`.
public enum TurkishSuffix {
    public enum Case: Sendable {
        /// Bulunma: -de/-da/-te/-ta
        case locative
        /// Ayrılma: -den/-dan/-ten/-tan
        case ablative
    }

    /// `value` + kesme işareti + ek. Değer rakamla bitiyorsa okunuşa göre, yoksa son kelimeye göre çekilir.
    public static func attach(_ suffixCase: Case, to value: String) -> String {
        let spoken = spokenTail(of: value)
        let vowel = lastVowel(in: spoken).map { backVowels.contains($0) ? "a" : "e" } ?? "e"
        let consonant = spoken.last.map { voicelessConsonants.contains($0) ? "t" : "d" } ?? "d"
        let suffix = consonant + vowel + (suffixCase == .ablative ? "n" : "")
        return "\(value)'\(suffix)"
    }

    // MARK: - Okunuş

    private static let backVowels: Set<Character> = ["a", "ı", "o", "u"]
    private static let frontVowels: Set<Character> = ["e", "i", "ö", "ü"]
    /// "Fıstıkçı şahap": bunlardan biriyle biten kelimeye gelen ek t- ile başlar.
    private static let voicelessConsonants: Set<Character> = ["f", "s", "t", "k", "ç", "ş", "h", "p"]

    private static func lastVowel(in word: String) -> Character? {
        word.last { backVowels.contains($0) || frontVowels.contains($0) }
    }

    /// Değerin okunuşundaki son kelime (küçük harf). "19:00" → "dokuz", "Mart 2033" → "üç", "İstanbul" → "istanbul".
    static func spokenTail(of value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        guard let last = trimmed.last, last.isNumber else {
            let word = trimmed.split(separator: " ").last.map(String.init) ?? trimmed
            return word.lowercased(with: Locale(identifier: "tr_TR"))
        }
        // Saat "HH:mm": dakika 00 ise saat okunur ("on dokuz"), değilse dakika.
        let groups = trimmed.split(whereSeparator: { !$0.isNumber }).map(String.init)
        var digits = groups.last ?? ""
        if trimmed.contains(":"), groups.count >= 2, Int(digits) == 0 {
            digits = groups[groups.count - 2]
        }
        return lastNumberWord(Int(digits) ?? 0)
    }

    private static let ones = ["sıfır", "bir", "iki", "üç", "dört", "beş", "altı", "yedi", "sekiz", "dokuz"]
    private static let tens = ["", "on", "yirmi", "otuz", "kırk", "elli", "altmış", "yetmiş", "seksen", "doksan"]

    /// Sayının okunuşundaki son kelime: 1923 → "üç", 1930 → "otuz", 1900 → "yüz", 2000 → "bin", 0 → "sıfır".
    static func lastNumberWord(_ number: Int) -> String {
        let n = abs(number)
        if n == 0 { return ones[0] }
        if n % 10 != 0 { return ones[n % 10] }
        if n % 100 != 0 { return tens[(n % 100) / 10] }
        if n % 1000 != 0 { return "yüz" }
        if n % 1_000_000 != 0 { return "bin" }
        return "milyon"
    }
}
