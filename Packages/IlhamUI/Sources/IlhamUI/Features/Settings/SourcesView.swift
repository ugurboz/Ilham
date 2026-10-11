import SwiftUI

/// Kaynaklar ve lisanslar. Tanzil kullanım şartı gereği kaynak açıkça yazılır ve tanzil.net'e bağlantı verilir
/// (bkz. ContentKit/Resources/CONTENT_LICENSES.md).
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
                    // Tanzil kullanım şartı: kaynak açıkça belirtilmeli ve tanzil.net'e bağlantı verilmeli.
                    link("Arapça metin: Tanzil Project", "https://tanzil.net")
                    source("Türkçe meal", "Kur'an-ı Kerim Meâli, Diyanet İşleri Başkanlığı Yayınları · © Diyanet İşleri Başkanlığı")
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
                    link("Destek ve geri bildirim", "https://github.com/ugurboz/Ilham/issues")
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
