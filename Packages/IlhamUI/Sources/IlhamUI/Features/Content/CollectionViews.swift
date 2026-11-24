import ContentKit
import SwiftUI

/// Kart üzerindeki "Koleksiyona ekle" düğmesi: koleksiyonları işaretli liste olarak açar, yenisini oluşturur.
struct CollectionButton: View {
    let item: ContentItem
    let collections: CollectionsModel
    @State private var isNamePromptPresented = false
    @State private var newName = ""

    var body: some View {
        Menu {
            ForEach(collections.collections) { collection in
                Button {
                    collections.toggle(item.id, in: collection.id)
                } label: {
                    if collections.contains(item.id, in: collection.id) {
                        Label(collection.name, systemImage: "checkmark")
                    } else {
                        Text(collection.name)
                    }
                }
            }
            Divider()
            Button {
                newName = ""
                isNamePromptPresented = true
            } label: {
                Label("Yeni koleksiyon…", systemImage: "folder.badge.plus")
            }
        } label: {
            Image(systemName: collections.isInAnyCollection(item.id) ? "folder.fill" : "folder")
                .font(.title3)
                .foregroundStyle(collections.isInAnyCollection(item.id) ? IlhamColor.accent : IlhamColor.secondaryText)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Koleksiyona ekle")
        .alert("Yeni koleksiyon", isPresented: $isNamePromptPresented) {
            TextField("Ad (ör. Sabır)", text: $newName)
            Button("Oluştur") { collections.create(named: newName, with: item.id) }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Bu içerik yeni koleksiyona eklenecek.")
        }
    }
}

/// Favoriler ekranının üstündeki koleksiyon listesi.
struct CollectionsSection: View {
    let items: [ContentItem]
    let collections: CollectionsModel
    var favorites: FavoritesModel?
    @State private var isNamePromptPresented = false
    @State private var newName = ""

    var body: some View {
        Section {
            ForEach(collections.collections) { collection in
                NavigationLink {
                    CollectionDetailView(collectionID: collection.id, items: items, collections: collections, favorites: favorites)
                } label: {
                    LabeledContent {
                        Text("\(collections.items(of: collection.id, in: items).count)")
                    } label: {
                        Label(collection.name, systemImage: "folder")
                    }
                }
                .listRowBackground(IlhamColor.listRow)
            }
            .onDelete { offsets in
                offsets.map { collections.collections[$0].id }.forEach(collections.delete)
            }
            Button {
                newName = ""
                isNamePromptPresented = true
            } label: {
                Label("Yeni koleksiyon", systemImage: "folder.badge.plus")
            }
            .listRowBackground(IlhamColor.listRow)
        } header: {
            Text("Koleksiyonlar")
        } footer: {
            if collections.collections.isEmpty {
                Text("Ayet ve hadisleri kartlardaki klasör düğmesiyle \"Sabır\", \"Dua\" gibi listelere ayırabilirsiniz.")
            }
        }
        .alert("Yeni koleksiyon", isPresented: $isNamePromptPresented) {
            TextField("Ad (ör. Sabır)", text: $newName)
            Button("Oluştur") { collections.create(named: newName) }
            Button("Vazgeç", role: .cancel) {}
        }
    }
}

/// Bir koleksiyonun içeriği: kaydırarak çıkarma, yeniden adlandırma.
struct CollectionDetailView: View {
    let collectionID: String
    let items: [ContentItem]
    let collections: CollectionsModel
    var favorites: FavoritesModel?
    @State private var isRenamePresented = false
    @State private var newName = ""

    var body: some View {
        let rows = collections.items(of: collectionID, in: items)
        let name = collections.collections.first { $0.id == collectionID }?.name ?? ""
        List {
            ForEach(rows) { item in
                NavigationLink {
                    ContentDetailScreen(item: item, favorites: favorites, collections: collections)
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        KindChip(kind: item.kind)
                        Text(item.turkish)
                            .font(IlhamTypography.body)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(item.reference)
                            .font(IlhamTypography.caption)
                            .foregroundStyle(IlhamColor.secondaryText)
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(IlhamColor.listRow)
            }
            .onDelete { offsets in
                collections.remove(offsets.map { rows[$0].id }, from: collectionID)
            }
        }
        .scrollContentBackground(.hidden)
        .ilhamScreenBackground()
        .overlay {
            if rows.isEmpty {
                ContentUnavailableView("Koleksiyon boş", systemImage: "folder",
                                       description: Text("Kartlardaki klasör düğmesiyle içerik ekleyebilirsiniz."))
            }
        }
        .navigationTitle(name)
        .toolbar {
            Button("Yeniden adlandır") {
                newName = name
                isRenamePresented = true
            }
        }
        .alert("Yeniden adlandır", isPresented: $isRenamePresented) {
            TextField("Ad", text: $newName)
            Button("Kaydet") { collections.rename(collectionID, to: newName) }
            Button("Vazgeç", role: .cancel) {}
        }
    }
}
