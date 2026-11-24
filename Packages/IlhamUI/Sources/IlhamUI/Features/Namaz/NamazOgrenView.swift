import SwiftUI

/// Namaz öğren: abdest ve bütün namazların adım adım, figürlü anlatımı (Diyanet İslam İlmihali'ne göre).
struct NamazOgrenView: View {
    @State private var selected: PrayerGuide? = Self.initialGuide

    var body: some View {
        List {
            Group {
            Section {
                NavigationLink {
                    AbdestView()
                } label: {
                    GuideRow(title: "Abdest", subtitle: "Abdestin alınışı ve farzları", systemImage: "drop")
                }
                NavigationLink {
                    CleansingStepsView(title: "Teyemmüm", steps: TeyemmumGuide.steps, footer: TeyemmumGuide.footer)
                } label: {
                    GuideRow(title: "Teyemmüm", subtitle: "Su bulunmadığında", systemImage: "hand.raised")
                }
            } header: {
                Text("Temizlik")
            }
            Section {
                ForEach(NamazGuide.all) { guide in
                    Button {
                        selected = guide
                    } label: {
                        GuideRow(title: guide.title, subtitle: guide.summary, systemImage: "figure.stand")
                    }
                    .foregroundStyle(.primary)
                }
            } header: {
                Text("Namazlar")
            }
            Section {
                ForEach(NamazGuide.others) { guide in
                    Button {
                        selected = guide
                    } label: {
                        GuideRow(title: guide.title, subtitle: guide.id == "cenaze" ? "Ayakta, dört tekbir" : "Yanılınca namazın sonunda",
                                 systemImage: guide.id == "cenaze" ? "person.3" : "arrow.uturn.down")
                    }
                    .foregroundStyle(.primary)
                }
            } header: {
                Text("Diğer")
            } footer: {
                Text("Kılınışlar Diyanet İşleri Başkanlığı İslam İlmihali'ne (Hanefî) göredir. Rehberde kadın ve erkek duruşları ayrı gösterilir.")
            }
            }
            // Satır zemini List'e değil satırlara uygulanmalı (koyu temada sistem grisi çıkıyordu).
            .listRowBackground(IlhamColor.listRow)
        }
        .scrollContentBackground(.hidden)
        .ilhamScreenBackground()
        .navigationTitle("Namaz öğren")
        .navigationDestination(item: $selected) { PrayerGuideView(guide: $0) }
    }

    /// Ekran görüntüsü için: `-IlhamGuide sabah` (yalnızca DEBUG).
    private static var initialGuide: PrayerGuide? {
        #if DEBUG
        if let id = UserDefaults.standard.string(forKey: "IlhamGuide") { return (NamazGuide.all + NamazGuide.others).first { $0.id == id } }
        #endif
        return nil
    }
}

private struct GuideRow: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(IlhamColor.accent)
                .frame(width: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle).font(IlhamTypography.caption).foregroundStyle(IlhamColor.secondaryText)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

/// Bir namazın bölümleri (sünnet/farz) ve her hareketin figürle gösterimi.
struct PrayerGuideView: View {
    let guide: PrayerGuide
    @State private var unitIndex = 0
    @State private var stepIndex = 0
    @AppStorage("namazGuideFemale") private var isFemale = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var unit: PrayerUnit { guide.units[min(unitIndex, guide.units.count - 1)] }
    private var steps: [GuideStep] { unit.steps(isFemale: isFemale) }
    private var step: GuideStep { steps[min(stepIndex, steps.count - 1)] }

    var body: some View {
        VStack(spacing: 0) {
            if guide.units.count > 1 {
                Picker("Bölüm", selection: $unitIndex) {
                    ForEach(Array(guide.units.enumerated()), id: \.offset) { index, unit in
                        Text("\(unit.title) · \(unit.rekats)").tag(index)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 8)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    figureCard
                    VStack(alignment: .leading, spacing: 6) {
                        Text(step.title).font(IlhamTypography.sectionTitle)
                        Text(step.body).font(.body).fixedSize(horizontal: false, vertical: true)
                    }
                    if !step.reads.isEmpty {
                        IlhamCard(padding: 0) {
                            VStack(spacing: 0) {
                                ForEach(Array(step.reads.enumerated()), id: \.offset) { index, read in
                                    if index > 0 { Divider().padding(.leading, 16) }
                                    ReadRow(read: read)
                                }
                            }
                        }
                    }
                    if stepIndex == 0, let note = guide.note {
                        Label(note, systemImage: "info.circle")
                            .font(IlhamTypography.caption)
                            .foregroundStyle(IlhamColor.secondaryText)
                    }
                }
                .padding()
            }

            HStack(spacing: 10) {
                Button {
                    go(to: stepIndex - 1)
                } label: {
                    Text("Geri").frame(maxWidth: 80, minHeight: 34)
                }
                .buttonStyle(.bordered)
                .disabled(stepIndex == 0)
                Button {
                    go(to: stepIndex == steps.count - 1 ? 0 : stepIndex + 1)
                } label: {
                    Text(stepIndex == steps.count - 1 ? "Baştan" : "Sonraki hareket").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent)
            }
            .controlSize(.large)
            .padding()
        }
        .ilhamScreenBackground()
        .navigationTitle(guide.title)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                // Araç çubuğundaki menü stilli Picker iOS 26'da başlığı itip boş, geniş bir kapsüle dönüşüyordu;
                // sabit etiketli bir Menu kullanılır.
                Menu {
                    Picker("Duruşlar", selection: $isFemale) {
                        Label("Erkek", systemImage: "figure.stand").tag(false)
                        Label("Kadın", systemImage: "figure.stand.dress").tag(true)
                    }
                    .pickerStyle(.inline)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isFemale ? "figure.stand.dress" : "figure.stand")
                        Text(isFemale ? "Kadın" : "Erkek")
                    }
                    .fixedSize()
                }
                .accessibilityLabel("Duruşlar: \(isFemale ? "Kadın" : "Erkek")")
            }
        }
        .onChange(of: unitIndex) { stepIndex = 0 }
        .sensoryFeedback(.selection, trigger: stepIndex)
    }

    private var figureCard: some View {
        PrayerFigure(pose: step.pose, isFemale: isFemale)
            .id(isFemale)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.75), value: step.pose)
            .frame(maxWidth: .infinity)
            .frame(height: 230)
            .padding(.top, 28)
            .padding(.bottom, 6)
            .background(IlhamColor.surfaceHighlight, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(alignment: .topLeading) {
                HStack {
                    Text(step.rekat.uppercased(with: Locale(identifier: "tr_TR")))
                        .font(IlhamTypography.overline)
                        .tracking(1.1)
                        .foregroundStyle(IlhamColor.accent)
                    Spacer()
                    Text("Adım \(stepIndex + 1) / \(steps.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(IlhamColor.secondaryText)
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(step.rekat), \(step.title). Adım \(stepIndex + 1) / \(steps.count)")
    }

    private func go(to index: Int) {
        stepIndex = max(0, min(index, steps.count - 1))
    }
}

private struct ReadRow: View {
    let read: GuideRead
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy) { isExpanded.toggle() }
            } label: {
                HStack {
                    Text(read.recitation.name).font(.body.weight(.medium)).foregroundStyle(.primary)
                    Spacer()
                    if let note = read.note {
                        Text(note).font(IlhamTypography.caption).foregroundStyle(IlhamColor.secondaryText)
                    }
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IlhamColor.secondaryText)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isExpanded ? "Okunuşu gizler" : "Okunuşu ve anlamını gösterir")
            if isExpanded {
                Text(read.recitation.okunus)
                    .font(.system(.body, design: .serif))
                    .fixedSize(horizontal: false, vertical: true)
                if let anlam = read.recitation.anlam {
                    Text(anlam)
                        .font(.subheadline)
                        .foregroundStyle(IlhamColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

/// Abdestin alınışı, adım adım.
struct AbdestView: View {
    var body: some View {
        CleansingStepsView(
            title: "Abdest",
            steps: AbdestStep.all,
            footer: "Hanefî mezhebine göre abdestin farzları dörttür (Mâide 5/6): yüzü yıkamak, kolları dirseklerle "
                + "beraber yıkamak, başın dörtte birini mesh etmek, ayakları topuklarla beraber yıkamak. "
                + "Kaynak: Diyanet İslam İlmihali."
        )
    }
}

/// Abdest ve teyemmüm gibi temizlik adımlarının listesi; farz olanlar işaretlenir.
struct CleansingStepsView: View {
    let title: String
    let steps: [AbdestStep]
    let footer: String

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    IlhamCard(padding: 14) {
                        HStack(alignment: .top, spacing: 12) {
                            ZStack {
                                Circle().fill(IlhamColor.surfaceHighlight)
                                Image(systemName: step.systemImage).foregroundStyle(IlhamColor.accent)
                            }
                            .frame(width: 40, height: 40)
                            .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("\(index + 1). \(step.title)").font(.headline)
                                    if step.isFarz {
                                        Text("FARZ")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(IlhamColor.onAccent)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(IlhamColor.accent, in: Capsule())
                                    }
                                }
                                Text(step.body).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                Text(footer)
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
            }
            .padding()
        }
        .ilhamScreenBackground()
        .navigationTitle(title)
    }
}

#Preview("Sabah") {
    NavigationStack { PrayerGuideView(guide: NamazGuide.all[0]) }
}
