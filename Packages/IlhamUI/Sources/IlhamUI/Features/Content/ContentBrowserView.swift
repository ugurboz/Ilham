import ContentKit
import SwiftUI

/// Tüm ayet ve hadisleri tam ekran kartlarla gezme: kaydırma veya önceki/sonraki düğmeleri,
/// tür süzgeci, konum göstergesi, kartın altında favori ve paylaş. Sayfalar tembel oluşturulur.
struct ContentBrowserView: View {
    let favorites: FavoritesModel
    @State private var model: ContentBrowserModel

    init(items: [ContentItem], todayIDs: [String], favorites: FavoritesModel) {
        self.favorites = favorites
        _model = State(initialValue: ContentBrowserModel(items: items, todayIDs: todayIDs))
    }

    var body: some View {
        VStack(spacing: 12) {
            filterBar
            if model.items.isEmpty {
                ContentUnavailableView("İçerik yok", systemImage: "book.closed")
                    .frame(maxHeight: .infinity)
            } else {
                Text(model.positionText)
                    .font(IlhamTypography.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(IlhamColor.secondaryText)
                    .accessibilityLabel(model.positionAccessibilityText)
                pager
                controls
                Text("Kaydırarak gezinin")
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.secondaryText)
                    .accessibilityHidden(true)
            }
        }
        .padding(.bottom, 12)
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            ForEach(ContentBrowserModel.Filter.allCases) { filter in
                FilterChip(title: filter.title, isSelected: model.filter == filter) {
                    withAnimation(.snappy) { model.setFilter(filter) }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal)
    }

    private var pager: some View {
        @Bindable var model = model
        // `.page` stili UICollectionView tabanlıdır: yalnızca görünen ve komşu sayfalar oluşturulur.
        return TabView(selection: $model.selectedID) {
            ForEach(model.items) { item in
                BrowserCard(item: item)
                    .padding(.horizontal)
                    .tag(Optional(item.id))
            }
        }
        #if os(iOS)
        .tabViewStyle(.page(indexDisplayMode: .never))
        #endif
        .id(model.filter) // süzgeç değişince sayfalar baştan kurulsun
        .accessibilityScrollAction { edge in
            switch edge {
            case .leading: model.goPrevious()
            case .trailing: model.goNext()
            default: break
            }
        }
    }

    @ViewBuilder
    private var controls: some View {
        if let item = model.current {
            HStack(spacing: 20) {
                StepButton(systemImage: "chevron.left", label: "Önceki", isEnabled: model.canGoPrevious) {
                    withAnimation { model.goPrevious() }
                }
                Spacer()
                FavoriteButton(isFavorite: favorites.isFavorite(item.id)) { favorites.toggle(item.id) }
                ContentShareButton(item: item)
                Spacer()
                StepButton(systemImage: "chevron.right", label: "Sonraki", isEnabled: model.canGoNext) {
                    withAnimation { model.goNext() }
                }
            }
            .padding(.horizontal, 24)
        }
    }
}

/// Gezinme kartı: tür rozeti ve metin; uzun metinler kart içinde kayar.
private struct BrowserCard: View {
    let item: ContentItem

    var body: some View {
        IlhamCard(padding: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    KindChip(kind: item.kind)
                    ContentTextBlock(item: item)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxHeight: .infinity)
        .accessibilityElement(children: .contain)
    }
}

/// Önceki/sonraki yuvarlak düğmesi.
private struct StepButton: View {
    let systemImage: String
    let label: String
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(IlhamColor.surface, in: Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(IlhamColor.accent)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(label)
    }
}

/// Tür süzgeci kapsülü.
private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(IlhamTypography.caption.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .frame(minHeight: 32)
                .foregroundStyle(isSelected ? IlhamColor.onAccent : IlhamColor.secondaryText)
                .background(isSelected ? IlhamColor.accent : IlhamColor.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityLabel("\(title) süzgeci")
    }
}

#Preview("Keşfet") {
    let model = PreviewSupport.makeModel()
    return ContentBrowserView(items: model.contentItems, todayIDs: ["preview-verse"], favorites: model.favorites)
        .ilhamScreenBackground()
}
