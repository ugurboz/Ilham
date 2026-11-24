import ContentKit
import SwiftUI

/// Okuma ekranında açılacak yer.
struct ReaderTarget: Hashable {
    let surah: Int
    var verse: Int?
}

/// "Kur'an" sekmesi: Diyanet meali ve Arapça metni; sure listesi, kaldığın yer, yer imleri ve arama.
struct QuranView: View {
    let model: QuranModel
    @State private var path: [ReaderTarget] = Self.initialPath
    @State private var query = ""

    /// Ekran görüntüsü için: `-IlhamQuranSurah 36` (yalnızca DEBUG).
    private static var initialPath: [ReaderTarget] {
        #if DEBUG
        let surah = UserDefaults.standard.integer(forKey: "IlhamQuranSurah")
        if (1...114).contains(surah) { return [ReaderTarget(surah: surah)] }
        #endif
        return []
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let meal = model.meal {
                    list(meal)
                } else if model.loadFailed {
                    ContentUnavailableView("Meal açılamadı", systemImage: "exclamationmark.triangle",
                                           description: Text("Uygulamayı yeniden başlatmayı deneyin."))
                } else {
                    ProgressView()
                }
            }
            .ilhamScreenBackground()
            .navigationTitle("Kur'an-ı Kerim")
            .navigationDestination(for: ReaderTarget.self) { target in
                if let meal = model.meal, meal.surah(target.surah) != nil {
                    SurahReaderView(model: model, meal: meal, target: target)
                }
            }
        }
        .task { await model.load() }
        .onAppear { model.setVisible(true) }
        .onDisappear { model.setVisible(false) }
    }

    private func list(_ meal: QuranMeal) -> some View {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let surahs = trimmed.isEmpty ? meal.surahs : meal.surahs.filter {
            "\($0.number)" == trimmed || QuranSearchText.matches($0.name, trimmed)
        }
        let verseResults = meal.search(trimmed)
        return List {
            Group {
            if trimmed.isEmpty {
                if let last = model.state.lastRead, let surah = meal.surah(last.surah) {
                    Section {
                        NavigationLink(value: ReaderTarget(surah: last.surah, verse: last.verse)) {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Kaldığın yerden devam et").font(.headline)
                                    Text("\(surah.name) sûresi, \(last.verse). ayet")
                                        .font(IlhamTypography.caption)
                                        .foregroundStyle(IlhamColor.secondaryText)
                                }
                            } icon: {
                                Image(systemName: "book.pages").foregroundStyle(IlhamColor.accent)
                            }
                        }
                    }
                }
                if !model.state.bookmarks.isEmpty {
                    Section("Yer imleri") {
                        ForEach(model.state.bookmarks, id: \.position) { bookmark in
                            let position = bookmark.position
                            NavigationLink(value: ReaderTarget(surah: position.surah, verse: position.verse)) {
                                Label("\(meal.surah(position.surah)?.name ?? "") \(position.surah):\(position.verse)", systemImage: "bookmark.fill")
                            }
                            .swipeActions {
                                Button("Sil", role: .destructive) { model.toggleBookmark(surah: position.surah, verse: position.verse) }
                            }
                        }
                    }
                }
            }
            if !surahs.isEmpty {
                Section("Sûreler") {
                    ForEach(surahs) { surah in
                        NavigationLink(value: ReaderTarget(surah: surah.number)) {
                            HStack(spacing: 12) {
                                Text("\(surah.number)")
                                    .font(.callout.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(IlhamColor.accent)
                                    .frame(width: 34)
                                Text(surah.name).font(.body)
                                Spacer()
                                Text("\(surah.verseCount) ayet")
                                    .font(IlhamTypography.caption)
                                    .foregroundStyle(IlhamColor.secondaryText)
                            }
                        }
                    }
                }
            }
            if !verseResults.isEmpty {
                Section("Mealde geçen yerler") {
                    ForEach(verseResults) { result in
                        NavigationLink(value: ReaderTarget(surah: result.surah, verse: result.verse.from)) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(result.surahName) \(result.surah):\(result.verse.label)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(IlhamColor.accent)
                                Text(result.verse.text).font(.subheadline).lineLimit(3)
                            }
                        }
                    }
                }
            }
            Section {
            } footer: {
                Text("Arapça metin ve meal: Diyanet İşleri Başkanlığı.")
            }
            }
            // Satır zemini List'e değil satırlara uygulanmalı (koyu temada sistem grisi çıkıyordu).
            .listRowBackground(IlhamColor.listRow)
        }
        .scrollContentBackground(.hidden)
        .searchable(text: $query, prompt: "Sûre adı, numarası ya da kelime")
    }
}

/// Sûre adlarında Türkçe karakter ve şapka farkı gözetmeyen eşleşme.
enum QuranSearchText {
    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "tr_TR"))
            .replacingOccurrences(of: "ı", with: "i")
    }

    static func matches(_ text: String, _ query: String) -> Bool { fold(text).contains(fold(query)) }
}

/// Bir sûrenin meali; kaldığı yer kaydırdıkça kaydedilir.
struct SurahReaderView: View {
    let model: QuranModel
    let meal: QuranMeal
    @State private var surahNumber: Int
    @State private var position: Int?
    @AppStorage("quranTextSize") private var textSize = 19.0

    init(model: QuranModel, meal: QuranMeal, target: ReaderTarget) {
        self.model = model
        self.meal = meal
        _surahNumber = State(initialValue: target.surah)
        _position = State(initialValue: target.verse.flatMap { meal.surah(target.surah)?.block(containing: $0)?.from })
    }

    private var surah: QuranMeal.Surah { meal.surah(surahNumber) ?? meal.surahs[0] }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                ForEach(surah.verses) { verse in
                    VerseRow(model: model, surah: surah, verse: verse, textSize: textSize, mode: model.state.textMode)
                        .id(verse.from)
                }
                navigationFooter
            }
            .scrollTargetLayout()
            .padding()
        }
        .scrollPosition(id: $position, anchor: .top)
        .safeAreaInset(edge: .top, spacing: 0) {
            Picker("Metin", selection: Binding(get: { model.state.textMode }, set: { model.setTextMode($0) })) {
                ForEach(QuranReadingState.TextMode.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
        }
        .ilhamScreenBackground()
        .navigationTitle("\(surah.name) sûresi")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Yazıyı büyüt", systemImage: "plus.magnifyingglass") { textSize = min(textSize + 2, 32) }
                    Button("Yazıyı küçült", systemImage: "minus.magnifyingglass") { textSize = max(textSize - 2, 14) }
                } label: {
                    Label("Yazı boyutu", systemImage: "textformat.size")
                }
            }
        }
        .onChange(of: position) {
            if let position { model.markRead(surah: surahNumber, verse: position) }
        }
        .onDisappear { model.save() }
    }

    private var navigationFooter: some View {
        HStack {
            if surahNumber > 1, let previous = meal.surah(surahNumber - 1) {
                Button("‹ \(previous.name)") { open(previous.number) }
            }
            Spacer()
            if let next = meal.surah(surahNumber + 1) {
                Button("\(next.name) ›") { open(next.number) }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(.top, 12)
    }

    private func open(_ number: Int) {
        surahNumber = number
        position = 1
        model.markRead(surah: number, verse: 1)
    }
}

private struct VerseRow: View {
    let model: QuranModel
    let surah: QuranMeal.Surah
    let verse: QuranMeal.Verse
    let textSize: Double
    let mode: QuranReadingState.TextMode
    /// Sistem yazı boyutu çarpanı: "AA" ayarı varsayılan boyuttaki (Large) büyüklüktür, Dynamic Type bunun üstüne
    /// uygulanır. Sabit punto büyük yazıda numaralar büyürken ayet metnini 19 pt'de bırakıyordu.
    @ScaledMetric(relativeTo: .body) private var dynamicScale: Double = 1
    private var scaledSize: Double { textSize * dynamicScale }

    private var isBookmarked: Bool { model.isBookmarked(surah: surah.number, verse: verse.from) }
    private var arabic: String? { mode.showsArabic ? verse.arabicText : nil }
    private var showsTurkish: Bool { mode.showsTurkish || arabic == nil }
    private var shareText: String {
        let body = [arabic, showsTurkish ? verse.text : nil].compactMap { $0 }.joined(separator: "\n\n")
        return AppLinks.withShareFooter("\(body)\n— \(surah.name) \(surah.number):\(verse.label), Diyanet İşleri Başkanlığı")
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(spacing: 4) {
                Text(verse.label)
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(IlhamColor.accent)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(IlhamColor.surfaceHighlight, in: Capsule())
                if isBookmarked {
                    Image(systemName: "bookmark.fill").font(.caption2).foregroundStyle(IlhamColor.accent)
                }
            }
            .frame(minWidth: 40)
            VStack(alignment: .leading, spacing: 10) {
                if let arabic {
                    Text(arabic)
                        .font(.custom(IlhamFonts.arabicName, fixedSize: scaledSize * 1.45))
                        .foregroundStyle(IlhamColor.arabicText)
                        .lineSpacing(scaledSize * 0.6)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .environment(\.layoutDirection, .rightToLeft)
                        .environment(\.locale, Locale(identifier: "ar"))
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
                if showsTurkish {
                    Text(verse.text)
                        .font(.system(size: scaledSize, design: .serif))
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
        }
        .contentShape(Rectangle())
        .contextMenu {
            Button(isBookmarked ? "Yer imini kaldır" : "Yer imi ekle", systemImage: isBookmarked ? "bookmark.slash" : "bookmark") {
                model.toggleBookmark(surah: surah.number, verse: verse.from)
            }
            ShareLink(item: shareText) { Label("Paylaş", systemImage: "square.and.arrow.up") }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(showsTurkish ? "\(verse.label). ayet. \(verse.text)" : "\(verse.label). ayet, Arapça metin")
        .accessibilityAction(named: isBookmarked ? "Yer imini kaldır" : "Yer imi ekle") {
            model.toggleBookmark(surah: surah.number, verse: verse.from)
        }
    }
}
