import ContentKit
import SwiftUI

/// Koleksiyonlar ve favori ayet/hadisler: en son eklenen başta, kaydırarak silme ve paylaşma.
struct FavoritesListView: View {
    let items: [ContentItem]
    let favorites: FavoritesModel
    var collections: CollectionsModel?

    var body: some View {
        let rows = favorites.favorites(in: items)
        List {
            if let collections {
                CollectionsSection(items: items, collections: collections, favorites: favorites)
            }
            Section("Favoriler") {
                if rows.isEmpty {
                    Text("Bugün, Keşfet veya Dualar'daki kalbe dokunarak ayet, hadis ve duaları buraya ekleyebilirsiniz.")
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                        .listRowBackground(IlhamColor.listRow)
                }
                ForEach(rows) { favorite in
                    // Satır tam karta açılır: Arapça, koleksiyona ekleme ve görselli paylaşım oradadır.
                    NavigationLink {
                        ContentDetailScreen(item: favorite.item, favorites: favorites, collections: collections)
                    } label: {
                        FavoriteRow(favorite: favorite)
                    }
                    .listRowBackground(IlhamColor.listRow)
                }
                .onDelete { offsets in
                    favorites.remove(atOffsets: offsets, in: rows)
                }
            }
        }
        .scrollContentBackground(.hidden)
    }
}

private struct FavoriteRow: View {
    let favorite: FavoritesModel.Favorite

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            KindChip(kind: favorite.item.kind)
            Text(favorite.item.turkish)
                .font(IlhamTypography.body)
                .fixedSize(horizontal: false, vertical: true)
            Text(favorite.item.reference)
                .font(IlhamTypography.caption)
                .foregroundStyle(IlhamColor.secondaryText)
        }
        .padding(.vertical, 4)
    }
}

#Preview("Favoriler") {
    let model = PreviewSupport.makeModel()
    model.favorites.add("preview-hadith")
    model.favorites.add("preview-verse")
    return FavoritesListView(items: model.contentItems, favorites: model.favorites)
}

/// Favori, koleksiyon ya da arama sonucundan açılan tam kart.
struct ContentDetailScreen: View {
    let item: ContentItem
    var favorites: FavoritesModel?
    var collections: CollectionsModel?

    var body: some View {
        ScrollView {
            ContentCard(item: item, isFavorite: favorites?.isFavorite(item.id) ?? false,
                        onToggleFavorite: { favorites?.toggle(item.id) }, collections: collections)
                .padding()
        }
        .ilhamScreenBackground()
        .navigationTitle(item.reference)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}
