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
                CollectionsSection(items: items, collections: collections)
            }
            Section("Favoriler") {
                if rows.isEmpty {
                    Text("Bugün, Keşfet veya Dualar'daki kalbe dokunarak ayet, hadis ve duaları buraya ekleyebilirsiniz.")
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                        .listRowBackground(IlhamColor.listRow)
                }
                ForEach(rows) { favorite in
                    FavoriteRow(favorite: favorite)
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
            HStack {
                KindChip(kind: favorite.item.kind)
                Spacer()
                ShareLink(item: favorite.item.shareText) {
                    Image(systemName: "square.and.arrow.up")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Paylaş")
            }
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
