import CoreKit
import SwiftUI
import WatchKit

/// Zikirmatik: ekrana dokunarak ya da Digital Crown'u çevirerek sayılır; her sayımda hafif tık, tur bitince
/// belirgin titreşim. Sayım saatin kendi deposunda tutulur (iPhone'daki sayaçtan bağımsız).
struct ZikirView: View {
    let model: ZikirmatikModel
    @State private var crown = 0.0
    @State private var lastCrownStep = 0
    @State private var isResetConfirmPresented = false

    var body: some View {
        VStack(spacing: 6) {
            Button(action: count) {
                ZStack {
                    Circle()
                        .stroke(WatchPalette.gold.opacity(0.25), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: model.state.progress)
                        .stroke(WatchPalette.gold, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text("\(model.state.countInRound)")
                            .font(.system(size: 44, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("/ \(model.state.target)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Zikir say")
            .accessibilityValue("\(model.state.countInRound) / \(model.state.target), \(model.state.rounds) tur")

            HStack {
                Text("\(model.state.rounds) tur").font(.footnote).foregroundStyle(.secondary)
                Spacer()
                Button {
                    isResetConfirmPresented = true
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Sıfırla")
            }
        }
        .padding(.horizontal, 4)
        .focusable()
        .digitalCrownRotation($crown, from: 0, through: 1_000_000, by: 1, sensitivity: .low,
                              isContinuous: false, isHapticFeedbackEnabled: false)
        .onChange(of: crown) { _, value in
            // Yalnızca ileri çevirme sayar; her tam adım bir zikir.
            let step = Int(value.rounded(.down))
            if step > lastCrownStep { count() }
            lastCrownStep = step
        }
        .confirmationDialog("Sayaç sıfırlansın mı?", isPresented: $isResetConfirmPresented) {
            Button("Sıfırla", role: .destructive) { model.reset() }
        }
        .navigationTitle("Zikirmatik")
    }

    private func count() {
        let roundCompleted = model.increment()
        WKInterfaceDevice.current().play(roundCompleted ? .success : .click)
    }
}
