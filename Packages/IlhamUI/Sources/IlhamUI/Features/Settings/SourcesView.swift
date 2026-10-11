import SwiftUI

/// Kaynaklar ve lisanslar (bkz. ContentKit/Resources/CONTENT_LICENSES.md).
struct SourcesView: View {
    var body: some View {
        Form {
            Group {
                Section {
                    Text(LegalFooter.text)
                    Text("Vakitler Diyanet takvimi ile iki ayrı kaynaktan karşılaştırılarak doğrulanır ve cihazda saklanır.")
                } header: {
                    Text("Namaz vakitleri")
                }
                Section {
                    source("Arapça metin ve meal", "Diyanet İşleri Başkanlığı, Kur'an-ı Kerim ve Kur'an-ı Kerim Meâli "
                        + "· © Diyanet İşleri Başkanlığı")
                    source("Mushaf yazı tipi", "Shaikh Hamdullah Mushaf, Muhammet Abay · Diyanet Kur'an Yolu yayınları")
                    link("kuran.diyanet.gov.tr", "https://kuran.diyanet.gov.tr")
                    source("Sûre adları", "Vikipedi, \"Sureler listesi\" · CC BY-SA 4.0")
                    link("Vikipedi sayfası", "https://tr.wikipedia.org/w/index.php?title=Sureler_listesi&oldid=37447386")
                } header: {
                    Text("Kur'an-ı Kerim")
                }
                Section {
                    source("Hadisler", "Sahîh-i Buhârî")
                    source("Namaz öğren", "Diyanet İşleri Başkanlığı, İslam İlmihali ve müftülük yayınları")
                    source("Bildirim sesleri ve figürler", "İlham için özgün olarak üretilmiştir.")
                } header: {
                    Text("İçerik")
                }
                Section {
                    link("Gizlilik politikası", "https://ugurboz.github.io/Ilham/privacy.html")
                }
            }
            .listRowBackground(IlhamColor.listRow)
        }
        .ilhamListBackground()
        .navigationTitle("Kaynaklar ve lisanslar")
    }

    private func source(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.subheadline.weight(.semibold))
            Text(detail).font(IlhamTypography.caption).foregroundStyle(IlhamColor.secondaryText)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func link(_ title: String, _ address: String) -> some View {
        if let url = URL(string: address) {
            Link(destination: url) {
                Label(title, systemImage: "arrow.up.right.square")
            }
        }
    }
}
