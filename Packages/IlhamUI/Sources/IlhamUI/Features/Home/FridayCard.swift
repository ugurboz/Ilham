import ContentKit
import CoreKit
import PrayerTimesKit
import SwiftUI

/// Cuma kartının içeriği: Cuma günündeki icabet saatini anlatan hadis (veri setinde, Sahîh-i Buhârî).
enum FridayContent {
    static let contentID = "h-bukhari-6400"
    static let shareTitle = "Hayırlı Cumalar"

    static func item(in items: [ContentItem]) -> ContentItem? {
        items.first { $0.id == contentID }
    }

    /// Paylaşım metni: selam, hadis, kaynak ve App Store bağlantısı.
    static func shareText(for item: ContentItem) -> String {
        "\(shareTitle)\n\n\(item.shareText)"
    }
}

/// Cuma günü Bugün ekranındaki kart: Cuma namazı saati (öğle), hadis, "Hayırlı Cumalar" paylaşımı ve haftanın hutbesi.
struct FridayCard: View {
    let status: FridayStatus
    let now: Date
    let item: ContentItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(FridayContent.shareTitle, systemImage: "hands.and.sparkles.fill")
                .font(IlhamTypography.sectionTitle)
                .foregroundStyle(IlhamColor.accent)
            if !status.hasPrayerStarted(at: now) {
                Text("Cuma namazı öğle vaktinde, \(TurkishSuffix.attach(.locative, to: status.prayerTime)).")
                    .font(IlhamTypography.bodyEmphasis)
            }
            if let item {
                Text("\u{201C}\(item.turkish)\u{201D}")
                    .font(IlhamTypography.body)
                Text(item.reference)
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.secondaryText)
            }
            AdaptiveChipStack(spacing: 10) {
                if let item {
                    // Görsel yalnızca paylaş menüsü açılınca çizilir.
                    ShareLink(
                        item: ShareCardImage(item: item, title: FridayContent.shareTitle),
                        message: Text(FridayContent.shareText(for: item)),
                        preview: SharePreview(FridayContent.shareTitle, image: Image(systemName: "hands.and.sparkles"))
                    ) {
                        chip("Paylaş", systemImage: "square.and.arrow.up")
                    }
                }
                Link(destination: AppLinks.fridaySermons) {
                    chip("Hutbeyi oku", systemImage: "book.pages")
                }
                .accessibilityHint("Diyanet'in hutbe sayfası tarayıcıda açılır")
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(IlhamColor.listRow, in: RoundedRectangle(cornerRadius: 16))
    }

    private func chip(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(IlhamTypography.bodyEmphasis)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(IlhamColor.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            .foregroundStyle(IlhamColor.accent)
    }
}
