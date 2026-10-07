import ContentKit
import SwiftUI

/// Günün ayeti ve hadisi. Seçim tarihe bağlı ve deterministiktir (widget ile aynı sonuç).
struct DailyContentView: View {
    let items: [ContentItem]
    private let picker = DailyContentPicker()

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty {
                    ContentUnavailableView(
                        "İçerik hazırlanıyor",
                        systemImage: "book.closed",
                        description: Text("Günün ayet ve hadisleri yakında burada olacak.")
                    )
                } else {
                    // Gün dönümünde yeni içeriğe geçmek için dakikalık zaman çizelgesi yeterli.
                    TimelineView(.everyMinute) { context in
                        ScrollView {
                            VStack(spacing: 16) {
                                ForEach(picks(on: context.date)) { item in
                                    ContentCard(item: item)
                                }
                            }
                            .padding()
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(IlhamColor.background.ignoresSafeArea())
            .navigationTitle("Günün İçeriği")
        }
    }

    /// Her tür için ayrı seçim: önce ayet, sonra hadis.
    private func picks(on date: Date) -> [ContentItem] {
        [ContentKind.verse, .hadith].compactMap { kind in
            picker.pick(from: items.filter { $0.kind == kind }, on: date)
        }
    }
}

private struct ContentCard: View {
    let item: ContentItem

    var body: some View {
        IlhamCard(padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                OverlineText(item.kind == .verse ? "Günün Ayeti" : "Günün Hadisi")

                if let arabic = item.arabic, !arabic.isEmpty {
                    Text(arabic)
                        .font(IlhamTypography.arabic)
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

                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.reference).font(IlhamTypography.bodyEmphasis)
                        Text(item.attribution)
                            .font(IlhamTypography.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    ShareLink(item: "\(item.turkish)\n— \(item.reference)") {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Paylaş")
                }
            }
        }
    }
}

#Preview("Günün İçeriği") {
    DailyContentView(items: PreviewSupport.sampleContent)
}

#Preview("Boş") {
    DailyContentView(items: [])
}
