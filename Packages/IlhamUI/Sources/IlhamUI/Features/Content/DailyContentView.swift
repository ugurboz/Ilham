import ContentKit
import SwiftUI

/// Günün İçeriği sekmesi: "Bugün" (günün ayeti ve hadisi) ve "Favoriler".
struct DailyContentView: View {
    enum Tab: Hashable {
        case today, favorites
    }

    let model: AppModel
    @State private var tab = Tab.today

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Görünüm", selection: $tab) {
                    Text("Bugün").tag(Tab.today)
                    Text("Favoriler").tag(Tab.favorites)
                }
                .pickerStyle(.segmented)
                .padding([.horizontal, .top])
                .padding(.bottom, 8)

                switch tab {
                case .today:
                    TodayContentView(items: model.contentItems, favorites: model.favorites)
                case .favorites:
                    FavoritesListView(items: model.contentItems, favorites: model.favorites)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(IlhamColor.background.ignoresSafeArea())
            .navigationTitle("Günün İçeriği")
        }
    }
}

/// Günün ayeti ve (varsa) hadisi. Seçim tarihe bağlı ve deterministiktir.
private struct TodayContentView: View {
    let items: [ContentItem]
    let favorites: FavoritesModel

    var body: some View {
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
                        ForEach(DailyContentSelection(items: items, date: context.date).cards) { item in
                            ContentCard(
                                item: item,
                                isFavorite: favorites.isFavorite(item.id),
                                onToggleFavorite: { favorites.toggle(item.id) }
                            )
                        }
                    }
                    .padding()
                }
            }
        }
    }
}

/// Günün ayeti/hadisi kartı: Arapça (sağdan sola), Türkçe, kaynak, atıf, favori ve paylaş.
struct ContentCard: View {
    let item: ContentItem
    let isFavorite: Bool
    let onToggleFavorite: () -> Void

    var body: some View {
        IlhamCard(padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    OverlineText(item.kind.dailyTitle)
                    Spacer()
                    FavoriteButton(isFavorite: isFavorite, action: onToggleFavorite)
                }

                // Hadislerin Arapçası kaynakta isnad zinciriyle gelir ve kartı boğar; yalnızca ayetlerde gösterilir.
                if item.kind == .verse, let arabic = item.arabic, !arabic.isEmpty {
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
                    ShareLink(item: item.shareText) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Paylaş")
                }
            }
        }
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
                .foregroundStyle(isFavorite ? IlhamColor.danger : .secondary)
                .contentTransition(.symbolEffect(.replace))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isFavorite ? "Favorilerden çıkar" : "Favorilere ekle")
        .sensoryFeedback(.selection, trigger: isFavorite)
    }
}

#Preview("Günün İçeriği") {
    DailyContentView(model: PreviewSupport.makeModel())
}

#Preview("Boş") {
    DailyContentView(model: PreviewSupport.makeModel(contentItems: []))
}
