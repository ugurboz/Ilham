import SwiftUI

/// Namaz sonrası tesbihat: Sübhânallah, Elhamdülillâh, Allâhu ekber — her biri 33 kez.
struct TesbihatView: View {
    static let phrases = ["Sübhânallah", "Elhamdülillâh", "Allâhu ekber"]
    static let target = 33

    // Başka ekrana geçince ya da arama gelince ilerleme kaybolmasın (cihaza özel kolaylık).
    @AppStorage("ilham.tesbihat.step") private var step = 0
    @AppStorage("ilham.tesbihat.count") private var count = 0

    private var isFinished: Bool { step >= Self.phrases.count }

    var body: some View {
        VStack(spacing: 16) {
            AdaptiveChipStack(spacing: 8) {
                ForEach(Array(Self.phrases.enumerated()), id: \.offset) { index, phrase in
                    StepChip(title: phrase, progress: progress(for: index), isActive: index == step)
                }
            }

            Button(action: tap) {
                VStack(spacing: 10) {
                    Text(isFinished ? "Tamamlandı" : Self.phrases[step])
                        .font(.system(.title2, design: .serif).weight(.semibold))
                        .foregroundStyle(IlhamColor.accent)
                    Text("\(isFinished ? Self.target : count)")
                        .font(IlhamTypography.hero(size: 88))
                        .contentTransition(.numericText())
                    Text(isFinished ? "Allah kabul etsin" : "/ \(Self.target) · dokunun")
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(IlhamColor.surface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(isFinished)
            .accessibilityLabel(isFinished ? "Tesbihat tamamlandı" : Self.phrases[step])
            .accessibilityValue("\(count) / \(Self.target)")
            .accessibilityHint("Saymak için dokunun")
        }
        .padding()
        .ilhamScreenBackground()
        .navigationTitle("Tesbihat")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Baştan", systemImage: "arrow.counterclockwise") {
                    step = 0
                    count = 0
                }
                // swiftlint:disable:next empty_count
                .disabled(step == 0 && count == 0) // `count` zikir sayısı, koleksiyon değil
            }
        }
        .sensoryFeedback(trigger: count) { old, new in new > old ? .increase : nil }
        .sensoryFeedback(.success, trigger: step) { old, new in new > old }
    }

    private func tap() {
        guard !isFinished else { return }
        withAnimation(.snappy) {
            if count + 1 >= Self.target {
                count = 0
                step += 1
            } else {
                count += 1
            }
        }
    }

    private func progress(for index: Int) -> Int {
        if index < step { return Self.target }
        if index == step { return count }
        return 0
    }
}

private struct StepChip: View {
    let title: String
    let progress: Int
    let isActive: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                HStack {
                    Text(title).font(.body.weight(.semibold))
                    Spacer(minLength: 8)
                    Text("\(progress)/\(TesbihatView.target)").font(.body.monospacedDigit()).fixedSize()
                }
                .accessibilityRowText()
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 44)
            } else {
                VStack(spacing: 2) {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("\(progress)/\(TesbihatView.target)")
                        .font(.caption2.monospacedDigit())
                }
                .frame(maxWidth: .infinity, minHeight: 52)
            }
        }
        .foregroundStyle(isActive ? IlhamColor.onAccent : (progress == TesbihatView.target ? IlhamColor.accent : IlhamColor.secondaryText))
        .background(isActive ? IlhamColor.accent : IlhamColor.surfaceHighlight, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

#Preview("Tesbihat") {
    NavigationStack { TesbihatView() }
}
