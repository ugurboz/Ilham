import ContentKit
import SwiftUI

/// Kartın metin gövdesi: Arapça (yalnızca ayetlerde, sağdan sola), Türkçe, kaynak ve (hadislerde) atıf.
struct ContentTextBlock: View {
    let item: ContentItem

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Hadislerin Arapçası kaynakta isnad zinciriyle gelir ve kartı boğar; yalnızca ayetlerde gösterilir.
            if item.kind == .verse, let arabic = item.arabic, !arabic.isEmpty {
                Text(arabic)
                    .font(IlhamTypography.arabic)
                    .foregroundStyle(IlhamColor.arabicText)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .environment(\.layoutDirection, .rightToLeft)
                    .environment(\.locale, Locale(identifier: "ar"))
                    .accessibilityLabel("Arapça metin")
                    .accessibilityValue(arabic)
            }

            Text(item.turkish)
                .font(.title3)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.reference).font(IlhamTypography.bodyEmphasis)
                // Ayetlerin kaynak ve lisans atfı Ayarlar > Kaynaklar ve lisanslar ekranındadır.
                if item.kind != .verse {
                    Text(item.attribution)
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                }
            }
        }
    }
}

/// "Ayet" / "Hadis" rozeti: ayet camgöbeği, hadis altın tonlu (koyu görünümde).
struct KindChip: View {
    let kind: ContentKind

    var body: some View {
        Text(kind.badgeTitle)
            .font(IlhamTypography.caption.weight(.semibold))
            .foregroundStyle(kind == .verse ? IlhamColor.verseChip : IlhamColor.hadithChip)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(kind == .verse ? IlhamColor.verseChipBackground : IlhamColor.hadithChipBackground, in: Capsule())
    }
}

/// Kalp düğmesi (favorilere ekle/çıkar).
struct FavoriteButton: View {
    let isFavorite: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .font(.title3)
                .foregroundStyle(isFavorite ? IlhamColor.danger : IlhamColor.secondaryText)
                .contentTransition(.symbolEffect(.replace))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isFavorite ? "Favorilerden çıkar" : "Favorilere ekle")
        .sensoryFeedback(.selection, trigger: isFavorite)
    }
}

/// Paylaş düğmesi: hazır görsel (motifli kart) ve metin (Türkçe metin ve kaynak).
struct ContentShareButton: View {
    let item: ContentItem

    var body: some View {
        ShareLink(item: ShareCardImage(item: item), message: Text(item.shareText),
                  preview: SharePreview(item.reference, image: Image(systemName: "text.quote"))) {
            Image(systemName: "square.and.arrow.up")
                .font(.title3)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Paylaş")
    }
}
