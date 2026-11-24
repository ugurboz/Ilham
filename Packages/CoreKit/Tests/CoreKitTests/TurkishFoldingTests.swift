import CoreKit
import Testing

@Test func foldsTurkishLettersCaseAndCircumflex() {
    #expect(TurkishFolding.fold("KADIKÖY") == "kadikoy")
    #expect(TurkishFolding.fold("Kadıköy") == "kadikoy")
    #expect(TurkishFolding.fold("İSTANBUL") == "istanbul")
    #expect(TurkishFolding.fold("Işık") == "isik")
    #expect(TurkishFolding.fold("Âl-i İmrân") == "al-i imran")
    #expect(TurkishFolding.fold("ŞÜKÜR çağ") == "sukur cag")
    #expect(TurkishFolding.fold("Ｂakara") == "bakara") // tam genişlik
    #expect(TurkishFolding.fold("München") == "munchen")
}
