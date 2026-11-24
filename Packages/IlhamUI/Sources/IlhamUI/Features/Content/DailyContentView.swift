import ContentKit
import SwiftUI

/// İçerik sekmesi: "Bugün" (seri, günün ayeti ve hadisi), "Keşfet" (tüm içerik, kart kart), "Dualar" ve
/// "Kaydettiklerim" (koleksiyonlar ve favoriler); üstte ayet ve hadislerde arama.
struct DailyContentView: View {
    enum Tab: Hashable {
        case today, browse, duas, favorites
    }

    let model: AppModel
    @State private var tab = Self.initialTab
    @State private var query = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Görünüm", selection: $tab) {
                    Text("Bugün").tag(Tab.today)
                    Text("Keşfet").tag(Tab.browse)
                    Text("Dualar").tag(Tab.duas)
                    Text("Kaydettiklerim").tag(Tab.favorites)
                }
                .pickerStyle(.segmented)
                .padding([.horizontal, .top])
                .padding(.bottom, 8)

                if !query.trimmingCharacters(in: .whitespaces).isEmpty {
                    ContentSearchResults(query: query, model: model)
                } else {
                    switch tab {
                    case .today:
                        TodayContentView(model: model)
                    case .browse:
                        ContentBrowserView(
                            items: model.contentItems,
                            todayIDs: model.dailySelection(on: Date()).cards.map(\.id),
                            favorites: model.favorites
                        )
                    case .duas:
                        DuasView(model: model)
                    case .favorites:
                        // Dualar da kaydedilebilir: favoriler ve koleksiyonlar tüm içerikle (ayet + hadis + dua) eşlenir.
                        FavoritesListView(items: ContentCorpus.all(model.contentItems), favorites: model.favorites,
                                          collections: model.collections)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ilhamScreenBackground()
            .navigationTitle("İçerik")
            .searchable(text: $query, prompt: "Ayet ve hadislerde ara")
        }
    }
}

extension DailyContentView {
    /// Ekran görüntüsü/test için: `-IlhamContentTab 1` (Keşfet) başlatma argümanı (yalnızca DEBUG).
    static var initialTab: Tab {
        #if DEBUG
        switch UserDefaults.standard.integer(forKey: "IlhamContentTab") {
        case 1: return .browse
        case 2: return .duas
        case 3: return .favorites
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
                                collections: model.collections,
                                readMark: model.dailyGoal.readMark(for: item.kind)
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
    struct ReadMark {
        let isDone: Bool
        let toggle: () -> Void
    }

    let item: ContentItem
    let isFavorite: Bool
    let onToggleFavorite: () -> Void
    var collections: CollectionsModel?
    /// Yalnızca günün kartlarında: günlük hedefe "okudum" işareti.
    var readMark: ReadMark?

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
                    if let readMark {
                        ReadMarkButton(isDone: readMark.isDone, action: readMark.toggle)
                    }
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

/// Aranabilir ve kaydedilebilir tüm içerik: günün içeriği (ayet + hadis) ve dualar, aynı kayıt bir kez.
enum ContentCorpus {
    private static let duaItems = (try? DuaLibrary.bundled())?.categories.flatMap(\.items) ?? []

    static func all(_ items: [ContentItem]) -> [ContentItem] {
        let ids = Set(items.map(\.id))
        return items + duaItems.filter { !ids.contains($0.id) }
    }
}

/// Arama sonuçları: ayetlerde Arapça ve Türkçe yan yana; dokununca tam kart.
private struct ContentSearchResults: View {
    let query: String
    let model: AppModel

    var body: some View {
        let results = ContentSearch.search(query, in: ContentCorpus.all(model.contentItems))
        List(results) { item in
            NavigationLink {
                ScrollView {
                    ContentCard(item: item, isFavorite: model.favorites.isFavorite(item.id),
                                onToggleFavorite: { model.favorites.toggle(item.id) }, collections: model.collections)
                        .padding()
                }
                .ilhamScreenBackground()
                .navigationTitle(item.reference)
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        KindChip(kind: item.kind)
                        Spacer()
                        Text(item.reference)
                            .font(IlhamTypography.caption)
                            .foregroundStyle(IlhamColor.secondaryText)
                    }
                    if item.kind == .verse, let arabic = item.arabic {
                        Text(arabic)
                            .font(.custom(IlhamFonts.arabicName, size: 20, relativeTo: .body))
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .environment(\.layoutDirection, .rightToLeft)
                    }
                    Text(item.turkish)
                        .font(IlhamTypography.body)
                        .lineLimit(3)
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(IlhamColor.listRow)
        }
        .scrollContentBackground(.hidden)
        .overlay {
            if results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
    }
}
