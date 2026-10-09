// swiftlint:disable empty_count
// `count` burada zikir sayacının değeri, koleksiyon değil.
import CoreKit
import SwiftUI

/// Zikirmatik: büyük dokunma alanı, hedef seçimi, dokunsal geri bildirim.
struct ZikirmatikView: View {
    let model: ZikirmatikModel

    @State private var isCustomTargetPresented = false
    @State private var isResetConfirmationPresented = false
    @State private var customTargetText = ""

    // Namaz sekmesinden itilerek açılır; kendi NavigationStack'i yoktur.
    var body: some View {
            VStack(spacing: 24) {
                targetPicker
                CounterButton(state: model.state) { model.increment() }
                Text("Tur: \(model.state.rounds)")
                    .font(IlhamTypography.bodyEmphasis)
                    .foregroundStyle(IlhamColor.secondaryText)
                    .accessibilityLabel("Tamamlanan tur: \(model.state.rounds)")
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ilhamScreenBackground()
            .navigationTitle("Zikirmatik")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Sıfırla", systemImage: "arrow.counterclockwise") {
                        isResetConfirmationPresented = true
                    }
                    .disabled(model.state.count == 0)
                }
            }
            .confirmationDialog("Sayaç sıfırlansın mı?", isPresented: $isResetConfirmationPresented, titleVisibility: .visible) {
                Button("Sıfırla", role: .destructive) { model.reset() }
                Button("Vazgeç", role: .cancel) {}
            }
            .alert("Özel hedef", isPresented: $isCustomTargetPresented) {
                customTargetField
                Button("Kaydet") {
                    if let value = Int(customTargetText) { model.setTarget(value) }
                }
                Button("Vazgeç", role: .cancel) {}
            } message: {
                Text("Bir tur için hedef sayıyı girin.")
            }
            .sensoryFeedback(trigger: model.state) { old, new in
                Self.feedback(from: old, to: new)
            }
    }

    static func feedback(from old: ZikirState, to new: ZikirState) -> SensoryFeedback? {
        guard new.target == old.target else { return .selection }
        if new.count == 0, old.count > 0 { return .warning }
        guard new.count > old.count else { return nil }
        return new.countInRound == 0 ? .success : .increase
    }

    private var targetPicker: some View {
        Picker("Hedef", selection: targetSelection) {
            ForEach(ZikirmatikModel.presetTargets, id: \.self) { target in
                Text("\(target)").tag(target)
            }
            Text(model.isCustomTarget ? "Özel (\(model.state.target))" : "Özel").tag(Self.customTag)
        }
        .pickerStyle(.segmented)
        .accessibilityLabel("Hedef")
    }

    private static let customTag = -1

    private var targetSelection: Binding<Int> {
        Binding(
            get: { model.isCustomTarget ? Self.customTag : model.state.target },
            set: { newValue in
                if newValue == Self.customTag {
                    customTargetText = model.isCustomTarget ? String(model.state.target) : ""
                    isCustomTargetPresented = true
                } else {
                    model.setTarget(newValue)
                }
            }
        )
    }

    @ViewBuilder
    private var customTargetField: some View {
        #if os(iOS)
        TextField("Örn. 500", text: $customTargetText)
            .keyboardType(.numberPad)
        #else
        TextField("Örn. 500", text: $customTargetText)
        #endif
    }
}

/// Ekranın büyük kısmını kaplayan dairesel sayaç düğmesi.
private struct CounterButton: View {
    let state: ZikirState
    let action: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 72

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(IlhamColor.surface)
                Circle()
                    .stroke(IlhamColor.accentTrack, lineWidth: 14)
                    .padding(7)
                Circle()
                    .trim(from: 0, to: state.progress)
                    .stroke(IlhamColor.accent, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(7)
                    .animation(.easeOut(duration: 0.2), value: state.progress)
                VStack(spacing: 4) {
                    Text("\(state.countInRound)")
                        .font(IlhamTypography.hero(size: heroSize))
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text("/ \(state.target)")
                        .font(IlhamTypography.cardTitle)
                        .foregroundStyle(IlhamColor.secondaryText)
                    Text("Toplam \(state.count)")
                        .font(IlhamTypography.caption)
                        .foregroundStyle(IlhamColor.secondaryText)
                }
                .padding(32)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 420)
            .contentShape(Circle())
        }
        .buttonStyle(CounterPressStyle())
        .accessibilityLabel("Zikir sayacı")
        .accessibilityValue("\(state.countInRound) / \(state.target), toplam \(state.count)")
        .accessibilityHint("Saymak için dokunun")
    }
}

private struct CounterPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

#Preview("Zikirmatik") {
    NavigationStack { ZikirmatikView(model: PreviewSupport.makeModel().zikirmatik) }
}
// swiftlint:enable empty_count
