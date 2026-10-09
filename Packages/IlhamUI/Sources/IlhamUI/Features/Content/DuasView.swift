import ContentKit
import SwiftUI

/// Dualar: kategorilere ayrılmış Kur'an duaları ve Peygamber'in (S) duaları. Dokununca tam kart (favori,
/// koleksiyon, paylaşım).
struct DuasView: View {
    let model: AppModel

    private static let library = (try? DuaLibrary.bundled())?.categories ?? []

    var body: some View {
        List {
            ForEach(Self.library) { category in
                Section(category.title) {
                    ForEach(category.items) { item in
                        NavigationLink {
                            ScrollView {
                                ContentCard(item: item, isFavorite: model.favorites.isFavorite(item.id),
                                            onToggleFavorite: { model.favorites.toggle(item.id) },
                                            collections: model.collections)
                                    .padding()
                            }
                            .ilhamScreenBackground()
                            .navigationTitle(item.reference)
                        } label: {
                            DuaRow(item: item)
                        }
                        .listRowBackground(IlhamColor.listRow)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .overlay {
            if Self.library.isEmpty {
                ContentUnavailableView("Dualar yüklenemedi", systemImage: "hands.and.sparkles")
            }
        }
    }
}

private struct DuaRow: View {
    let item: ContentItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if item.kind == .verse, let arabic = item.arabic {
                Text(arabic)
                    .font(.custom(IlhamFonts.arabicName, size: 21, relativeTo: .body))
                    .foregroundStyle(IlhamColor.arabicText)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .environment(\.layoutDirection, .rightToLeft)
            }
            Text(item.turkish)
                .font(IlhamTypography.body)
                .lineLimit(3)
            Text(item.reference)
                .font(IlhamTypography.caption)
                .foregroundStyle(IlhamColor.secondaryText)
        }
        .padding(.vertical, 4)
    }
}
