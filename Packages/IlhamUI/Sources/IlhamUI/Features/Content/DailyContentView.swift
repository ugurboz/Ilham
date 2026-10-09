import ContentKit
import SwiftUI

/// Günün İçeriği sekmesi: "Bugün" (günün ayeti ve hadisi), "Keşfet" (tüm içerik, kart kart) ve "Favoriler".
struct DailyContentView: View {
    enum Tab: Hashable {
        case today, browse, favorites
    }

    let model: AppModel
    @State private var tab = Self.initialTab

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Görünüm", selection: $tab) {
                    Text("Bugün").tag(Tab.today)
                    Text("Keşfet").tag(Tab.browse)
                    Text("Kaydettiklerim").tag(Tab.favorites)
                }
                .pickerStyle(.segmented)
                .padding([.horizontal, .top])
                .padding(.bottom, 8)

                switch tab {
                case .today:
                    TodayContentView(model: model)
                case .browse:
                    ContentBrowserView(
                        items: model.contentItems,
                        todayIDs: model.dailySelection(on: Date()).cards.map(\.id),
                        favorites: model.favorites
                    )
                case .favorites:
                    FavoritesListView(items: model.contentItems, favorites: model.favorites, collections: model.collections)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ilhamScreenBackground()
            .navigationTitle("Günün İçeriği")
        }
    }
}

extension DailyContentView {
    /// Ekran görüntüsü/test için: `-IlhamContentTab 1` (Keşfet) başlatma argümanı (yalnızca DEBUG).
    static var initialTab: Tab {
        #if DEBUG
        switch UserDefaults.standard.integer(forKey: "IlhamContentTab") {
        case 1: return .browse
        case 2: return .favorites
        default: return .today
        }
        #else
        return .today
        #endif
    }
}

/// Günün ayeti ve (varsa) hadisi. Seçim tarihe, tercihe ve favorilere bağlı ve deterministiktir.
private struct TodayContentView: View {
    let model: AppModel

    var body: some View {
        if model.contentItems.isEmpty {
            ContentUnavailableView(
                "İçerik hazırlanıyor",
                systemImage: "book.closed",
                description: Text("Günün ayet ve hadisleri yakında burada olacak.")
            )
        } else {
            // Gün dönümünde yeni içeriğe geçmek için dakikalık zaman çizelgesi yeterli.
            TimelineView(.everyMinute) { context in
                let selection = model.dailySelection(on: context.date)
                ScrollView {
                    VStack(spacing: 16) {
                        DailyGoalCard(goal: model.dailyGoal)
                        if let note = selection.fallbackNote {
                            Label(note, systemImage: "info.circle")
                                .font(IlhamTypography.caption)
                                .foregroundStyle(IlhamColor.secondaryText)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        ForEach(selection.cards) { item in
                            ContentCard(
                                item: item,
                                isFavorite: model.favorites.isFavorite(item.id),
                                onToggleFavorite: { model.favorites.toggle(item.id) },
                                collections: model.collections
                            )
                        }
                    }
                    .padding()
                }
            }
        }
    }
}

/// Günün ayeti/hadisi kartı: başlık, metin gövdesi, favori ve paylaş.
struct ContentCard: View {
    let item: ContentItem
    let isFavorite: Bool
    let onToggleFavorite: () -> Void
    var collections: CollectionsModel?

    var body: some View {
        IlhamCard(padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    OverlineText(item.kind.dailyTitle)
                    Spacer()
                    if let collections {
                        CollectionButton(item: item, collections: collections)
                    }
                    FavoriteButton(isFavorite: isFavorite, action: onToggleFavorite)
                }
                ContentTextBlock(item: item)
                HStack {
                    Spacer()
                    ContentShareButton(item: item)
                }
            }
        }
    }
}

#Preview("Günün İçeriği") {
    DailyContentView(model: PreviewSupport.makeModel())
}

#Preview("Boş") {
    DailyContentView(model: PreviewSupport.makeModel(contentItems: []))
}
