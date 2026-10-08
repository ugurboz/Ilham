import ContentKit
import SwiftUI

/// Favori ayet ve hadisler: en son eklenen başta, kaydırarak silme ve paylaşma.
struct FavoritesListView: View {
    let items: [ContentItem]
    let favorites: FavoritesModel

    var body: some View {
        let rows = favorites.favorites(in: items)
        if rows.isEmpty {
            ContentUnavailableView(
                "Henüz favori yok",
                systemImage: "heart",
                description: Text("Bugün veya Keşfet sekmesindeki kalbe dokunarak ayet ve hadisleri buraya ekleyebilirsiniz.")
            )
        } else {
            List {
                ForEach(rows) { favorite in
                    FavoriteRow(favorite: favorite)
                        .listRowBackground(IlhamColor.listRow)
                }
                .onDelete { offsets in
                    favorites.remove(atOffsets: offsets, in: rows)
                }
            }
            .scrollContentBackground(.hidden)
        }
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
