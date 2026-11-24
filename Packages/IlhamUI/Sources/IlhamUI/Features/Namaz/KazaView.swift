import CoreKit
import SwiftUI

private let turkish = Locale(identifier: "tr_TR")
private func number(_ value: Int) -> String { value.formatted(.number.locale(turkish)) }
private func longDate(_ date: Date) -> String {
    date.formatted(Date.FormatStyle(locale: turkish).month(.wide).year())
}

/// Kaza takibi: vakit sayaçları, bugün kılınanlar, plan ve oruç.
struct KazaView: View {
    let model: KazaModel
    @State private var isSetupPresented = false
    @State private var isPlanPresented = false

    var body: some View {
        Group {
            if model.state.isSetUp {
                content
            } else {
                ContentUnavailableView {
                    Label("Kaza takibi", systemImage: "calendar.badge.clock")
                } description: {
                    Text("Kılamadığınız namaz ve oruçları hesaplayıp kıldıkça düşelim. Veriler yalnızca bu cihazda tutulur.")
                } actions: {
                    Button("Başla") { isSetupPresented = true }
                        .buttonStyle(.borderedProminent)
                }
                .ilhamScreenBackground()
            }
        }
        .navigationTitle("Kaza")
        .toolbar {
            if model.state.isSetUp {
                ToolbarItem(placement: .primaryAction) {
                    Button("Düzenle") { isSetupPresented = true }
                }
            }
        }
        .sheet(isPresented: $isSetupPresented) { KazaSetupView(model: model) }
        .sheet(isPresented: $isPlanPresented) { KazaPlanView(model: model) }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 14) {
                summary
                IlhamCard(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(KazaState.Vakit.allCases, id: \.self) { vakit in
                            if model.state.remaining[vakit] != nil || model.todayCount(vakit) > 0 {
                                KazaRow(title: vakit.title, note: vakit.note, remaining: model.state.remaining[vakit] ?? 0,
                                        today: model.todayCount(vakit), buttonTitle: "Kıldım") { model.pray(vakit) }
                                Divider().padding(.leading, 16)
                            }
                        }
                        KazaRow(title: "Oruç", note: "gün", remaining: model.state.remainingFasts, today: model.todayFasts,
                                buttonTitle: "Tuttum") { model.fasted() }
                    }
                }
                HStack(spacing: 10) {
                    Button("Geri al", systemImage: "arrow.uturn.backward") { model.undo() }
                        .disabled(model.state.lastAction == nil)
                    Button("Planla", systemImage: "calendar") { isPlanPresented = true }
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                Text("Sayılar vakit adedidir, rekat değil. Hesap tahminîdir; kesin bilgi için müftülüğe danışabilirsiniz.")
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding()
        }
        .ilhamScreenBackground()
        .sensoryFeedback(.increase, trigger: model.todayTotal)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("TOPLAM KALAN")
                .font(IlhamTypography.overline)
                .tracking(1.2)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(number(model.totalRemaining))
                    .font(IlhamTypography.hero(size: 40))
                Text("vakit")
            }
            Text("Bugün \(model.todayTotal) kaza kıldınız")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))
            if let date = model.finishDate(perDay: model.state.perVakitPerDay) {
                Text("Her vakitte \(model.state.perVakitPerDay) kaza ile \(TurkishSuffix.attach(.locative, to: longDate(date))) biter.")
                    .font(IlhamTypography.caption)
            }
            if let last = model.state.lastActionAt {
                Text("Son işlem: \(last.formatted(Date.FormatStyle(locale: turkish).day().month().hour().minute()))")
                    .font(IlhamTypography.caption)
                    .opacity(0.85)
            }
        }
        .foregroundStyle(.white)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [IlhamColor.heroGradientStart, IlhamColor.heroGradientEnd],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct KazaRow: View {
    let title: String
    let note: String
    let remaining: Int
    let today: Int
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(note).font(IlhamTypography.caption).foregroundStyle(IlhamColor.secondaryText)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(number(remaining)).font(.headline.monospacedDigit())
                Text("bugün \(today)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(today > 0 ? IlhamColor.accent : IlhamColor.secondaryText)
            }
            Button(buttonTitle, action: action)
                .buttonStyle(.bordered)
                .disabled(remaining == 0)
                .accessibilityLabel("\(title) kazası: \(buttonTitle)")
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 62)
        .accessibilityElement(children: .contain)
    }
}

/// Plan: her vakitte günde kaç kaza kılınırsa ne zaman biter.
private struct KazaPlanView: View {
    let model: KazaModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(1...5, id: \.self) { perDay in
                        Button {
                            model.setPlan(perVakitPerDay: perDay)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Her vakitte \(perDay) kaza").foregroundStyle(.primary)
                                    if let date = model.finishDate(perDay: perDay) {
                                        Text("\(duration(perDay)) · \(longDate(date))")
                                            .font(IlhamTypography.caption)
                                            .foregroundStyle(IlhamColor.secondaryText)
                                    }
                                }
                                Spacer()
                                if model.state.perVakitPerDay == perDay {
                                    Image(systemName: "checkmark").foregroundStyle(IlhamColor.accent)
                                }
                            }
                        }
                    }
                } footer: {
                    Text("Süre, en çok kazası kalan vakte göre hesaplanır. Vitir, yatsıyla birlikte kılınır.")
                }
                .listRowBackground(IlhamColor.listRow)
            }
            .scrollContentBackground(.hidden)
            .ilhamScreenBackground()
            .navigationTitle("Plan")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Kapat") { dismiss() } } }
        }
    }

    private func duration(_ perDay: Int) -> String {
        let days = KazaEstimator.daysToFinish(remaining: model.state.remaining, perDay: perDay)
        let years = days / 365, months = (days % 365) / 30
        if years > 0 { return months > 0 ? "\(years) yıl \(months) ay" : "\(years) yıl" }
        return months > 0 ? "\(months) ay" : "\(days) gün"
    }
}

/// Kurulum: tarihlerden tahmin, sonra elle düzeltme.
struct KazaSetupView: View {
    let model: KazaModel
    @Environment(\.dismiss) private var dismiss

    @State private var birth = Calendar.current.date(byAdding: .year, value: -25, to: Date()) ?? Date()
    @State private var customPuberty = false
    @State private var puberty = Calendar.current.date(byAdding: .year, value: -10, to: Date()) ?? Date()
    @State private var start = Date()
    @State private var isFemale = false
    @State private var periodDays = 6
    @State private var includesVitir = true
    @State private var counts: [KazaState.Vakit: Int] = [:]
    @State private var fasts = 0
    @State private var missedByYear: [Int: Int] = [:]
    @State private var isResetConfirmPresented = false
    /// Düzenleme açıldığında ekrana konan bilgiler; bunlar değişmedikçe kayıtlı sayılar korunur.
    @State private var loadedInput: KazaState.SetupInput?
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Group {
                Section {
                    Picker("Cinsiyet", selection: $isFemale) {
                        Text("Erkek").tag(false)
                        Text("Kadın").tag(true)
                    }
                    .pickerStyle(.segmented)
                    DatePicker("Doğum tarihi", selection: $birth, in: ...Date(), displayedComponents: .date)
                    Toggle("Buluğ tarihini kendim gireceğim", isOn: $customPuberty)
                    if customPuberty {
                        DatePicker("Buluğ tarihi", selection: $puberty, in: pubertyRange, displayedComponents: .date)
                    } else {
                        LabeledContent("Buluğ tarihi", value: effectivePuberty.formatted(Date.FormatStyle(locale: Locale(identifier: "tr_TR")).day().month(.wide).year()))
                    }
                    DatePicker("Namaza başladığım tarih", selection: $start, in: min(effectivePuberty, Date())...Date(), displayedComponents: .date)
                } footer: {
                    Text("Diyanet İslam İlmihali'ne göre ergenlik erkeklerde 12–15, kızlarda 9–15 yaş arasında olur; "
                        + "15 yaşını bitiren, belirti görülmese de ergen sayılır. Bu yüzden buluğ tarihi doğumdan 15 yıl "
                        + "sonrası alınır. Belirtiler daha erken başladıysa tarihi kendiniz girebilirsiniz.")
                }
                Section {
                    if isFemale {
                        Stepper("Ayda ortalama özel gün: \(periodDays)", value: $periodDays, in: 0...15)
                    }
                    Toggle("Vitir (Hanefî)", isOn: $includesVitir)
                } footer: {
                    Text(isFemale ? "Özel günlerin namazı kaza edilmez, orucu kaza edilir." : "Hanefî mezhebinde vitir vaciptir ve kazası gerekir.")
                }
                Section {
                    ForEach(KazaState.Vakit.allCases.filter { includesVitir || $0 != .vitir }, id: \.self) { vakit in
                        CountField(title: vakit.title, value: binding(vakit), focus: $isFieldFocused)
                    }
                    CountField(title: "Oruç (gün)", value: $fasts, focus: $isFieldFocused)
                        .disabled(!missedByYear.isEmpty)
                    NavigationLink {
                        RamadanFastsView(years: KazaEstimator.ramadans(after: effectivePuberty, until: Date()), missedByYear: $missedByYear)
                    } label: {
                        LabeledContent("Ramazan'lara göre gir", value: missedByYear.isEmpty ? "tahmin" : "\(missedByYear.values.reduce(0, +)) gün")
                    }
                } header: {
                    Text("Hesaplanan · düzeltebilirsiniz")
                } footer: {
                    if model.state.isSetUp, completedTotal > 0 {
                        Text("Şimdiye kadar kıldığınız \(completedTotal) kaza, tarihleri değiştirdiğinizde hesaptan düşülür.")
                    }
                }
                if model.state.isSetUp {
                    Section {
                        Button("Kaza takibini sıfırla", role: .destructive) { isResetConfirmPresented = true }
                    } footer: {
                        Text("Bütün sayılar, girdiğiniz tarihler ve geçmiş silinir; baştan hesaplayabilirsiniz.")
                    }
                }
                }
                .listRowBackground(IlhamColor.listRow)
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .ilhamScreenBackground()
            .navigationTitle("Kaza hesabı")
            .toolbar {
                // Sayı klavyesinin "Bitti" tuşu yok; alttaki satırları kapatıyordu.
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Bitti") { isFieldFocused = false }
                }
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        var final = counts
                        if !includesVitir { final[.vitir] = nil }
                        model.setUp(perVakit: final, fasts: fasts, missedFastsByYear: missedByYear, input: currentInput)
                        dismiss()
                    }
                }
            }
            .confirmationDialog("Kaza takibi sıfırlansın mı?", isPresented: $isResetConfirmPresented,
                                titleVisibility: .visible) {
                Button("Sıfırla", role: .destructive) {
                    model.reset()
                    dismiss()
                }
            } message: {
                Text("Bu işlem geri alınamaz.")
            }
            .onAppear(perform: load)
            .onChange(of: [birth, puberty, start]) { recalculate() }
            .onChange(of: missedByYear) { recalculate() }
            .onChange(of: customPuberty) {
                if customPuberty { puberty = effectivePuberty }
                recalculate()
            }
            .onChange(of: isFemale) { recalculate() }
            .onChange(of: periodDays) { recalculate() }
            .onChange(of: includesVitir) { recalculate() }
        }
    }

    private var pubertyRange: ClosedRange<Date> {
        KazaEstimator.pubertyRange(birth: birth, isFemale: isFemale, now: Date())
    }

    private var effectivePuberty: Date {
        let range = pubertyRange
        return customPuberty ? min(max(puberty, range.lowerBound), range.upperBound) : KazaEstimator.pubertyDate(birth: birth)
    }

    private func binding(_ vakit: KazaState.Vakit) -> Binding<Int> {
        Binding(get: { counts[vakit] ?? 0 }, set: { counts[vakit] = max(0, $0) })
    }

    private var currentInput: KazaState.SetupInput {
        KazaState.SetupInput(birth: birth, customPuberty: customPuberty ? effectivePuberty : nil, start: start,
                             isFemale: isFemale, periodDaysPerMonth: periodDays, includesVitir: includesVitir)
    }

    private var completedTotal: Int {
        model.state.completed.values.reduce(0, +) + model.state.completedFasts
    }

    private func load() {
        guard model.state.isSetUp else { return recalculate() }
        var input = model.state.setupInput ?? currentInput
        if model.state.setupInput == nil { input.includesVitir = model.state.remaining[.vitir] != nil }
        birth = input.birth
        customPuberty = input.customPuberty != nil
        if let custom = input.customPuberty { puberty = custom }
        start = input.start
        isFemale = input.isFemale
        periodDays = input.periodDaysPerMonth
        includesVitir = input.includesVitir
        loadedInput = input
        restoreSaved()
    }

    private func restoreSaved() {
        counts = model.state.remaining
        fasts = model.state.remainingFasts
        missedByYear = model.state.missedFastsByYear
    }

    /// Bilgiler kayıtlı olanla aynıysa kayıtlı (elle düzeltilmiş olabilir) sayılar korunur. Değiştiyse yeniden
    /// hesaplanır ve kurulumdan beri kılınan kazalar düşülür; Ramazan'da "tutamadım" denilen günler eklenir.
    private func recalculate() {
        if model.state.isSetUp, let loadedInput, loadedInput == currentInput,
           missedByYear == model.state.missedFastsByYear {
            return restoreSaved()
        }
        let result = KazaEstimator.estimate(.init(puberty: effectivePuberty, start: start, isFemale: isFemale,
                                                   periodDaysPerMonth: periodDays, includesVitir: includesVitir))
        let done = model.state.isSetUp ? model.state.completed : [:]
        var values: [KazaState.Vakit: Int] = [:]
        for vakit in KazaState.Vakit.allCases where includesVitir || vakit != .vitir {
            values[vakit] = max(0, result.perVakit - (done[vakit] ?? 0))
        }
        counts = values
        let owed = missedByYear.isEmpty ? result.fasts : missedByYear.values.reduce(0, +)
        let fastsDone = model.state.isSetUp ? model.state.completedFasts : 0
        let missedSince = model.state.isSetUp ? model.state.missedRamadanDays.count : 0
        fasts = max(0, owed + missedSince - fastsDone)
    }
}

private struct CountField: View {
    let title: String
    @Binding var value: Int
    var focus: FocusState<Bool>.Binding

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField(title, value: $value, format: .number)
                .focused(focus)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 120)
                #if os(iOS)
                .keyboardType(.numberPad)
                #endif
        }
    }
}

/// Her Ramazan için tutulamayan gün sayısı. Toplam, kaza orucu olarak kaydedilir.
private struct RamadanFastsView: View {
    let years: [KazaEstimator.RamadanYear]
    @Binding var missedByYear: [Int: Int]

    var body: some View {
        List {
            Section {
                ForEach(years.reversed(), id: \.hijriYear) { year in
                    Stepper(value: binding(year.hijriYear), in: 0...30) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(year.start.formatted(.dateTime.year().locale(Locale(identifier: "tr_TR")))) Ramazanı")
                            Text("Hicri \(year.hijriYear) · \(missedByYear[year.hijriYear] ?? 0) gün tutulamadı")
                                .font(IlhamTypography.caption)
                                .foregroundStyle(IlhamColor.secondaryText)
                        }
                    }
                }
            } header: {
                Text("Toplam \(missedByYear.values.reduce(0, +)) gün")
            } footer: {
                Text(years.isEmpty
                     ? "Buluğ tarihinden sonra tamamlanmış bir Ramazan yok."
                     : "Her Ramazan için tutamadığınız gün sayısını girin. Özel günlerde tutulamayan oruçlar da kaza edilir.")
            }
            .listRowBackground(IlhamColor.listRow)
            if !years.isEmpty {
                Section {
                    Button("Hepsini 30 gün yap") {
                        missedByYear = Dictionary(uniqueKeysWithValues: years.map { ($0.hijriYear, 30) })
                    }
                    Button("Listeyi temizle (tahmine dön)", role: .destructive) { missedByYear = [:] }
                }
                .listRowBackground(IlhamColor.listRow)
            }
        }
        .scrollContentBackground(.hidden)
        .ilhamScreenBackground()
        .navigationTitle("Ramazan'lar")
    }

    private func binding(_ year: Int) -> Binding<Int> {
        Binding(get: { missedByYear[year] ?? 0 }, set: { missedByYear[year] = $0 })
    }
}
